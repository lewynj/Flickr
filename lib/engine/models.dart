import 'dart:math' as math;

/// Which independent backend the test runs against.
enum ServerProvider {
  mlab('M-Lab', 'Measurement Lab · open, ISP-neutral servers'),
  cloudflare('Cloudflare', 'Cloudflare edge network');

  const ServerProvider(this.label, this.description);
  final String label;
  final String description;

  static ServerProvider fromName(String? name) => ServerProvider.values
      .firstWhere((p) => p.name == name, orElse: () => ServerProvider.mlab);
}

enum TestPhase {
  idle('Ready'),
  connecting('Connecting'),
  latency('Ping'),
  download('Download'),
  upload('Upload'),
  done('Done'),
  error('Error');

  const TestPhase(this.label);
  final String label;

  bool get isRunning =>
      this == connecting ||
      this == latency ||
      this == download ||
      this == upload;
}

/// Live progress emitted by [SpeedTestEngine] while a test runs.
class SpeedTestProgress {
  const SpeedTestProgress({
    required this.phase,
    required this.result,
    this.phaseProgress = 0,
    this.currentMbps,
    this.currentPingMs,
    this.message,
  });

  final TestPhase phase;

  /// 0..1 progress through the current phase.
  final double phaseProgress;
  final double? currentMbps;
  final double? currentPingMs;
  final SpeedTestResult result;
  final String? message;
}

/// The outcome of a full test. Fields fill in as phases complete.
class SpeedTestResult {
  const SpeedTestResult({
    required this.timestamp,
    required this.provider,
    this.serverName,
    this.serverLocation,
    this.isp,
    this.clientIp,
    this.downloadMbps,
    this.uploadMbps,
    this.idlePingMs,
    this.idleJitterMs,
    this.downloadLoadedPingMs,
    this.uploadLoadedPingMs,
    this.lossPercent,
    this.lossSource,
  });

  final DateTime timestamp;
  final ServerProvider provider;
  final String? serverName;
  final String? serverLocation;
  final String? isp;
  final String? clientIp;
  final double? downloadMbps;
  final double? uploadMbps;
  final double? idlePingMs;
  final double? idleJitterMs;
  final double? downloadLoadedPingMs;
  final double? uploadLoadedPingMs;
  final double? lossPercent;

  /// How loss was measured: 'tcp-retrans' (server TCP retransmissions) or
  /// 'probe' (unanswered latency probes).
  final String? lossSource;

  /// Extra latency added under load — the classic bufferbloat number.
  double? get bufferbloatMs {
    if (idlePingMs == null) return null;
    final loaded = [
      downloadLoadedPingMs,
      uploadLoadedPingMs,
    ].whereType<double>();
    if (loaded.isEmpty) return null;
    return math.max(0, loaded.reduce(math.max) - idlePingMs!);
  }

  /// A–F grade for bufferbloat, using the widely used Waveform thresholds.
  String? get bufferbloatGrade {
    final b = bufferbloatMs;
    if (b == null) return null;
    if (b < 5) return 'A+';
    if (b < 30) return 'A';
    if (b < 60) return 'B';
    if (b < 200) return 'C';
    if (b < 400) return 'D';
    return 'F';
  }

  SpeedTestResult copyWith({
    ServerProvider? provider,
    String? serverName,
    String? serverLocation,
    String? isp,
    String? clientIp,
    double? downloadMbps,
    double? uploadMbps,
    double? idlePingMs,
    double? idleJitterMs,
    double? downloadLoadedPingMs,
    double? uploadLoadedPingMs,
    double? lossPercent,
    String? lossSource,
  }) {
    return SpeedTestResult(
      timestamp: timestamp,
      provider: provider ?? this.provider,
      serverName: serverName ?? this.serverName,
      serverLocation: serverLocation ?? this.serverLocation,
      isp: isp ?? this.isp,
      clientIp: clientIp ?? this.clientIp,
      downloadMbps: downloadMbps ?? this.downloadMbps,
      uploadMbps: uploadMbps ?? this.uploadMbps,
      idlePingMs: idlePingMs ?? this.idlePingMs,
      idleJitterMs: idleJitterMs ?? this.idleJitterMs,
      downloadLoadedPingMs: downloadLoadedPingMs ?? this.downloadLoadedPingMs,
      uploadLoadedPingMs: uploadLoadedPingMs ?? this.uploadLoadedPingMs,
      lossPercent: lossPercent ?? this.lossPercent,
      lossSource: lossSource ?? this.lossSource,
    );
  }

  Map<String, dynamic> toJson() => {
    'timestamp': timestamp.toIso8601String(),
    'provider': provider.name,
    'serverName': serverName,
    'serverLocation': serverLocation,
    'isp': isp,
    'clientIp': clientIp,
    'downloadMbps': downloadMbps,
    'uploadMbps': uploadMbps,
    'idlePingMs': idlePingMs,
    'idleJitterMs': idleJitterMs,
    'downloadLoadedPingMs': downloadLoadedPingMs,
    'uploadLoadedPingMs': uploadLoadedPingMs,
    'lossPercent': lossPercent,
    'lossSource': lossSource,
  };

  factory SpeedTestResult.fromJson(Map<String, dynamic> json) {
    double? d(String k) => (json[k] as num?)?.toDouble();
    return SpeedTestResult(
      timestamp: DateTime.parse(json['timestamp'] as String),
      provider: ServerProvider.fromName(json['provider'] as String?),
      serverName: json['serverName'] as String?,
      serverLocation: json['serverLocation'] as String?,
      isp: json['isp'] as String?,
      clientIp: json['clientIp'] as String?,
      downloadMbps: d('downloadMbps'),
      uploadMbps: d('uploadMbps'),
      idlePingMs: d('idlePingMs'),
      idleJitterMs: d('idleJitterMs'),
      downloadLoadedPingMs: d('downloadLoadedPingMs'),
      uploadLoadedPingMs: d('uploadLoadedPingMs'),
      lossPercent: d('lossPercent'),
      lossSource: json['lossSource'] as String?,
    );
  }
}
