import 'dart:convert';
import 'dart:io';

/// Geolocation and network ownership information for an IP address.
class IpGeoInfo {
  const IpGeoInfo({
    this.ip,
    this.city,
    this.region,
    this.country,
    this.countryCode,
    this.latitude,
    this.longitude,
    this.isp,
    this.org,
    this.asn,
  });

  final String? ip;
  final String? city;
  final String? region;
  final String? country;
  final String? countryCode;
  final double? latitude;
  final double? longitude;
  final String? isp;
  final String? org;
  final int? asn;

  /// Human-friendly location string like "Santo Tomas, Calabarzon, Philippines".
  String? get formattedLocation => formatLocationParts(
    city: city,
    region: region,
    country: country ?? countryCode,
  );
}

/// Joins non-empty, non-duplicate location parts (city, region, country).
String? formatLocationParts({
  String? city,
  String? region,
  String? country,
  String? code,
}) {
  final parts = <String>[];
  void addPart(String? raw) {
    final s = raw?.trim();
    if (s == null || s.isEmpty) return;
    final lower = s.toLowerCase();
    if (parts.any((p) => p.toLowerCase() == lower)) return;
    parts.add(s);
  }

  addPart(city);
  addPart(region);
  addPart(country);
  if (parts.isEmpty) {
    final c = code?.trim().toUpperCase();
    return (c == null || c.isEmpty) ? null : c;
  }
  final joined = parts.join(', ');
  final upperCode = code?.trim().toUpperCase();
  if (upperCode != null &&
      upperCode.isNotEmpty &&
      !joined.toUpperCase().contains('($upperCode)') &&
      joined.toUpperCase() != upperCode) {
    return '$joined ($upperCode)';
  }
  return joined;
}

/// Lightweight, pure-Dart IP geolocation lookup via ipwho.is.
///
/// Always fails soft (returns `null`) so a lookup outage never interrupts a
/// speed test.
class GeoLookup {
  static Future<IpGeoInfo?> fetch({
    String? ip,
    Duration timeout = const Duration(seconds: 4),
  }) async {
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final path = (ip == null || ip.isEmpty) ? '' : Uri.encodeComponent(ip);
      final uri = Uri.parse('https://ipwho.is/$path');
      final req = await client.getUrl(uri);
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final res = await req.close().timeout(timeout);
      if (res.statusCode != 200) {
        await res.drain<void>();
        return null;
      }
      final body = await res.transform(utf8.decoder).join().timeout(timeout);
      return parseIpWhoJson(body);
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// Resolves [hostname] via DNS and looks up the resolved IP's geolocation.
  static Future<IpGeoInfo?> fetchForHost(
    String hostname, {
    Duration timeout = const Duration(seconds: 4),
  }) async {
    try {
      final addrs = await InternetAddress.lookup(hostname).timeout(timeout);
      if (addrs.isEmpty) return null;
      final ip = addrs.first.address;
      final geo = await fetch(ip: ip, timeout: timeout);
      if (geo != null) return geo;
      return IpGeoInfo(ip: ip);
    } catch (_) {
      return null;
    }
  }
}

/// Parses an `ipwho.is` JSON payload into [IpGeoInfo].
IpGeoInfo? parseIpWhoJson(String body) {
  try {
    final json = jsonDecode(body);
    if (json is! Map<String, dynamic>) return null;
    if (json['success'] == false) return null;

    String? str(Map<String, dynamic> map, String key) {
      final v = map[key];
      if (v is String && v.trim().isNotEmpty) return v.trim();
      return null;
    }

    double? numVal(dynamic v) {
      if (v is num) return v.toDouble();
      if (v is String) return double.tryParse(v);
      return null;
    }

    final conn = json['connection'] is Map<String, dynamic>
        ? json['connection'] as Map<String, dynamic>
        : const <String, dynamic>{};

    return IpGeoInfo(
      ip: str(json, 'ip'),
      city: str(json, 'city'),
      region: str(json, 'region'),
      country: str(json, 'country'),
      countryCode: str(json, 'country_code'),
      latitude: numVal(json['latitude']),
      longitude: numVal(json['longitude']),
      isp: str(conn, 'isp'),
      org: str(conn, 'org'),
      asn: (conn['asn'] as num?)?.toInt(),
    );
  } catch (_) {
    return null;
  }
}

/// Extracts a 3-letter IATA metro code from an M-Lab machine/hostname like
/// `mlab3-mnl01.mlab-oti.measurement-lab.org` -> `MNL`.
String? extractMlabMetroCode(String? machine) {
  if (machine == null || machine.isEmpty) return null;
  final m = RegExp(r'-([a-z]{3})\d', caseSensitive: false).firstMatch(machine);
  return m?.group(1)?.toUpperCase();
}

/// Common airport/IXP metro code fallback names when a locate API omits city.
const iataMetroCities = <String, String>{
  'AMS': 'Amsterdam',
  'ATL': 'Atlanta',
  'BKK': 'Bangkok',
  'BOM': 'Mumbai',
  'CGK': 'Jakarta',
  'DEL': 'New Delhi',
  'DFW': 'Dallas',
  'FRA': 'Frankfurt',
  'HKG': 'Hong Kong',
  'IAD': 'Ashburn',
  'ICN': 'Seoul',
  'JFK': 'New York',
  'KUL': 'Kuala Lumpur',
  'LAX': 'Los Angeles',
  'LHR': 'London',
  'MAA': 'Chennai',
  'MAD': 'Madrid',
  'MEL': 'Melbourne',
  'MIA': 'Miami',
  'MNL': 'Manila',
  'NRT': 'Tokyo',
  'ORD': 'Chicago',
  'CDG': 'Paris',
  'SEA': 'Seattle',
  'SFO': 'San Francisco',
  'SIN': 'Singapore',
  'SJC': 'San Jose',
  'SYD': 'Sydney',
  'TPE': 'Taipei',
  'YYZ': 'Toronto',
};
