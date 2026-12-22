import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'ndt7_backend.dart';
import 'stats.dart';

/// Connection metadata from Cloudflare (ISP, public IP, nearest colo).
class ConnectionMeta {
  const ConnectionMeta({
    this.isp,
    this.clientIp,
    this.city,
    this.country,
    this.colo,
  });
  final String? isp;
  final String? clientIp;
  final String? city;
  final String? country;
  final String? colo;

  static Future<ConnectionMeta?> fetch() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      final req = await client.getUrl(
        Uri.parse('https://speed.cloudflare.com/meta'),
      );
      final res = await req.close().timeout(const Duration(seconds: 6));
      final body = await res.transform(utf8.decoder).join();
      final json = jsonDecode(body);
      if (json is! Map<String, dynamic> || json.isEmpty) {
        // Fall back to the cf-meta-* headers on a zero byte download.
        return await _fromHeaders(client);
      }
      String? s(String k) {
        final v = json[k];
        if (v is String && v.isNotEmpty) return v;
        if (v is Map && v['iata'] is String) return v['iata'] as String;
        return null;
      }

      return ConnectionMeta(
        isp: s('asOrganization'),
        clientIp: s('clientIp'),
        city: s('city'),
        country: s('country'),
        colo: s('colo'),
      );
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  static Future<ConnectionMeta?> _fromHeaders(HttpClient client) async {
    final req = await client.getUrl(
      Uri.parse('https://speed.cloudflare.com/__down?bytes=0'),
    );
    final res = await req.close().timeout(const Duration(seconds: 6));
    await res.drain<void>();
    // Headers appear both with and without the `cf-meta-` prefix.
    String? h(String k) {
      for (final name in ['cf-meta-$k', k]) {
        final v = res.headers[name]?.first;
        if (v != null && v.isNotEmpty) return v;
      }
      return null;
    }

    final asn = h('asn');
    return ConnectionMeta(
      clientIp: h('ip'),
      city: h('city'),
      country: h('country'),
      colo: h('colo'),
      isp: asn != null ? 'AS$asn' : null,
    );
  }
}

/// Multi-stream HTTP throughput test against speed.cloudflare.com.
class CloudflareBackend implements SpeedBackend {
  CloudflareBackend({this.streams = 4, this.meta});

  final int streams;
  ConnectionMeta? meta;
  final List<HttpClient> _clients = [];
  bool _cancelled = false;

  static const _base = 'https://speed.cloudflare.com';

  @override
  String get name => 'Cloudflare';
  @override
  String? get serverName =>
      meta?.colo != null ? 'Cloudflare ${meta!.colo}' : 'Cloudflare';
  @override
  String? get serverLocation => meta?.colo;

  @override
  Future<void> prepare() async {
    meta ??= await ConnectionMeta.fetch();
  }

  HttpClient _newClient() {
    final c = HttpClient()
      ..connectionTimeout = const Duration(seconds: 6)
      ..maxConnectionsPerHost = streams;
    _clients.add(c);
    return c;
  }

  @override
  Future<TransferOutcome> download(
    Duration duration,
    TransferProgress onProgress,
  ) async {
    final client = _newClient();
    final meter = ThroughputMeter()..start();
    var stop = false;

    Future<void> worker() async {
      const chunk = 25 * 1000 * 1000;
      while (!stop && !_cancelled) {
        try {
          final req = await client.getUrl(
            Uri.parse('$_base/__down?bytes=$chunk'),
          );
          final res = await req.close();
          await for (final data in res) {
            meter.add(data.length);
            if (stop || _cancelled) break;
          }
        } catch (_) {
          if (stop || _cancelled) return;
          await Future<void>.delayed(const Duration(milliseconds: 200));
        }
      }
    }

    final ticker = Timer.periodic(const Duration(milliseconds: 100), (_) {
      final p = meter.elapsed.inMicroseconds / duration.inMicroseconds;
      onProgress(meter.sample(), p.clamp(0.0, 1.0));
      if (meter.elapsed >= duration) stop = true;
    });

    final workers = [for (var i = 0; i < streams; i++) worker()];
    while (!stop && !_cancelled) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    ticker.cancel();
    meter.stop();
    client.close(force: true);
    await Future.wait(workers)
        .timeout(const Duration(seconds: 2), onTimeout: () => []);
    _clients.remove(client);
    if (_cancelled) throw cancellation();
    if (meter.totalBytes == 0) throw const HttpException('No data received');
    return TransferOutcome(mbps: meter.averageMbps());
  }

  @override
  Future<TransferOutcome> upload(
    Duration duration,
    TransferProgress onProgress,
  ) async {
    final client = _newClient();
    final meter = ThroughputMeter()..start();
    var stop = false;
    final block = Uint8List(64 * 1024);

    Future<void> worker() async {
      const requestSize = 8 * 1024 * 1024;
      while (!stop && !_cancelled) {
        try {
          final req = await client.postUrl(Uri.parse('$_base/__up'));
          req.contentLength = requestSize;
          req.headers.contentType = ContentType.binary;
          var written = 0;
          while (written < requestSize && !stop && !_cancelled) {
            req.add(block);
            await req.flush();
            written += block.length;
            meter.add(block.length);
          }
          if (stop || _cancelled) return;
          final res = await req.close();
          await res.drain<void>();
        } catch (_) {
          if (stop || _cancelled) return;
          await Future<void>.delayed(const Duration(milliseconds: 200));
        }
      }
    }

    final ticker = Timer.periodic(const Duration(milliseconds: 100), (_) {
      final p = meter.elapsed.inMicroseconds / duration.inMicroseconds;
      onProgress(meter.sample(), p.clamp(0.0, 1.0));
      if (meter.elapsed >= duration) stop = true;
    });

    final workers = [for (var i = 0; i < streams; i++) worker()];
    while (!stop && !_cancelled) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    ticker.cancel();
    meter.stop();
    client.close(force: true);
    await Future.wait(workers)
        .timeout(const Duration(seconds: 2), onTimeout: () => []);
    _clients.remove(client);
    if (_cancelled) throw cancellation();
    if (meter.totalBytes == 0) throw const HttpException('Upload failed');
    return TransferOutcome(mbps: meter.averageMbps());
  }

  @override
  void cancel() {
    _cancelled = true;
    for (final c in [..._clients]) {
      c.close(force: true);
    }
  }
}
