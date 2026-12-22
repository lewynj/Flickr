import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'geo_lookup.dart';
import 'ndt7_backend.dart';
import 'stats.dart';

/// Connection metadata from Cloudflare and IP geolocation (ISP, ASN, public IP,
/// user location, and nearest Cloudflare edge colo).
class ConnectionMeta {
  const ConnectionMeta({
    this.isp,
    this.asn,
    this.clientIp,
    this.city,
    this.region,
    this.country,
    this.clientLat,
    this.clientLon,
    this.colo,
    this.coloCity,
    this.coloCountry,
    this.coloLat,
    this.coloLon,
  });

  final String? isp;
  final int? asn;
  final String? clientIp;
  final String? city;
  final String? region;
  final String? country;
  final double? clientLat;
  final double? clientLon;
  final String? colo;
  final String? coloCity;
  final String? coloCountry;
  final double? coloLat;
  final double? coloLon;

  /// Human-friendly client location, e.g. "Santo Tomas, Calabarzon, Philippines".
  String? get clientLocation =>
      formatLocationParts(city: city, region: region, country: country);

  /// Human-friendly Cloudflare edge location, e.g. "Hong Kong, HK (HKG)".
  String? get serverLocation {
    final cityName =
        coloCity ??
        (colo != null ? iataMetroCities[colo!.toUpperCase()] : null);
    return formatLocationParts(
      city: cityName,
      country: coloCountry,
      code: colo,
    );
  }

  static Future<ConnectionMeta?> fetch() async {
    final cf = await _fetchCloudflareMeta();
    // Look up the exact same IP that Cloudflare observed so IPv4 CGNAT vs IPv6
    // geolocation never disagrees, while still getting the full ISP & country name.
    final geo = await GeoLookup.fetch(
      ip: cf?.clientIp,
      timeout: const Duration(seconds: 4),
    );
    if (cf == null && geo == null) return null;

    // Prefer ipwho.is ISP name when available (often cleaner than raw ASN orgs
    // like "LCN_HOME Customer"), falling back to Cloudflare's asOrganization.
    final isp = geo?.isp ?? cf?.isp ?? geo?.org;
    final asn = cf?.asn ?? geo?.asn;
    final clientIp = cf?.clientIp ?? geo?.ip;
    final city = cf?.city ?? geo?.city;
    final region = cf?.region ?? geo?.region;
    final country = geo?.country ?? cf?.country ?? geo?.countryCode;
    final clientLat = cf?.clientLat ?? geo?.latitude;
    final clientLon = cf?.clientLon ?? geo?.longitude;

    return ConnectionMeta(
      isp: isp,
      asn: asn,
      clientIp: clientIp,
      city: city,
      region: region,
      country: country,
      clientLat: clientLat,
      clientLon: clientLon,
      colo: cf?.colo,
      coloCity: cf?.coloCity,
      coloCountry: cf?.coloCountry,
      coloLat: cf?.coloLat,
      coloLon: cf?.coloLon,
    );
  }

  static Future<ConnectionMeta?> _fetchCloudflareMeta() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      final req = await client.getUrl(
        Uri.parse('https://speed.cloudflare.com/meta'),
      );
      // speed.cloudflare.com/meta returns `{}` unless the Referer header is set.
      req.headers.set(HttpHeaders.refererHeader, 'https://speed.cloudflare.com/');
      final res = await req.close().timeout(const Duration(seconds: 6));
      final body = await res.transform(utf8.decoder).join();
      final json = jsonDecode(body);
      if (json is! Map<String, dynamic> || json.isEmpty) {
        return await _fromHeaders(client);
      }
      return parseCloudflareMetaJson(json);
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

    final asnStr = h('asn');
    final asn = asnStr != null ? int.tryParse(asnStr) : null;
    return ConnectionMeta(
      clientIp: h('ip'),
      city: h('city'),
      country: h('country'),
      clientLat: double.tryParse(h('latitude') ?? ''),
      clientLon: double.tryParse(h('longitude') ?? ''),
      colo: h('colo'),
      asn: asn,
      isp: asnStr != null ? 'AS$asnStr' : null,
    );
  }
}

/// Parses the JSON returned by `https://speed.cloudflare.com/meta`.
ConnectionMeta parseCloudflareMetaJson(Map<String, dynamic> json) {
  String? s(Map<String, dynamic> m, String k) {
    final v = m[k];
    if (v is String && v.trim().isNotEmpty) return v.trim();
    return null;
  }

  double? d(dynamic v) {
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v);
    return null;
  }

  final coloRaw = json['colo'];
  String? coloIata;
  String? coloCity;
  String? coloCountry;
  double? coloLat;
  double? coloLon;
  if (coloRaw is String && coloRaw.trim().isNotEmpty) {
    coloIata = coloRaw.trim();
  } else if (coloRaw is Map<String, dynamic>) {
    coloIata = s(coloRaw, 'iata');
    coloCity = s(coloRaw, 'city');
    coloCountry = s(coloRaw, 'cca2') ?? s(coloRaw, 'country');
    coloLat = d(coloRaw['lat']);
    coloLon = d(coloRaw['lon']);
  }

  return ConnectionMeta(
    isp: s(json, 'asOrganization'),
    asn: (json['asn'] as num?)?.toInt(),
    clientIp: s(json, 'clientIp'),
    city: s(json, 'city'),
    region: s(json, 'region'),
    country: s(json, 'country'),
    clientLat: d(json['latitude']),
    clientLon: d(json['longitude']),
    colo: coloIata,
    coloCity: coloCity,
    coloCountry: coloCountry,
    coloLat: coloLat,
    coloLon: coloLon,
  );
}

/// Multi-stream HTTP throughput test against speed.cloudflare.com.
class CloudflareBackend implements SpeedBackend {
  CloudflareBackend({this.streams = 4, this.meta});

  final int streams;
  ConnectionMeta? meta;
  final List<HttpClient> _clients = [];
  bool _cancelled = false;
  String? _resolvedIp;

  static const _base = 'https://speed.cloudflare.com';

  @override
  String get name => 'Cloudflare';
  @override
  String? get serverName =>
      meta?.colo != null ? 'speed.cloudflare.com (${meta!.colo})' : 'speed.cloudflare.com';
  @override
  String? get serverLocation => meta?.serverLocation ?? meta?.colo;
  @override
  String? get serverHostOrg =>
      meta?.colo != null ? 'Cloudflare Edge · ${meta!.colo}' : 'Cloudflare Edge';
  @override
  String? get serverIp => _resolvedIp;
  @override
  double? get serverLat => meta?.coloLat;
  @override
  double? get serverLon => meta?.coloLon;

  @override
  Future<void> prepare() async {
    meta ??= await ConnectionMeta.fetch();
    try {
      final addrs = await InternetAddress.lookup(
        'speed.cloudflare.com',
      ).timeout(const Duration(seconds: 2));
      if (addrs.isNotEmpty) _resolvedIp = addrs.first.address;
    } catch (_) {}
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
