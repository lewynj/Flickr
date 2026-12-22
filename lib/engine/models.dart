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

/// Real-world activity categories rated after a speed test completes.
enum ActivityKind {
  gaming('Gaming'),
  streaming('Streaming'),
  videoCalls('Video Calls'),
  browsing('Web & Social'),
  uploads('Live & Uploads');

  const ActivityKind(this.title);
  final String title;
}

/// 4-tier quality rating for an [ActivityKind].
enum ActivityTier {
  great('Great', 4),
  good('Good', 3),
  fair('Fair', 2),
  poor('Poor', 1);

  const ActivityTier(this.label, this.level);
  final String label;

  /// 1 (Poor) through 4 (Great).
  final int level;
}

/// Rating of how well the measured connection performs for a given activity.
class ActivityRating {
  const ActivityRating({
    required this.kind,
    required this.tier,
    required this.detail,
  });

  final ActivityKind kind;
  final ActivityTier tier;
  final String detail;

  String get title => kind.title;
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
    this.serverHostOrg,
    this.serverIp,
    this.serverLat,
    this.serverLon,
    this.isp,
    this.clientIp,
    this.clientLocation,
    this.clientLat,
    this.clientLon,
    this.clientAsn,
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
  final String? serverHostOrg;
  final String? serverIp;
  final double? serverLat;
  final double? serverLon;
  final String? isp;
  final String? clientIp;
  final String? clientLocation;
  final double? clientLat;
  final double? clientLon;
  final int? clientAsn;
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

  /// Straight-line great-circle distance in kilometers between the user and
  /// the test server host, when both coordinates are available.
  double? get distanceKm {
    if (clientLat == null ||
        clientLon == null ||
        serverLat == null ||
        serverLon == null) {
      return null;
    }
    return haversineKm(clientLat!, clientLon!, serverLat!, serverLon!);
  }

  /// Extra latency added under load, the classic bufferbloat number.
  double? get bufferbloatMs {
    if (idlePingMs == null) return null;
    final loaded = [
      downloadLoadedPingMs,
      uploadLoadedPingMs,
    ].whereType<double>();
    if (loaded.isEmpty) return null;
    return math.max(0, loaded.reduce(math.max) - idlePingMs!);
  }

  /// A-F grade for bufferbloat, using the widely used Waveform thresholds.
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

  /// Whether enough metrics exist to rate real-world activities.
  bool get hasActivityRatings =>
      downloadMbps != null && uploadMbps != null && idlePingMs != null;

  /// Activity ratings for Gaming, Streaming, Video Calls, Web & Social, and
  /// Live & Uploads. Empty until download, upload, and ping are measured.
  List<ActivityRating> get activityRatings {
    if (!hasActivityRatings) return const [];
    final down = downloadMbps!;
    final up = uploadMbps!;
    final ping = idlePingMs!;
    final jit = idleJitterMs ?? 0;
    final bloat = bufferbloatMs ?? 0;
    final loss = lossPercent ?? 0;

    return [
      _rateGaming(down, up, ping, jit, bloat, loss),
      _rateStreaming(down, loss),
      _rateVideoCalls(down, up, ping, jit, bloat, loss),
      _rateBrowsing(down, ping),
      _rateUploads(up, loss),
    ];
  }

  static ActivityRating _rateGaming(
    double down,
    double up,
    double ping,
    double jitter,
    double bloat,
    double loss,
  ) {
    if (ping <= 35 &&
        jitter <= 10 &&
        bloat <= 30 &&
        loss <= 0.5 &&
        down >= 15 &&
        up >= 5) {
      return const ActivityRating(
        kind: ActivityKind.gaming,
        tier: ActivityTier.great,
        detail: 'Low ping & smooth under load',
      );
    }
    if (ping <= 70 &&
        jitter <= 25 &&
        bloat <= 75 &&
        loss <= 1.5 &&
        down >= 5 &&
        up >= 2) {
      return ActivityRating(
        kind: ActivityKind.gaming,
        tier: ActivityTier.good,
        detail: bloat > 35 ? 'Playable · mild lag under load' : 'Stable ping',
      );
    }
    if (ping <= 120 && jitter <= 50 && loss <= 3.0 && down >= 3 && up >= 1) {
      return ActivityRating(
        kind: ActivityKind.gaming,
        tier: ActivityTier.fair,
        detail: bloat > 75
            ? 'Latency spikes under load'
            : 'Noticeable ping delay',
      );
    }
    return ActivityRating(
      kind: ActivityKind.gaming,
      tier: ActivityTier.poor,
      detail: loss > 3.0 ? 'High packet loss' : 'High ping or instability',
    );
  }

  static ActivityRating _rateStreaming(double down, double loss) {
    if (down >= 35 && loss <= 1.0) {
      return const ActivityRating(
        kind: ActivityKind.streaming,
        tier: ActivityTier.great,
        detail: '4K UHD & HDR ready',
      );
    }
    if (down >= 15 && loss <= 2.0) {
      return const ActivityRating(
        kind: ActivityKind.streaming,
        tier: ActivityTier.good,
        detail: '1080p Full HD smooth',
      );
    }
    if (down >= 5) {
      return const ActivityRating(
        kind: ActivityKind.streaming,
        tier: ActivityTier.fair,
        detail: '720p HD playback',
      );
    }
    return const ActivityRating(
      kind: ActivityKind.streaming,
      tier: ActivityTier.poor,
      detail: 'Buffering likely',
    );
  }

