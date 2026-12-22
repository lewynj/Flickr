import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../engine/cloudflare_backend.dart';
import '../engine/models.dart';
import '../engine/ndt7_backend.dart';
import '../engine/speed_test_engine.dart';
import 'stores.dart';

/// Drives a test run and exposes live state to the UI.
class TestController extends ChangeNotifier {
  TestController({required this.settings, required this.history});

  final SettingsStore settings;
  final HistoryStore history;

  SpeedTestEngine? _engine;
  StreamSubscription<SpeedTestProgress>? _sub;
  bool _disposed = false;

  TestPhase phase = TestPhase.idle;
  double phaseProgress = 0;
  double gaugeMbps = 0;
  double? livePingMs;
  SpeedTestResult? result;
  ConnectionMeta? clientMeta;
  bool loadingMeta = false;
  String? message;
  String? error;

  bool get isRunning => phase.isRunning;

  /// Prefetches the user's current ISP, IP, and location so the route card is
  /// populated before the first test runs.
  Future<void> refreshClientMeta() async {
    if (loadingMeta || _disposed) return;
    loadingMeta = true;
    notifyListeners();
    try {
      final meta = await ConnectionMeta.fetch();
      if (!_disposed && meta != null) {
        clientMeta = meta;
      }
    } finally {
      loadingMeta = false;
      if (!_disposed) notifyListeners();
    }
  }

  void start() {
    if (isRunning) return;
    HapticFeedback.lightImpact();
    error = null;
    message = null;
    gaugeMbps = 0;
    livePingMs = null;
    result = null;
    phase = TestPhase.connecting;
    notifyListeners();

    final engine = SpeedTestEngine(provider: settings.provider);
    _engine = engine;
    _sub = engine.run().listen(
      (p) {
        final phaseChanged = p.phase != phase;
        phase = p.phase;
        phaseProgress = p.phaseProgress;
        result = p.result;
        message = p.message;
        livePingMs = p.currentPingMs ?? livePingMs;
        if (p.phase == TestPhase.download || p.phase == TestPhase.upload) {
          // Reset the needle at the start of each transfer phase.
          gaugeMbps = phaseChanged ? 0 : (p.currentMbps ?? gaugeMbps);
        }
        if (p.phase == TestPhase.done) {
          gaugeMbps = 0;
          history.add(p.result);
          HapticFeedback.mediumImpact();
        }
        notifyListeners();
      },
      onError: (Object e) {
        if (isCancellation(e)) {
          phase = TestPhase.idle;
        } else {
          phase = TestPhase.error;
          error = _friendly(e);
        }
        gaugeMbps = 0;
        notifyListeners();
      },
    );
  }

  void cancel() {
    _engine?.cancel();
    _sub?.cancel();
    _engine = null;
    phase = TestPhase.idle;
    gaugeMbps = 0;
    result = null;
    notifyListeners();
  }

  String _friendly(Object e) {
    final s = e.toString();
    if (s.contains('SocketException') || s.contains('Failed host lookup')) {
      return 'No internet connection.';
    }
    if (s.contains('Could not reach')) {
      return 'Could not reach the test server.';
    }
    return 'The test could not complete. Please try again.';
  }

  @override
  void dispose() {
    _disposed = true;
    _engine?.cancel();
    _sub?.cancel();
    super.dispose();
  }
}
