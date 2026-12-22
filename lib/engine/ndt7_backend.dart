import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'geo_lookup.dart';
import 'stats.dart';

typedef TransferProgress = void Function(double currentMbps, double progress);

class TransferOutcome {
  const TransferOutcome({required this.mbps, this.lossPercent});
  final double mbps;

  /// Packet loss estimate, when the backend can provide one.
  final double? lossPercent;
}

/// A server backend capable of measuring download and upload throughput.
abstract class SpeedBackend {
  String get name;
  String? get serverName;
  String? get serverLocation;
  String? get serverHostOrg => null;
  String? get serverIp => null;
  double? get serverLat => null;
  double? get serverLon => null;

  /// Discovers / prepares the server. Throws if unavailable.
  Future<void> prepare();
  Future<TransferOutcome> download(
    Duration duration,
    TransferProgress onProgress,
  );
  Future<TransferOutcome> upload(
    Duration duration,
    TransferProgress onProgress,
  );
  void cancel();
}

const _userAgent = 'Flickr/1.0 (+https://github.com/lewynj/Flickr)';

/// Measurement Lab ndt7 client (https://github.com/m-lab/ndt-server/blob/main/spec/ndt7-protocol.md).
///
/// M-Lab servers sit in neutral transit/IXP locations rather than inside ISP
/// networks, so ISPs can't special-case them the way they can for
/// ISP-hosted test servers.
class Ndt7Backend implements SpeedBackend {
  static const _subprotocol = 'net.measurementlab.ndt.v7';
  static final _locateUri = Uri.parse(
    'https://locate.measurementlab.net/v2/nearest/ndt/ndt7'
    '?client_name=flickr-android&client_version=1.0.0',
  );

  Uri? _downloadUrl;
  Uri? _uploadUrl;
  String? _machine;
  String? _location;
  String? _hostOrg;
  String? _serverIp;
  double? _serverLat;
  double? _serverLon;
  final List<WebSocket> _open = [];
  bool _cancelled = false;

  @override
  String get name => 'M-Lab';
  @override
  String? get serverName => _machine;
  @override
  String? get serverLocation => _location;
  @override
  String? get serverHostOrg => _hostOrg;
  @override
  String? get serverIp => _serverIp;
  @override
  double? get serverLat => _serverLat;
  @override
  double? get serverLon => _serverLon;

  @override
  Future<void> prepare() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      final req = await client.getUrl(_locateUri);
      req.headers.set(HttpHeaders.userAgentHeader, _userAgent);
      final res = await req.close().timeout(const Duration(seconds: 8));
      final body = await res.transform(utf8.decoder).join();
      if (res.statusCode != 200) {
        throw HttpException('M-Lab locate failed (${res.statusCode})');
      }
      final json = jsonDecode(body) as Map<String, dynamic>;
      final results = (json['results'] as List?) ?? const [];
      if (results.isEmpty) throw const HttpException('No M-Lab servers found');
      final first = results.first as Map<String, dynamic>;
      final urls = first['urls'] as Map<String, dynamic>;
      _downloadUrl = Uri.parse(urls['wss:///ndt/v7/download'] as String);
      _uploadUrl = Uri.parse(urls['wss:///ndt/v7/upload'] as String);
      _machine = first['machine'] as String?;
      final hostname =
          (first['hostname'] as String?) ?? _downloadUrl?.host ?? _machine;

      final loc = first['location'] as Map<String, dynamic>?;
      final locateCity = (loc?['city'] as String?)?.trim();
      final locateCountry = (loc?['country'] as String?)?.trim();

      // Enrich host geolocation (exact city, full country, coordinates, IXP/org).
      final hostGeo = hostname != null
          ? await GeoLookup.fetchForHost(
              hostname,
              timeout: const Duration(seconds: 3),
            )
          : null;

