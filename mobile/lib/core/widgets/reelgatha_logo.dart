import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';

/// Original ReelGatha cinema-reel emblem and gold monogram mark.
class ReelGathaLogoMark extends StatelessWidget {
  const ReelGathaLogoMark({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _ReelGathaMarkPainter()),
    );
  }
}

class _ReelGathaMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2;

    // Outer obsidian disc with subtle gold gradient rim
    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [AppColors.charcoalElevated, AppColors.obsidian],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, bgPaint);

    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.shortestSide * 0.06
      ..shader = const SweepGradient(
        colors: [
          AppColors.goldBright,
          AppColors.goldMuted,
          AppColors.goldBright,
          AppColors.gold,
          AppColors.goldBright,
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius * 0.9, rimPaint);

    // Inner film sprocket dots around the perimeter (6 dots)
    final dotPaint = Paint()..color = AppColors.gold.withValues(alpha: 0.72);
    final dotOrbit = radius * 0.66;
    final dotRadius = radius * 0.07;
    for (int i = 0; i < 6; i++) {
      final angle = (i * math.pi / 3) - math.pi / 6;
      final offset = Offset(
        center.dx + dotOrbit * math.cos(angle),
        center.dy + dotOrbit * math.sin(angle),
      );
      canvas.drawCircle(offset, dotRadius, dotPaint);
    }

    // Center golden play-story triangle
    final triRadius = radius * 0.34;
    final playPath = Path()
      ..moveTo(center.dx - triRadius * 0.45, center.dy - triRadius * 0.75)
      ..lineTo(center.dx + triRadius * 0.85, center.dy)
      ..lineTo(center.dx - triRadius * 0.45, center.dy + triRadius * 0.75)
      ..close();

    final playPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [AppColors.goldBright, AppColors.gold],
      ).createShader(Rect.fromCircle(center: center, radius: triRadius));
    canvas.drawPath(playPath, playPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Brand wordmark pairing the ReelGatha emblem with stylized typography.
class ReelGathaWordmark extends StatelessWidget {
  const ReelGathaWordmark({
    super.key,
    this.markSize = 34,
    this.showTagline = false,
  });

  final double markSize;
  final bool showTagline;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ReelGathaLogoMark(size: markSize),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              RichText(
                text: const TextSpan(
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                  ),
                  children: [
                    TextSpan(
                      text: 'Reel',
                      style: TextStyle(color: AppColors.textPrimary),
                    ),
                    TextSpan(
                      text: 'Gatha',
                      style: TextStyle(color: AppColors.goldBright),
                    ),
                  ],
                ),
              ),
              if (showTagline)
                const Text(
                  'Every Reel Has a Story.',
                  style: TextStyle(
                    fontSize: 10,
                    letterSpacing: 0.8,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