  static ActivityRating _rateVideoCalls(
    double down,
    double up,
    double ping,
    double jitter,
    double bloat,
    double loss,
  ) {
    if (up >= 10 &&
        down >= 15 &&
        ping <= 60 &&
        jitter <= 20 &&
        bloat <= 60 &&
        loss <= 1.0) {
      return const ActivityRating(
        kind: ActivityKind.videoCalls,
        tier: ActivityTier.great,
        detail: 'Crisp HD group calls',
      );
    }
    if (up >= 4 &&
        down >= 6 &&
        ping <= 100 &&
        jitter <= 35 &&
        bloat <= 120 &&
        loss <= 2.0) {
      return const ActivityRating(
        kind: ActivityKind.videoCalls,
        tier: ActivityTier.good,
        detail: 'Smooth HD calls',
      );
    }
    if (up >= 1.5 && down >= 3 && ping <= 160 && loss <= 3.5) {
      return const ActivityRating(
        kind: ActivityKind.videoCalls,
        tier: ActivityTier.fair,
        detail: 'Standard video quality',
      );
    }
    return const ActivityRating(
      kind: ActivityKind.videoCalls,
      tier: ActivityTier.poor,
      detail: 'Audio-only recommended',
    );
  }

  static ActivityRating _rateBrowsing(double down, double ping) {
    if (down >= 25 && ping <= 80) {
      return const ActivityRating(
        kind: ActivityKind.browsing,
        tier: ActivityTier.great,
        detail: 'Instant page loads',
      );
    }
    if (down >= 10 && ping <= 150) {
      return const ActivityRating(
        kind: ActivityKind.browsing,
        tier: ActivityTier.good,
        detail: 'Snappy feeds & audio',
      );
    }
    if (down >= 3) {
      return const ActivityRating(
        kind: ActivityKind.browsing,
        tier: ActivityTier.fair,
        detail: 'Everyday browsing',
      );
    }
    return const ActivityRating(
      kind: ActivityKind.browsing,
      tier: ActivityTier.poor,
      detail: 'Slow media loading',
    );
  }

  static ActivityRating _rateUploads(double up, double loss) {
    if (up >= 25 && loss <= 1.0) {
      return const ActivityRating(
        kind: ActivityKind.uploads,
        tier: ActivityTier.great,
        detail: '1080p60 live & fast backups',
      );
    }
    if (up >= 10 && loss <= 2.0) {
      return const ActivityRating(
        kind: ActivityKind.uploads,
        tier: ActivityTier.good,
        detail: '1080p live & steady sync',
      );
    }
    if (up >= 4) {
      return const ActivityRating(
        kind: ActivityKind.uploads,
        tier: ActivityTier.fair,
        detail: '720p live & light uploads',
      );
    }
    return const ActivityRating(
      kind: ActivityKind.uploads,
      tier: ActivityTier.poor,
      detail: 'Slow cloud uploads',
    );
  }

  SpeedTestResult copyWith({
    ServerProvider? provider,
    String? serverName,
    String? serverLocation,
    String? serverHostOrg,
    String? serverIp,
    double? serverLat,
    double? serverLon,
    String? isp,
    String? clientIp,
    String? clientLocation,
    double? clientLat,
    double? clientLon,
    int? clientAsn,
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
      serverHostOrg: serverHostOrg ?? this.serverHostOrg,
      serverIp: serverIp ?? this.serverIp,
      serverLat: serverLat ?? this.serverLat,
      serverLon: serverLon ?? this.serverLon,
      isp: isp ?? this.isp,
      clientIp: clientIp ?? this.clientIp,
      clientLocation: clientLocation ?? this.clientLocation,
      clientLat: clientLat ?? this.clientLat,
      clientLon: clientLon ?? this.clientLon,
      clientAsn: clientAsn ?? this.clientAsn,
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
    'serverHostOrg': serverHostOrg,
    'serverIp': serverIp,
    'serverLat': serverLat,
    'serverLon': serverLon,
    'isp': isp,
    'clientIp': clientIp,
    'clientLocation': clientLocation,
    'clientLat': clientLat,
    'clientLon': clientLon,
    'clientAsn': clientAsn,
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
    int? i(String k) => (json[k] as num?)?.toInt();
    return SpeedTestResult(
      timestamp: DateTime.parse(json['timestamp'] as String),
      provider: ServerProvider.fromName(json['provider'] as String?),
      serverName: json['serverName'] as String?,
      serverLocation: json['serverLocation'] as String?,
      serverHostOrg: json['serverHostOrg'] as String?,
      serverIp: json['serverIp'] as String?,
      serverLat: d('serverLat'),
      serverLon: d('serverLon'),
      isp: json['isp'] as String?,
      clientIp: json['clientIp'] as String?,
      clientLocation: json['clientLocation'] as String?,
      clientLat: d('clientLat'),
      clientLon: d('clientLon'),
      clientAsn: i('clientAsn'),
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

/// Great-circle distance in kilometers between two lat/lon points.
double haversineKm(double lat1, double lon1, double lat2, double lon2) {
  const earthRadiusKm = 6371.0;
  double toRad(double deg) => deg * math.pi / 180.0;
  final dLat = toRad(lat2 - lat1);
  final dLon = toRad(lon2 - lon1);
  final a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(toRad(lat1)) *
          math.cos(toRad(lat2)) *
          math.sin(dLon / 2) *
          math.sin(dLon / 2);
  final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  return earthRadiusKm * c;
}
