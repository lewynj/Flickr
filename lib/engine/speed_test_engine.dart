import 'dart:async';

import 'cloudflare_backend.dart';
import 'latency_prober.dart';
import 'models.dart';
import 'ndt7_backend.dart';
import 'stats.dart';

/// Runs a complete test: discovery → idle latency → download → upload,
/// measuring loaded latency (bufferbloat) during both transfer phases.
///
/// Pure Dart (no Flutter imports) so it can also run from the command line.
class SpeedTestEngine {
  SpeedTestEngine({
    required this.provider,
    this.transferDuration = const Duration(seconds: 10),
    this.idleProbes = 20,
  });

  final ServerProvider provider;
  final Duration transferDuration;
  final int idleProbes;

  SpeedBackend? _backend;
  final List<LatencyProber> _probers = [];
  bool _cancelled = false;

  void cancel() {
    _cancelled = true;
    _backend?.cancel();
    for (final p in _probers) {
      p.close();
    }
  }

  Stream<SpeedTestProgress> run() {
    final controller = StreamController<SpeedTestProgress>();
    _run(controller.add)
        .then(
          (_) {},
          onError: (Object e) {
            if (!controller.isClosed) controller.addError(e);
          },
        )
        .whenComplete(() {
          for (final p in _probers) {
            p.close();
          }
          controller.close();
        });
    return controller.stream;
  }

  void _checkCancelled() {
    if (_cancelled) throw cancellation();
  }

  Future<void> _run(void Function(SpeedTestProgress) emit) async {
    var result = SpeedTestResult(timestamp: DateTime.now(), provider: provider);
    emit(SpeedTestProgress(phase: TestPhase.connecting, result: result));

    // 1. Discovery: connection metadata + server selection.
    final metaFuture = ConnectionMeta.fetch();
    SpeedBackend backend;
    String? fallbackNote;
    if (provider == ServerProvider.mlab) {
      backend = Ndt7Backend();
      try {
        await backend.prepare();
      } catch (_) {
        _checkCancelled();
        fallbackNote = 'M-Lab unavailable, using Cloudflare';
        backend = CloudflareBackend(meta: await metaFuture);
        await backend.prepare();
        result = result.copyWith(provider: ServerProvider.cloudflare);
      }
    } else {
      backend = CloudflareBackend(meta: await metaFuture);
      await backend.prepare();
    }
    _backend = backend;
    _checkCancelled();
    final meta = await metaFuture;
    result = result.copyWith(
      serverName: backend.serverName,
      serverLocation: backend.serverLocation,
      serverHostOrg: backend.serverHostOrg,
      serverIp: backend.serverIp,
      serverLat: backend.serverLat,
      serverLon: backend.serverLon,
      isp: meta?.isp,
      clientIp: meta?.clientIp,
      clientLocation: meta?.clientLocation,
      clientLat: meta?.clientLat,
      clientLon: meta?.clientLon,
      clientAsn: meta?.asn,
    );
    emit(
      SpeedTestProgress(
        phase: TestPhase.connecting,
        result: result,
        phaseProgress: 1,
        message: fallbackNote,
      ),
    );

    // 2. Idle latency & jitter.
    final idle = LatencyProber();
    _probers.add(idle);
    await idle.warmUp();
    final samples = <double>[];
    var lost = 0;
    for (var i = 0; i < idleProbes; i++) {
      _checkCancelled();
      final v = await idle.probe();
      if (v == null) {
        lost++;
      } else {
        samples.add(v);
      }
      result = result.copyWith(
        idlePingMs: median(samples),
        idleJitterMs: jitter(samples),
      );
      emit(
        SpeedTestProgress(
          phase: TestPhase.latency,
          result: result,
          phaseProgress: (i + 1) / idleProbes,
          currentPingMs: v,
          message: fallbackNote,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 60));
    }
    idle.close();
    _checkCancelled();
    if (samples.isEmpty) throw StateError('Could not reach the test server');

    // 3. Download with loaded latency.
    var loadedProber = LatencyProber();
    _probers.add(loadedProber);
    await loadedProber.warmUp();
    var session = loadedProber.startContinuous();
    final down = await backend.download(transferDuration, (mbps, p) {
      emit(
        SpeedTestProgress(
          phase: TestPhase.download,
          result: result,
          phaseProgress: p,
          currentMbps: mbps,
          message: fallbackNote,
        ),
      );
    });
    await session.stop();
    loadedProber.close();
    lost += session.lost;
    final probeTotal = idleProbes + session.sent;
    result = result.copyWith(
      downloadMbps: down.mbps,
      downloadLoadedPingMs: session.medianMs,
    );
    emit(
      SpeedTestProgress(
        phase: TestPhase.download,
        result: result,
        phaseProgress: 1,
        currentMbps: down.mbps,
        message: fallbackNote,
      ),
    );
    _checkCancelled();

    // 4. Upload with loaded latency.
    loadedProber = LatencyProber();
    _probers.add(loadedProber);
    await loadedProber.warmUp();
    session = loadedProber.startContinuous();
    final up = await backend.upload(transferDuration, (mbps, p) {
      emit(
        SpeedTestProgress(
          phase: TestPhase.upload,
          result: result,
          phaseProgress: p,
          currentMbps: mbps,
          message: fallbackNote,
        ),
      );
    });
    await session.stop();
    loadedProber.close();
    lost += session.lost;

    final double lossPercent;
    final String lossSource;
    if (down.lossPercent != null) {
      lossPercent = down.lossPercent!;
      lossSource = 'tcp-retrans';
    } else {
      final total = probeTotal + session.sent;
      lossPercent = total == 0 ? 0 : lost / total * 100;
      lossSource = 'probe';
    }

    result = result.copyWith(
      uploadMbps: up.mbps,
      uploadLoadedPingMs: session.medianMs,
      lossPercent: lossPercent,
      lossSource: lossSource,
    );
    emit(
      SpeedTestProgress(
        phase: TestPhase.done,
        result: result,
        phaseProgress: 1,
        currentMbps: up.mbps,
        message: fallbackNote,
      ),
    );
  }
}
