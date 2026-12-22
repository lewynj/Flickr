import 'package:cupertino_ui/cupertino_ui.dart';

import '../engine/cloudflare_backend.dart';
import '../engine/models.dart';
import '../state/stores.dart';
import '../state/test_controller.dart';
import 'style.dart';
import 'widgets/activity_ratings_card.dart';
import 'widgets/connection_route_card.dart';
import 'widgets/speed_gauge.dart';

class TestScreen extends StatelessWidget {
  const TestScreen({
    super.key,
    required this.controller,
    required this.settings,
  });

  final TestController controller;
  final SettingsStore settings;

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: FlickrColors.background(context),
      child: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([controller, settings]),
          builder: (context, _) => _body(context),
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final c = controller;
    final unit = settings.unit;
    final r = c.result;
    final phase = c.phase;

    final Color color;
    final String caption;
    String? center;
    switch (phase) {
      case TestPhase.upload:
        color = FlickrColors.upload;
        caption = 'Upload · ${unit.label}';
      case TestPhase.download:
        color = FlickrColors.download;
        caption = 'Download · ${unit.label}';
      case TestPhase.latency:
        color = FlickrColors.ping;
        caption = 'Ping · ms';
        center = formatMs(c.livePingMs);
      case TestPhase.connecting:
        color = FlickrColors.download;
        caption = 'Finding server…';
        center = '—';
      case TestPhase.done:
        color = FlickrColors.download;
        caption = 'Download · ${unit.label}';
        center = formatSpeed(r?.downloadMbps, unit);
      case TestPhase.idle:
      case TestPhase.error:
        color = FlickrColors.download;
        caption = unit.label;
        center = '0';
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final gaugeSize = (constraints.maxWidth - 64).clamp(200.0, 320.0);
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Column(
              children: [
                const SizedBox(height: 12),
                _Header(
                  result: r,
                  clientMeta: c.clientMeta,
                  provider: settings.provider,
                ),
                const SizedBox(height: 24),
                SpeedGauge(
                  mbps: phase == TestPhase.done
                      ? (r?.downloadMbps ?? 0)
                      : c.gaugeMbps,
                  color: color,
                  unit: unit,
                  caption: caption,
                  centerText: center,
                  progress: phase.isRunning ? c.phaseProgress : null,
                  size: gaugeSize,
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 20,
                  child: Text(
                    c.error ?? c.message ?? '',
                    style: TextStyle(
                      fontSize: 13,
                      color: c.error != null
                          ? FlickrColors.resolve(
                              context,
                              CupertinoColors.systemRed,
                            )
                          : FlickrColors.secondary(context),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _SpeedCard(
                        icon: CupertinoIcons.arrow_down,
                        label: 'Download',
                        value: formatSpeed(r?.downloadMbps, unit),
                        unit: unit.label,
                        color: FlickrColors.download,
                        active: phase == TestPhase.download,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _SpeedCard(
                        icon: CupertinoIcons.arrow_up,
                        label: 'Upload',
                        value: formatSpeed(r?.uploadMbps, unit),
                        unit: unit.label,
                        color: FlickrColors.upload,
                        active: phase == TestPhase.upload,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _LatencyCard(result: r),
                const SizedBox(height: 20),
                _ActionButton(controller: c),
                const SizedBox(height: 20),
                ConnectionRouteCard(
                  provider: settings.provider,
                  result: r,
                  clientMeta: c.clientMeta,
                  loadingMeta: c.loadingMeta,
                ),
                const SizedBox(height: 12),
                ActivityRatingsCard(result: r),
                const SizedBox(height: 28),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.result,
    required this.clientMeta,
    required this.provider,
  });

  final SpeedTestResult? result;
  final ConnectionMeta? clientMeta;
  final ServerProvider provider;

  @override
  Widget build(BuildContext context) {
    final r = result;
    final isp = r?.isp ?? clientMeta?.isp;
    final server = r == null
        ? provider.label
        : [
            r.provider.label,
            r.serverLocation,
          ].whereType<String>().where((s) => s.isNotEmpty).join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Flickr',
              style: TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.8,
                color: FlickrColors.label(context),
              ),
            ),
            const Spacer(),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Icon(
              CupertinoIcons.globe,
              size: 14,
              color: FlickrColors.secondary(context),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                isp == null ? server : '$isp · $server',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  color: FlickrColors.secondary(context),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child, this.padding = const EdgeInsets.all(16)});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: FlickrColors.card(context),
        borderRadius: BorderRadius.circular(16),
      ),
      child: child,
    );
  }
}

class _SpeedCard extends StatelessWidget {
  const _SpeedCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.unit,
    required this.color,
    required this.active,
  });

  final IconData icon;
  final String label;
  final String value;
  final String unit;
  final Color color;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final c = FlickrColors.resolve(context, color);
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 250),
      opacity: active || value != '—' ? 1 : 0.6,
      child: _Card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 15, color: c),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: FlickrColors.secondary(context),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  active ? '···' : value,
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w300,
                    letterSpacing: -0.8,
                    color: FlickrColors.label(context),
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  unit,
                  style: TextStyle(
                    fontSize: 13,
                    color: FlickrColors.secondary(context),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LatencyCard extends StatelessWidget {
  const _LatencyCard({required this.result});
  final SpeedTestResult? result;

  @override
  Widget build(BuildContext context) {
    final r = result;
    final grade = r?.bufferbloatGrade;
    return _Card(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      child: Column(
        children: [
          Row(
            children: [
              _Metric(
                label: 'Ping',
                value: formatMs(r?.idlePingMs),
                unit: 'ms',
              ),
              _Metric(
                label: 'Jitter',
                value: formatMs(r?.idleJitterMs),
                unit: 'ms',
              ),
              _Metric(
                label: 'Loss',
                value: formatPercent(r?.lossPercent),
                unit: '%',
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            child: Container(height: 0.5, color: FlickrColors.fill(context)),
          ),
          Row(
            children: [
              _Metric(
                label: 'Loaded Down',
                value: formatMs(r?.downloadLoadedPingMs),
                unit: 'ms',
              ),
              _Metric(
                label: 'Loaded Up',
                value: formatMs(r?.uploadLoadedPingMs),
                unit: 'ms',
              ),
              _Metric(label: 'Bufferbloat', value: grade ?? '—', unit: ''),
            ],
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value, required this.unit});
  final String label;
  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: FlickrColors.secondary(context),
            ),
          ),
          const SizedBox(height: 4),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: value,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w400,
                    color: FlickrColors.label(context),
                  ),
                ),
                if (unit.isNotEmpty && value != '—')
                  TextSpan(
                    text: ' $unit',
                    style: TextStyle(
                      fontSize: 12,
                      color: FlickrColors.secondary(context),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.controller});
  final TestController controller;

  @override
  Widget build(BuildContext context) {
    final running = controller.isRunning;
    final label = running
        ? 'Stop'
        : (controller.phase == TestPhase.done ? 'Test Again' : 'Start Test');
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: running
          ? CupertinoButton(
              color: FlickrColors.card(context),
              borderRadius: BorderRadius.circular(27),
              onPressed: controller.cancel,
              child: Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: FlickrColors.resolve(
                    context,
                    CupertinoColors.systemRed,
                  ),
                ),
              ),
            )
          : CupertinoButton.filled(
              borderRadius: BorderRadius.circular(27),
              onPressed: controller.start,
              child: Text(
                label,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
    );
  }
}
