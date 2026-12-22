import 'dart:math' as math;

/// Median of [values], or null when empty.
double? median(List<double> values) {
  if (values.isEmpty) return null;
  final sorted = [...values]..sort();
  final mid = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[mid]
      : (sorted[mid - 1] + sorted[mid]) / 2;
}

/// Jitter as the mean absolute difference between consecutive samples
/// (the same definition RFC 3550 uses, without the smoothing filter).
double? jitter(List<double> values) {
  if (values.length < 2) return null;
  var sum = 0.0;
  for (var i = 1; i < values.length; i++) {
    sum += (values[i] - values[i - 1]).abs();
  }
  return sum / (values.length - 1);
}

/// Converts bytes transferred over [elapsed] into megabits per second.
double toMbps(int bytes, Duration elapsed) {
  final seconds = elapsed.inMicroseconds / 1e6;
  if (seconds <= 0) return 0;
  return bytes * 8 / seconds / 1e6;
}

/// Tracks cumulative bytes over time and reports a smoothed instantaneous
/// rate over a sliding window, which is what drives the live gauge.
class ThroughputMeter {
  ThroughputMeter({this.window = const Duration(milliseconds: 1000)});

  final Duration window;
  final Stopwatch _clock = Stopwatch();
  final List<(int micros, int bytes)> _samples = [];
  int _total = 0;

  int get totalBytes => _total;
  Duration get elapsed => _clock.elapsed;

  void start() {
    _clock
      ..reset()
      ..start();
    _samples
      ..clear()
      ..add((0, 0));
    _total = 0;
  }

  void stop() => _clock.stop();

  void add(int bytes) {
    _total += bytes;
  }

  /// Replace the running total (e.g. with a server-side byte count).
  void setTotal(int bytes) {
    _total = math.max(_total, bytes);
  }

  /// Records a sample and returns the current rate in Mbps.
  double sample() {
    final now = _clock.elapsedMicroseconds;
    _samples.add((now, _total));
    final cutoff = now - window.inMicroseconds;
    while (_samples.length > 2 && _samples[1].$1 <= cutoff) {
      _samples.removeAt(0);
    }
    final first = _samples.first;
    final dt = now - first.$1;
    if (dt <= 0) return 0;
    return (_total - first.$2) * 8 / dt; // bits per microsecond == Mbps
  }

  /// Average rate over the entire measurement.
  double averageMbps() => toMbps(_total, _clock.elapsed);
}

/// Parses a `Server-Timing` header and returns the largest (or, with
/// [smallest], the smallest) `dur` value in ms. Cloudflare reports several
/// overlapping durations; the smallest one is reliably pure server time.
double? parseServerTiming(String? header, {bool smallest = false}) {
  if (header == null || header.isEmpty) return null;
  double? best;
  for (final match in RegExp(r'dur=([0-9.]+)').allMatches(header)) {
    final v = double.tryParse(match.group(1)!);
    if (v != null && (best == null || (smallest ? v < best : v > best))) {
      best = v;
    }
  }
  return best;
}

/// Sum of all `dur` values in a `Server-Timing` header, in ms.
double? sumServerTiming(String? header) {
  if (header == null || header.isEmpty) return null;
  final values = RegExp(r'dur=([0-9.]+)')
      .allMatches(header)
      .map((m) => double.tryParse(m.group(1)!))
      .whereType<double>();
  if (values.isEmpty) return null;
  return values.fold<double>(0, (a, b) => a + b);
}

/// Maps a speed to a 0..1 gauge position on a logarithmic scale so that both
/// 5 Mbps and 900 Mbps connections get a meaningful amount of needle travel.
double gaugePosition(double mbps, {double maxMbps = 1000}) {
  if (mbps <= 0) return 0;
  final v = math.log(1 + mbps) / math.log(1 + maxMbps);
  return v.clamp(0.0, 1.0);
}
