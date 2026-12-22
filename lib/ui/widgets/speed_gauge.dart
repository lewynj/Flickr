import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';

import '../../engine/stats.dart';
import '../../state/stores.dart';
import '../style.dart';

/// Minimal 270° speed gauge on a logarithmic scale.
class SpeedGauge extends StatelessWidget {
  const SpeedGauge({
    super.key,
    required this.mbps,
    required this.color,
    required this.unit,
    required this.caption,
    this.centerText,
    this.progress,
    this.size = 280,
  });

  final double mbps;
  final Color color;
  final SpeedUnit unit;
  final String caption;

  /// Overrides the big number (e.g. ping in ms, or a dash when idle).
  final String? centerText;

  /// Optional 0..1 phase progress drawn as a thin inner ring.
  final double? progress;
  final double size;

  @override
  Widget build(BuildContext context) {
    final resolved = FlickrColors.resolve(context, color);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: mbps),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) {
        return SizedBox.square(
          dimension: size,
          child: CustomPaint(
            painter: _GaugePainter(
              position: gaugePosition(value),
              color: resolved,
              track: FlickrColors.fill(context),
              tickColor: FlickrColors.tertiary(context),
              progress: progress,
              unit: unit,
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    centerText ?? formatSpeed(value, unit),
                    style: TextStyle(
                      fontSize: size * 0.22,
                      fontWeight: FontWeight.w200,
                      letterSpacing: -2,
                      color: FlickrColors.label(context),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    caption,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: FlickrColors.secondary(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _GaugePainter extends CustomPainter {
  _GaugePainter({
    required this.position,
    required this.color,
    required this.track,
    required this.tickColor,
    required this.unit,
    this.progress,
  });

  final double position;
  final Color color;
  final Color track;
  final Color tickColor;
  final double? progress;
  final SpeedUnit unit;

  static const _start = math.pi * 0.75; // 135°
  static const _sweep = math.pi * 1.5; // 270°
  static const _ticks = [0, 5, 10, 50, 100, 250, 500, 1000];

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final stroke = size.width * 0.045;
    final radius = size.width / 2 - stroke;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, _start, _sweep, false, trackPaint);

    if (position > 0.001) {
      final valuePaint = Paint()
        ..shader = SweepGradient(
          startAngle: 0,
          endAngle: _sweep,
          colors: [color.withValues(alpha: 0.55), color],
          transform: const GradientRotation(_start),
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(rect, _start, _sweep * position, false, valuePaint);
    }

    // Tick labels just inside the arc.
    final labelRadius = radius - stroke * 2.1;
    for (final t in _ticks) {
      final angle = _start + _sweep * gaugePosition(t.toDouble());
      final label = unit == SpeedUnit.mbps
          ? (t >= 1000 ? '1G' : '$t')
          : _mbLabel(t / 8);
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            color: tickColor,
            fontSize: size.width * 0.038,
            fontWeight: FontWeight.w500,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final offset =
          center +
          Offset(math.cos(angle), math.sin(angle)) * labelRadius -
          Offset(tp.width / 2, tp.height / 2);
      tp.paint(canvas, offset);
    }

    // Thin phase-progress ring.
    final p = progress;
    if (p != null && p > 0) {
      final inner = Rect.fromCircle(
        center: center,
        radius: radius + stroke * 0.95,
      );
      final ring = Paint()
        ..color = color.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(inner, _start, _sweep * p.clamp(0.0, 1.0), false, ring);
    }
  }

  String _mbLabel(double v) {
    if (v == 0) return '0';
    if (v < 10) return v.toStringAsFixed(v < 1 ? 1 : 0);
    return v.toStringAsFixed(0);
  }

  @override
  bool shouldRepaint(_GaugePainter old) =>
      old.position != position ||
      old.color != color ||
      old.track != track ||
      old.progress != progress ||
      old.unit != unit;
}