      final metroCode = extractMlabMetroCode(_machine ?? hostname);
      final city = (locateCity != null && locateCity.isNotEmpty)
          ? locateCity
          : (hostGeo?.city ??
                (metroCode != null ? iataMetroCities[metroCode] : null));
      final country = hostGeo?.country ?? locateCountry;
      _location = formatLocationParts(
        city: city,
        country: country,
        code: metroCode,
      );
      _hostOrg = hostGeo?.isp ?? hostGeo?.org;
      _serverIp = hostGeo?.ip;
      _serverLat = hostGeo?.latitude;
      _serverLon = hostGeo?.longitude;
    } finally {
      client.close(force: true);
    }
  }

  Future<WebSocket> _connect(Uri url) async {
    final ws = await WebSocket.connect(
      url.toString(),
      protocols: const [_subprotocol],
      headers: {HttpHeaders.userAgentHeader: _userAgent},
    ).timeout(const Duration(seconds: 8));
    _open.add(ws);
    return ws;
  }

  @override
  Future<TransferOutcome> download(
    Duration duration,
    TransferProgress onProgress,
  ) async {
    final url = _downloadUrl;
    if (url == null) throw StateError('prepare() not called');
    final ws = await _connect(url);
    final meter = ThroughputMeter()..start();
    int? bytesSent, bytesRetrans;
    final done = Completer<void>();

    final ticker = Timer.periodic(const Duration(milliseconds: 100), (_) {
      final p = meter.elapsed.inMicroseconds / duration.inMicroseconds;
      onProgress(meter.sample(), p.clamp(0.0, 1.0));
    });
    // The server stops after ~10 s on its own; this is a safety net.
    final cap = Timer(duration + const Duration(seconds: 2), () {
      ws.close(WebSocketStatus.normalClosure);
    });

    ws.listen(
      (msg) {
        if (msg is List<int>) {
          meter.add(msg.length);
        } else if (msg is String) {
          meter.add(msg.length);
          final m = _parseMeasurement(msg);
          if (m != null) {
            bytesSent = m.bytesSent ?? bytesSent;
            bytesRetrans = m.bytesRetrans ?? bytesRetrans;
          }
        }
      },
      onDone: () => done.isCompleted ? null : done.complete(),
      onError: (_) => done.isCompleted ? null : done.complete(),
      cancelOnError: true,
    );

    await done.future;
    ticker.cancel();
    cap.cancel();
    meter.stop();
    _open.remove(ws);
    if (_cancelled) throw const _Cancelled();
    if (meter.totalBytes == 0) throw const HttpException('No data received');

    double? loss;
    if (bytesSent != null && bytesSent! > 0 && bytesRetrans != null) {
      loss = bytesRetrans! / bytesSent! * 100;
    }
    return TransferOutcome(mbps: meter.averageMbps(), lossPercent: loss);
  }

  @override
  Future<TransferOutcome> upload(
    Duration duration,
    TransferProgress onProgress,
  ) async {
    final url = _uploadUrl;
    if (url == null) throw StateError('prepare() not called');
    final ws = await _connect(url);
    final meter = ThroughputMeter()..start();
    var stop = false;
    var serverReceived = 0;
    final closed = Completer<void>();

    ws.listen(
      (msg) {
        if (msg is String) {
          final m = _parseMeasurement(msg);
          if (m?.bytesReceived != null) serverReceived = m!.bytesReceived!;
        }
      },
      onDone: () {
        stop = true;
        if (!closed.isCompleted) closed.complete();
      },
      onError: (_) {
        stop = true;
        if (!closed.isCompleted) closed.complete();
      },
      cancelOnError: true,
    );

    final ticker = Timer.periodic(const Duration(milliseconds: 100), (_) {
      // Prefer what the server confirms it received; fall back to what we sent.
      if (serverReceived > 0) meter.setTotal(serverReceived);
      final p = meter.elapsed.inMicroseconds / duration.inMicroseconds;
      onProgress(meter.sample(), p.clamp(0.0, 1.0));
      if (meter.elapsed >= duration) stop = true;
    });

    // Messages start small and grow, as recommended by the ndt7 spec, so slow
    // links aren't flooded while fast links still saturate.
    var sentBytes = 0;
    Stream<List<int>> generator() async* {
      var size = 1 << 13; // 8 KiB
      var chunk = Uint8List(size);
      while (!stop && !_cancelled) {
        yield chunk;
        sentBytes += size;
        if (serverReceived == 0) meter.setTotal(sentBytes);
        if (size < (1 << 20) && size < sentBytes ~/ 16) {
          size *= 2;
          chunk = Uint8List(size);
        }
      }
    }

    try {
      await ws.addStream(generator());
    } catch (_) {
      // Socket closed underneath us; fall through with what we measured.
    }
    ticker.cancel();
    meter.stop();
    final elapsed = meter.elapsed;
    await ws.close(WebSocketStatus.normalClosure).catchError((_) {});
    await closed.future.timeout(const Duration(seconds: 2), onTimeout: () {});
    _open.remove(ws);
    if (_cancelled) throw const _Cancelled();

    final bytes = serverReceived > 0 ? serverReceived : sentBytes;
    if (bytes == 0) throw const HttpException('Upload failed');
    return TransferOutcome(mbps: toMbps(bytes, elapsed));
  }

  @override
  void cancel() {
    _cancelled = true;
    for (final ws in [..._open]) {
      ws.close(WebSocketStatus.goingAway);
    }
  }
}

class Ndt7Measurement {
  const Ndt7Measurement({
    this.bytesSent,
    this.bytesRetrans,
    this.bytesReceived,
  });
  final int? bytesSent;
  final int? bytesRetrans;
  final int? bytesReceived;
}

Ndt7Measurement? _parseMeasurement(String text) => parseNdt7Measurement(text);

/// Parses a server-side ndt7 measurement text message.
Ndt7Measurement? parseNdt7Measurement(String text) {
  try {
    final json = jsonDecode(text);
    if (json is! Map<String, dynamic>) return null;
    final tcp = json['TCPInfo'];
    if (tcp is! Map<String, dynamic>) return null;
    int? i(String k) => (tcp[k] as num?)?.toInt();
    return Ndt7Measurement(
      bytesSent: i('BytesSent'),
      bytesRetrans: i('BytesRetrans'),
      bytesReceived: i('BytesReceived'),
    );
  } catch (_) {
    return null;
  }
}

class _Cancelled implements Exception {
  const _Cancelled();
}

bool isCancellation(Object e) => e is _Cancelled;

Exception cancellation() => const _Cancelled();
