import 'package:cupertino_ui/cupertino_ui.dart';

import '../state/stores.dart';

/// Shared colours & formatting so every screen feels consistent.
class FlickrColors {
  static const download = CupertinoColors.systemBlue;
  static const upload = CupertinoColors.systemPurple;
  static const ping = CupertinoColors.systemOrange;

  static Color resolve(BuildContext context, Color c) =>
      CupertinoDynamicColor.resolve(c, context);

  static Color background(BuildContext c) =>
      resolve(c, CupertinoColors.systemGroupedBackground);
  static Color card(BuildContext c) =>
      resolve(c, CupertinoColors.secondarySystemGroupedBackground);
  static Color label(BuildContext c) => resolve(c, CupertinoColors.label);
  static Color secondary(BuildContext c) =>
      resolve(c, CupertinoColors.secondaryLabel);
  static Color tertiary(BuildContext c) =>
      resolve(c, CupertinoColors.tertiaryLabel);
  static Color fill(BuildContext c) =>
      resolve(c, CupertinoColors.tertiarySystemFill);
}

String formatSpeed(double? mbps, SpeedUnit unit) {
  if (mbps == null) return '—';
  final v = unit.convert(mbps);
  if (v < 10) return v.toStringAsFixed(2);
  if (v < 100) return v.toStringAsFixed(1);
  return v.toStringAsFixed(0);
}

String formatMs(double? ms) {
  if (ms == null) return '—';
  return ms < 10 ? ms.toStringAsFixed(1) : ms.toStringAsFixed(0);
}

String formatPercent(double? p) {
  if (p == null) return '—';
  return p < 1 ? p.toStringAsFixed(2) : p.toStringAsFixed(1);
}

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String formatDate(DateTime d) {
  final local = d.toLocal();
  final h = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final m = local.minute.toString().padLeft(2, '0');
  final ampm = local.hour < 12 ? 'AM' : 'PM';
  return '${_months[local.month - 1]} ${local.day}, ${local.year} · $h:$m $ampm';
}

String formatRelative(DateTime d) {
  final now = DateTime.now();
  final local = d.toLocal();
  final h = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final time =
      '$h:${local.minute.toString().padLeft(2, '0')} '
      '${local.hour < 12 ? 'AM' : 'PM'}';
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(local.year, local.month, local.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'Today, $time';
  if (diff == 1) return 'Yesterday, $time';
  return '${_months[local.month - 1]} ${local.day}, $time';
}
