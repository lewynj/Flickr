import 'package:cupertino_ui/cupertino_ui.dart';

import '../engine/models.dart';
import '../state/stores.dart';
import 'style.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({
    super.key,
    required this.history,
    required this.settings,
  });

  final HistoryStore history;
  final SettingsStore settings;

  Future<void> _confirmClear(BuildContext context) async {
    final ok = await showCupertinoModalPopup<bool>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: const Text('Delete all results?'),
        message: const Text(
          'This removes your saved test history from this device.',
        ),
        actions: [
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete All'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
      ),
    );
    if (ok == true) history.clear();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([history, settings]),
      builder: (context, _) {
        final items = history.items;
        final unit = settings.unit;
        return CupertinoPageScaffold(
          backgroundColor: FlickrColors.background(context),
          child: CustomScrollView(
            slivers: [
              CupertinoSliverNavigationBar(
                largeTitle: const Text('History'),
                backgroundColor: FlickrColors.background(context)
                    .withValues(alpha: 0.9),
                border: null,
                trailing: items.isEmpty
                    ? null
                    : CupertinoButton(
                        padding: EdgeInsets.zero,
                        onPressed: () => _confirmClear(context),
                        child: const Text('Clear'),
                      ),
              ),
              if (items.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          CupertinoIcons.clock,
                          size: 44,
                          color: FlickrColors.tertiary(context),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'No tests yet',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: FlickrColors.label(context),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Your results will appear here.',
                          style: TextStyle(
                            color: FlickrColors.secondary(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else ...[
                SliverToBoxAdapter(
                  child: _Summary(items: items, unit: unit),
                ),
                SliverToBoxAdapter(
                  child: CupertinoListSection.insetGrouped(
                    header: const Text('RECENT'),
                    children: [
                      for (final r in items)
                        Dismissible(
                          key: ValueKey(r.timestamp.toIso8601String()),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 20),
                            color: CupertinoColors.systemRed,
                            child: const Icon(
                              CupertinoIcons.delete,
                              color: CupertinoColors.white,
                            ),
                          ),
                          onDismissed: (_) => history.remove(r),
                          child: CupertinoListTile(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            title: Row(
                              children: [
                                _SpeedInline(
                                  icon: CupertinoIcons.arrow_down,
                                  color: FlickrColors.download,
                                  text: formatSpeed(r.downloadMbps, unit),
                                ),
                                const SizedBox(width: 14),
                                _SpeedInline(
                                  icon: CupertinoIcons.arrow_up,
                                  color: FlickrColors.upload,
                                  text: formatSpeed(r.uploadMbps, unit),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  unit.label,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: FlickrColors.secondary(context),
                                  ),
                                ),
                              ],
                            ),
                            subtitle: Text(
                              '${formatRelative(r.timestamp)} · ${r.provider.label}',
                            ),
                            additionalInfo: Text(
                              '${formatMs(r.idlePingMs)} ms',
                            ),
                            trailing: const CupertinoListTileChevron(),
                            onTap: () => Navigator.of(context).push(
                              CupertinoPageRoute<void>(
                                builder: (_) =>
                                    ResultDetailScreen(result: r, unit: unit),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _SpeedInline extends StatelessWidget {
  const _SpeedInline({
    required this.icon,
    required this.color,
    required this.text,
  });
  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: FlickrColors.resolve(context, color)),
        const SizedBox(width: 3),
        Text(
          text,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.items, required this.unit});
  final List<SpeedTestResult> items;
  final SpeedUnit unit;

  double? _avg(Iterable<double?> xs) {
    final v = xs.whereType<double>().toList();
    if (v.isEmpty) return null;
    return v.reduce((a, b) => a + b) / v.length;
  }

  @override
  Widget build(BuildContext context) {
    final down = _avg(items.map((e) => e.downloadMbps));
    final up = _avg(items.map((e) => e.uploadMbps));
    final ping = _avg(items.map((e) => e.idlePingMs));
    Widget cell(String label, String value, String u) => Expanded(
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
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w300,
              color: FlickrColors.label(context),
            ),
          ),
          Text(
            u,
            style: TextStyle(
              fontSize: 11,
              color: FlickrColors.tertiary(context),
            ),
          ),
        ],
      ),
    );
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: FlickrColors.card(context),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            'AVERAGE OF ${items.length} TEST${items.length == 1 ? '' : 'S'}',
            style: TextStyle(
              fontSize: 11,
              letterSpacing: 0.5,
              color: FlickrColors.secondary(context),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              cell('Download', formatSpeed(down, unit), unit.label),
              cell('Upload', formatSpeed(up, unit), unit.label),
              cell('Ping', formatMs(ping), 'ms'),
            ],
          ),
        ],
      ),
    );
  }
}

class ResultDetailScreen extends StatelessWidget {
  const ResultDetailScreen({
    super.key,
    required this.result,
    required this.unit,
  });

  final SpeedTestResult result;
  final SpeedUnit unit;

  @override
  Widget build(BuildContext context) {
    final r = result;
    CupertinoListTile row(String title, String value) =>
        CupertinoListTile(title: Text(title), additionalInfo: Text(value));
    final lossNote = r.lossSource == 'tcp-retrans'
        ? 'Loss is the share of data the server had to retransmit (TCP).'
        : 'Loss is the share of latency probes that went unanswered.';
    return CupertinoPageScaffold(
      backgroundColor: FlickrColors.background(context),
      navigationBar: CupertinoNavigationBar(
        middle: Text(formatRelative(r.timestamp)),
        previousPageTitle: 'History',
        backgroundColor: FlickrColors.background(context)
            .withValues(alpha: 0.9),
        border: null,
      ),
      child: SafeArea(
        child: ListView(
          children: [
            CupertinoListSection.insetGrouped(
              header: const Text('SPEED'),
              children: [
                row(
                  'Download',
                  '${formatSpeed(r.downloadMbps, unit)} ${unit.label}',
                ),
                row(
                  'Upload',
                  '${formatSpeed(r.uploadMbps, unit)} ${unit.label}',
                ),
              ],
            ),
            CupertinoListSection.insetGrouped(
              header: const Text('RESPONSIVENESS'),
              footer: Text(lossNote),
              children: [
                row('Ping (idle)', '${formatMs(r.idlePingMs)} ms'),
                row('Jitter', '${formatMs(r.idleJitterMs)} ms'),
                row(
                  'Ping during download',
                  '${formatMs(r.downloadLoadedPingMs)} ms',
                ),
                row(
                  'Ping during upload',
                  '${formatMs(r.uploadLoadedPingMs)} ms',
                ),
                row(
                  'Bufferbloat',
                  r.bufferbloatMs == null
                      ? '—'
                      : '+${formatMs(r.bufferbloatMs)} ms · ${r.bufferbloatGrade}',
                ),
                row('Loss', '${formatPercent(r.lossPercent)} %'),
              ],
            ),
            if (r.hasActivityRatings)
              CupertinoListSection.insetGrouped(
                header: const Text('EXPERIENCE RATINGS'),
                children: [
                  for (final rating in r.activityRatings)
                    CupertinoListTile(
                      leading: Icon(
                        activityIcon(rating.kind),
                        color: FlickrColors.tierColor(context, rating.tier),
                        size: 20,
                      ),
                      title: Text(rating.title),
                      subtitle: Text(rating.detail),
                      additionalInfo: Text(
                        rating.tier.label,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: FlickrColors.tierColor(context, rating.tier),
                        ),
                      ),
                    ),
                ],
              ),
            CupertinoListSection.insetGrouped(
              header: const Text('YOU'),
              children: [
                if (r.clientLocation != null)
                  row('Location', r.clientLocation!),
                if (r.isp != null)
                  row(
                    'ISP',
                    r.clientAsn != null ? '${r.isp!} (AS${r.clientAsn})' : r.isp!,
                  ),
                if (r.clientIp != null) row('IP address', r.clientIp!),
              ],
            ),
            CupertinoListSection.insetGrouped(
              header: const Text('TEST HOST'),
              children: [
                row('Provider', r.provider.label),
                if (r.serverLocation != null)
                  row('Host location', r.serverLocation!),
                if (r.serverHostOrg != null)
                  row('Host network', r.serverHostOrg!),
                if (r.serverName != null) row('Hostname', r.serverName!),
                if (r.serverIp != null) row('Host IP', r.serverIp!),
                if (r.distanceKm != null)
                  row('Distance', formatDistanceKm(r.distanceKm)),
                row('Date', formatDate(r.timestamp)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
