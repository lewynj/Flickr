import 'package:cupertino_ui/cupertino_ui.dart';

import '../../engine/cloudflare_backend.dart';
import '../../engine/models.dart';
import '../style.dart';

/// Displays an accurate side-by-side / vertical route showing where the user
/// is connected from ("You") and where the independent test server ("Test Host")
/// is located, along with ISP, host network, IP, and straight-line distance.
class ConnectionRouteCard extends StatelessWidget {
  const ConnectionRouteCard({
    super.key,
    required this.provider,
    this.result,
    this.clientMeta,
    this.loadingMeta = false,
  });

  final ServerProvider provider;
  final SpeedTestResult? result;
  final ConnectionMeta? clientMeta;
  final bool loadingMeta;

  @override
  Widget build(BuildContext context) {
    final r = result;
    final meta = clientMeta;

    final userLocation = r?.clientLocation ?? meta?.clientLocation;
    final isp = r?.isp ?? meta?.isp;
    final asn = r?.clientAsn ?? meta?.asn;
    final clientIp = r?.clientIp ?? meta?.clientIp;

    final activeProvider = r?.provider ?? provider;
    final hostLocation = r?.serverLocation;
    final hostOrg = r?.serverHostOrg;
    final hostName = r?.serverName;
    final hostIp = r?.serverIp;
    final distText = formatDistanceKm(r?.distanceKm);

    final ispLine = [
      isp,
      if (asn != null) 'AS$asn',
    ].whereType<String>().where((s) => s.isNotEmpty).join(' · ');

    final hostDetail = [
      hostOrg,
      if (hostName != null && hostName != hostOrg) hostName,
    ].whereType<String>().where((s) => s.isNotEmpty).join(' · ');

    final blue = FlickrColors.resolve(context, FlickrColors.download);
    final purple = FlickrColors.resolve(context, FlickrColors.upload);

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
                'CONNECTION ROUTE',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.6,
                  color: FlickrColors.secondary(context),
                ),
              ),
              const Spacer(),
              if (distText.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: FlickrColors.fill(context),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    distText,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: FlickrColors.secondary(context),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          _EndpointRow(
            icon: CupertinoIcons.location_solid,
            tint: blue,
            tag: 'YOU',
            primary:
                userLocation ??
                (loadingMeta ? 'Detecting your location…' : 'Location pending'),
            secondary: ispLine.isNotEmpty ? ispLine : null,
            tertiary: clientIp,
            showConnector: true,
          ),
          _EndpointRow(
            icon: CupertinoIcons.antenna_radiowaves_left_right,
            tint: purple,
            tag: 'TEST HOST · ${activeProvider.label.toUpperCase()}',
            primary:
                hostLocation ??
                (r != null
                    ? 'Locating ${activeProvider.label} host…'
                    : 'Selected when test starts'),
            secondary: hostDetail.isNotEmpty ? hostDetail : null,
            tertiary: hostIp,
            showConnector: false,
            dimmed: hostLocation == null && r == null,
          ),
        ],
      ),
    );
  }
}

class _EndpointRow extends StatelessWidget {
  const _EndpointRow({
    required this.icon,
    required this.tint,
    required this.tag,
    required this.primary,
    this.secondary,
    this.tertiary,
    required this.showConnector,
    this.dimmed = false,
  });

  final IconData icon;
  final Color tint;
  final String tag;
  final String primary;
  final String? secondary;
  final String? tertiary;
  final bool showConnector;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 30,
            child: Column(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: tint.withValues(alpha: dimmed ? 0.08 : 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    size: 14,
                    color: dimmed ? FlickrColors.tertiary(context) : tint,
                  ),
                ),
                if (showConnector)
                  Expanded(
                    child: Container(
                      width: 1.5,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: FlickrColors.fill(context),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: showConnector ? 14 : 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tag,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                      color: FlickrColors.tertiary(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    primary,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: dimmed
                          ? FlickrColors.secondary(context)
                          : FlickrColors.label(context),
                    ),
                  ),
                  if (secondary != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      secondary!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: FlickrColors.secondary(context),
                      ),
                    ),
                  ],
                  if (tertiary != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      tertiary!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: FlickrColors.tertiary(context),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
