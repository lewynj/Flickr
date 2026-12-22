import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flickr/engine/cloudflare_backend.dart';
import 'package:flickr/engine/geo_lookup.dart';
import 'package:flickr/engine/models.dart';
import 'package:flickr/engine/ndt7_backend.dart';
import 'package:flickr/engine/stats.dart';
import 'package:flickr/main.dart';
import 'package:flickr/state/stores.dart';
import 'package:flickr/ui/widgets/activity_ratings_card.dart';
import 'package:flickr/ui/widgets/connection_route_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('stats', () {
    test('median', () {
      expect(median([]), isNull);
      expect(median([3, 1, 2]), 2);
      expect(median([4, 1, 2, 3]), 2.5);
    });

    test('jitter is mean absolute consecutive difference', () {
      expect(jitter([10]), isNull);
      expect(jitter([10, 12, 10, 14]), closeTo((2 + 2 + 4) / 3, 1e-9));
    });

    test('toMbps', () {
      expect(toMbps(12500000, const Duration(seconds: 1)), closeTo(100, 1e-9));
    });

    test('server timing parsing', () {
      const h = 'cfSpeedEdge;dur=3, cfSpeedWorker;dur=13, cfL4;desc="?rtt=1"';
      expect(parseServerTiming(h), 13);
      expect(parseServerTiming(h, smallest: true), 3);
      expect(sumServerTiming(h), 16);
      expect(parseServerTiming(null), isNull);
    });

    test('gauge position is logarithmic and clamped', () {
      expect(gaugePosition(0), 0);
      expect(gaugePosition(1000), closeTo(1, 1e-9));
      expect(gaugePosition(5000), 1);
      expect(gaugePosition(10), lessThan(0.5));
      expect(gaugePosition(100), greaterThan(0.5));
    });
  });

  group('geolocation parsing', () {
    test('parseIpWhoJson parses user and host metadata', () {
      const sample = '''
      {
        "ip": "2001:4453:30c::1",
        "success": true,
        "country": "Philippines",
        "country_code": "PH",
        "region": "Calabarzon",
        "city": "Santo Tomas",
        "latitude": 14.1079,
        "longitude": 121.1414,
        "connection": {
          "asn": 9299,
          "org": "Philippine Long Distance Telephone Co.",
          "isp": "Philippine Long Distance Telephone Co."
        }
      }
      ''';
      final geo = parseIpWhoJson(sample);
      expect(geo, isNotNull);
      expect(geo!.city, 'Santo Tomas');
      expect(geo.formattedLocation, 'Santo Tomas, Calabarzon, Philippines');
      expect(geo.isp, 'Philippine Long Distance Telephone Co.');
      expect(geo.asn, 9299);
    });

    test('parseCloudflareMetaJson extracts client and colo coordinates', () {
      final meta = parseCloudflareMetaJson({
        'clientIp': '1.2.3.4',
        'asn': 9299,
        'asOrganization': 'LCN_HOME Customer',
        'country': 'PH',
        'city': 'Santo Tomas',
        'region': 'Calabarzon',
        'latitude': '14.1079',
        'longitude': '121.14136',
        'colo': {
          'iata': 'HKG',
          'city': 'Hong Kong',
          'cca2': 'HK',
          'lat': 22.3089,
          'lon': 113.915,
        },
      });
      expect(meta.clientLocation, 'Santo Tomas, Calabarzon, PH');
      expect(meta.serverLocation, 'Hong Kong, HK (HKG)');
      expect(meta.coloLat, closeTo(22.3089, 1e-4));
    });

    test('extractMlabMetroCode and formatLocationParts deduplicate cleanly', () {
      expect(
        extractMlabMetroCode('mlab3-mnl01.mlab-oti.measurement-lab.org'),
        'MNL',
      );
      expect(
        formatLocationParts(
          city: 'Singapore',
          region: 'Singapore',
          country: 'Singapore',
          code: 'SIN',
        ),
        'Singapore (SIN)',
      );
    });
  });

  test('ndt7 measurement parsing', () {
    final m = parseNdt7Measurement(
      '{"TCPInfo":{"BytesSent":1000,"BytesRetrans":10,"BytesReceived":5}}',
    );
    expect(m?.bytesSent, 1000);
    expect(m?.bytesRetrans, 10);
    expect(m?.bytesReceived, 5);
    expect(parseNdt7Measurement('not json'), isNull);
    expect(parseNdt7Measurement('{"AppInfo":{}}'), isNull);
  });

  test('result JSON round-trip, distance, bufferbloat, and activity ratings', () {
    final r = SpeedTestResult(
      timestamp: DateTime.utc(2026, 12, 21),
      provider: ServerProvider.mlab,
      serverName: 'mlab3-mnl01.mlab-oti.measurement-lab.org',
      serverLocation: 'Manila, Philippines (MNL)',
      serverHostOrg: 'Advanced Science And Technology Institute',
      serverIp: '2001:d18:0:35::37',
      serverLat: 14.6042,
      serverLon: 120.9822,
      isp: 'Philippine Long Distance Telephone Co.',
      clientLocation: 'Santo Tomas, Calabarzon, Philippines',
      clientLat: 14.1079,
      clientLon: 121.1414,
      clientAsn: 9299,
      downloadMbps: 250,
      uploadMbps: 40,
      idlePingMs: 12,
      idleJitterMs: 3,
      downloadLoadedPingMs: 30,
      uploadLoadedPingMs: 24,
      lossPercent: 0.1,
    );
    final back = SpeedTestResult.fromJson(r.toJson());
    expect(back.downloadMbps, 250);
    expect(back.provider, ServerProvider.mlab);
    expect(back.clientLocation, 'Santo Tomas, Calabarzon, Philippines');
    expect(back.serverHostOrg, 'Advanced Science And Technology Institute');
    expect(back.distanceKm, closeTo(57.8, 2.0));
    expect(back.bufferbloatMs, 18);
    expect(back.bufferbloatGrade, 'A');

    final ratings = back.activityRatings;
    expect(ratings.length, 5);
    expect(
      ratings.firstWhere((a) => a.kind == ActivityKind.gaming).tier,
      ActivityTier.great,
    );
    expect(
      ratings.firstWhere((a) => a.kind == ActivityKind.streaming).tier,
      ActivityTier.great,
    );
    expect(
      ratings.firstWhere((a) => a.kind == ActivityKind.videoCalls).tier,
      ActivityTier.great,
    );
  });

  test('activity ratings reflect poor connections accurately', () {
    final slow = SpeedTestResult(
      timestamp: DateTime.utc(2026, 12, 21),
      provider: ServerProvider.cloudflare,
      downloadMbps: 2.5,
      uploadMbps: 0.8,
      idlePingMs: 180,
      idleJitterMs: 65,
      downloadLoadedPingMs: 420,
      uploadLoadedPingMs: 500,
      lossPercent: 4.5,
    );
    final ratings = slow.activityRatings;
    for (final a in ratings) {
      expect(a.tier, ActivityTier.poor);
    }
  });

  testWidgets('app shows route card, activity ratings, and tabs', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      FlickrApp(settings: SettingsStore(prefs), history: HistoryStore(prefs)),
    );
    expect(find.text('Flickr'), findsOneWidget);
    expect(find.text('Start Test'), findsOneWidget);
    expect(find.text('CONNECTION ROUTE'), findsOneWidget);
    expect(find.text('EXPERIENCE RATINGS'), findsOneWidget);
    expect(find.text('Gaming'), findsOneWidget);
    expect(find.text('Streaming'), findsOneWidget);
    expect(find.text('Video Calls'), findsOneWidget);

    await tester.tap(find.byIcon(CupertinoIcons.gear));
    await tester.pumpAndSettle();
    expect(find.text('TEST SERVER'), findsOneWidget);
  });

  testWidgets('route and activity cards render completed test results', (
    tester,
  ) async {
    final result = SpeedTestResult(
      timestamp: DateTime.utc(2026, 12, 21),
      provider: ServerProvider.mlab,
      serverLocation: 'Manila, Philippines (MNL)',
      serverHostOrg: 'PREGINET',
      serverLat: 14.6042,
      serverLon: 120.9822,
      isp: 'PLDT',
      clientLocation: 'Santo Tomas, Philippines',
      clientLat: 14.1079,
      clientLon: 121.1414,
      clientAsn: 9299,
      downloadMbps: 120,
      uploadMbps: 50,
      idlePingMs: 15,
      idleJitterMs: 4,
      downloadLoadedPingMs: 28,
      uploadLoadedPingMs: 32,
      lossPercent: 0,
    );

    await tester.pumpWidget(
      CupertinoApp(
        home: CupertinoPageScaffold(
          child: SingleChildScrollView(
            child: Column(
              children: [
                ConnectionRouteCard(
                  provider: ServerProvider.mlab,
                  result: result,
                ),
                ActivityRatingsCard(result: result),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.text('Santo Tomas, Philippines'), findsOneWidget);
    expect(find.text('Manila, Philippines (MNL)'), findsOneWidget);
    expect(find.text('~58 km'), findsOneWidget);
    expect(find.text('4K UHD & HDR ready'), findsOneWidget);
    expect(find.text('Great'), findsWidgets);
  });
}
