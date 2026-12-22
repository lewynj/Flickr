import 'package:cupertino_ui/cupertino_ui.dart';

import '../../engine/models.dart';
import '../style.dart';

/// Shows real-world experience ratings (Gaming, Streaming, Video Calls,
/// Web & Social, Live & Uploads) derived from the completed speed test.
class ActivityRatingsCard extends StatelessWidget {
  const ActivityRatingsCard({super.key, required this.result});

  final SpeedTestResult? result;

  @override
  Widget build(BuildContext context) {
    final ratings = result?.activityRatings ?? const <ActivityRating>[];
    final hasRatings = ratings.isNotEmpty;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: FlickrColors.card(context),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'EXPERIENCE RATINGS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.6,
                  color: FlickrColors.secondary(context),
                ),
              ),
              const Spacer(),
              if (!hasRatings)
                Text(
                  'Run test to rate',
                  style: TextStyle(
                    fontSize: 11,
                    color: FlickrColors.tertiary(context),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (hasRatings)
            for (var i = 0; i < ratings.length; i++) ...[
              _RatedRow(rating: ratings[i]),
              if (i < ratings.length - 1) _Divider(),
            ]
          else
            for (var i = 0; i < ActivityKind.values.length; i++) ...[
              _PlaceholderRow(kind: ActivityKind.values[i]),
              if (i < ActivityKind.values.length - 1) _Divider(),
            ],
        ],
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Container(height: 0.5, color: FlickrColors.fill(context)),
    );
  }
}

class _RatedRow extends StatelessWidget {
  const _RatedRow({required this.rating});

  final ActivityRating rating;

  @override
  Widget build(BuildContext context) {
    final color = FlickrColors.tierColor(context, rating.tier);
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(activityIcon(rating.kind), size: 17, color: color),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                rating.title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: FlickrColors.label(context),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                rating.detail,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: FlickrColors.secondary(context),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                rating.tier.label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ),
            const SizedBox(height: 5),
            _TierBars(level: rating.tier.level, color: color),
          ],
        ),
      ],
    );
  }
}

class _PlaceholderRow extends StatelessWidget {
  const _PlaceholderRow({required this.kind});

  final ActivityKind kind;

  @override
  Widget build(BuildContext context) {
    final muted = FlickrColors.tertiary(context);
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: FlickrColors.fill(context),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(activityIcon(kind), size: 17, color: muted),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            kind.title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: FlickrColors.secondary(context),
            ),
          ),
        ),
        _TierBars(level: 0, color: muted),
      ],
    );
  }
}

class _TierBars extends StatelessWidget {
  const _TierBars({required this.level, required this.color});

  final int level;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final inactive = FlickrColors.fill(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 4; i++) ...[
          Container(
            width: 10,
            height: 4,
            decoration: BoxDecoration(
              color: i <= level ? color : inactive,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          if (i < 4) const SizedBox(width: 3),
        ],
      ],
    );
  }
}
