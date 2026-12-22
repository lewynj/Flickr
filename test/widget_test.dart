import 'package:flickr/engine/models.dart';
import 'package:flickr/engine/ndt7_backend.dart';
import 'package:flickr/engine/stats.dart';
import 'package:flickr/main.dart';
import 'package:flickr/state/stores.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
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

  test('result JSON round-trip and bufferbloat grade', () {
    final r = SpeedTestResult(
      timestamp: DateTime.utc(2026, 12, 21),
      provider: ServerProvider.mlab,
      downloadMbps: 250,
      uploadMbps: 40,
      idlePingMs: 12,
      downloadLoadedPingMs: 50,
      uploadLoadedPingMs: 30,
    );
    final back = SpeedTestResult.fromJson(r.toJson());
    expect(back.downloadMbps, 250);
    expect(back.provider, ServerProvider.mlab);
    expect(back.bufferbloatMs, 38);
    expect(back.bufferbloatGrade, 'B');
  });

  testWidgets('app shows the test screen and tabs', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      FlickrApp(settings: SettingsStore(prefs), history: HistoryStore(prefs)),
    );
    expect(find.text('Flickr'), findsOneWidget);
    expect(find.text('Start Test'), findsOneWidget);
    expect(find.text('History'), findsOneWidget);

    await tester.tap(find.byIcon(CupertinoIcons.gear));
    await tester.pumpAndSettle();
    expect(find.text('TEST SERVER'), findsOneWidget);
  });
}
