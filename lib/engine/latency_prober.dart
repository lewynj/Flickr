import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'stats.dart';

/// Measures round-trip latency with tiny HTTP requests over a kept-alive
/// connection to Cloudflare's speed endpoint. Server processing time reported
/// in the `Server-Timing` header is subtracted so we approximate network RTT.
class LatencyProber {
  LatencyProber({Uri? endpoint, this.userAgent = 'Flickr'})
    : _uri =
          endpoint ?? Uri.parse('https://speed.cloudflare.com/__down?bytes=0'),
      _client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 5)
        ..idleTimeout = const Duration(seconds: 30)
        ..maxConnectionsPerHost = 1;

  final Uri _uri;
  final HttpClient _client;
  final String userAgent;
  bool _closed = false;

  /// Returns latency in ms, or null if the probe was lost / timed out.
  Future<double?> probe({Duration timeout = const Duration(seconds: 2)}) async {
    if (_closed) return null;
    final sw = Stopwatch()..start();
    try {
      final req = await _client.getUrl(_uri).timeout(timeout);
      req.headers.set(HttpHeaders.userAgentHeader, userAgent);
      final res = await req.close().timeout(timeout);
      await res.drain<void>().timeout(timeout);
      sw.stop();
      var ms = sw.elapsedMicroseconds / 1000;
      // Cloudflare reports edge + worker processing time. Subtract their sum
      // when it is plausible, otherwise just the (always smaller) edge time.
      final header = res.headers['server-timing']?.join(',');
      final total = sumServerTiming(header);
      final smallest = parseServerTiming(header, smallest: true);
      if (total != null && total < ms) {
        ms -= total;
      } else if (smallest != null && smallest < ms) {
        ms -= smallest;
      }
      return math.max(0.1, ms);
    } catch (_) {
      return null;
    }
  }

  /// Opens the connection (TCP + TLS) so later probes measure only RTT.
  Future<void> warmUp() async {
    await probe(timeout: const Duration(seconds: 5));
  }

  /// Continuously probes until [stop] is called. Used for loaded latency.
  LoadedLatencySession startContinuous({
    Duration interval = const Duration(milliseconds: 250),
  }) {
    final session = LoadedLatencySession._();
    () async {
      while (!session._stopped && !_closed) {
        final started = DateTime.now();
        final v = await probe();
        if (session._stopped) break;
        session._record(v);
        final wait = interval - DateTime.now().difference(started);
        if (wait > Duration.zero) await Future<void>.delayed(wait);
      }
      session._done.complete();
    }();
    return session;
  }

  void close() {
    _closed = true;
    _client.close(force: true);
  }
}

class LoadedLatencySession {
  LoadedLatencySession._();

  final List<double> samples = [];
  int sent = 0;
  bool _stopped = false;
  final Completer<void> _done = Completer<void>();

  void _record(double? v) {
    sent++;
    if (v != null) samples.add(v);
  }

  int get lost => sent - samples.length;

  Future<void> stop() {
    _stopped = true;
    return _done.future.timeout(const Duration(seconds: 3), onTimeout: () {});
  }

  double? get medianMs => median(samples);
}
