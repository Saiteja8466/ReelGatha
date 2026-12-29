import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';

/// Renders an original cinematic poster or banner backdrop.
///
/// For sample catalog items without remote CDN URLs yet, this draws layered
/// gradients, subtle cinema geometry, and crisp title typography so posters
/// render sharply with zero network failures or copyrighted assets.
class DramaPosterArtwork extends StatelessWidget {
  const DramaPosterArtwork({
    super.key,
    required this.title,
    required this.genre,
    required this.languageCode,
    required this.primaryColor,
    required this.accentColor,
    this.motifSeed = 1,
    this.isBanner = false,
    this.episodeBadge,
    this.imageUrl,
    this.showTitleOverlay = true,
    this.showTopBadges = true,
    this.borderRadius,
  });

  final String title;
  final String genre;
  final String languageCode;
  final Color primaryColor;
  final Color accentColor;
  final int motifSeed;
  final bool isBanner;
  final String? episodeBadge;
  final String? imageUrl;
  final bool showTitleOverlay;
  final bool showTopBadges;
  final double? borderRadius;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final showBadges = showTopBadges && constraints.maxWidth >= 110;
        final radius = borderRadius ?? (isBanner ? 20 : 14);

        return ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (imageUrl != null && imageUrl!.isNotEmpty)
                Image.network(
                  imageUrl!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => _buildProceduralBackdrop(),
                )
              else
                _buildProceduralBackdrop(),

              // Bottom readability vignette
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.45, 1.0],
                    colors: [
                      Colors.black.withValues(alpha: 0.25),
                      Colors.transparent,
                      AppColors.obsidian.withValues(alpha: 0.92),
                    ],
                  ),
                ),
              ),

              // Top badges (only rendered when card is wide enough)
              if (showBadges)
                Positioned(
                  top: 10,
                  left: 10,
                  right: 10,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: _BadgePill(
                          label: genre.toUpperCase(),
                          background: AppColors.obsidian.withValues(alpha: 0.78),
                          foreground: AppColors.goldBright,
                          borderColor: AppColors.goldBorder,
                        ),
                      ),
                      const SizedBox(width: 6),
                      _BadgePill(
                        label: languageCode.toUpperCase(),
                        background: AppColors.obsidian.withValues(alpha: 0.78),
                        foreground: AppColors.textPrimary,
                        borderColor: AppColors.borderSubtle,
                      ),
                    ],
                  ),
                ),

          // Optional bottom title & episode badge
          if (showTitleOverlay)
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (episodeBadge != null) ...[
                    Text(
                      episodeBadge!,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: AppColors.goldBright,
                      ),
                    ),
                    const SizedBox(height: 3),
                  ],
                  Text(
                    title,
                    maxLines: isBanner ? 2 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: isBanner ? 22 : 14,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                      height: 1.15,
                      shadows: const [
                        Shadow(
                          color: Colors.black,
                          blurRadius: 8,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
      },
    );
  }

  Widget _buildProceduralBackdrop() {
    return CustomPaint(
      painter: _CinematicBackdropPainter(
        primaryColor: primaryColor,
        accentColor: accentColor,
        seed: motifSeed,
      ),
    );
  }
}

class _BadgePill extends StatelessWidget {
  const _BadgePill({
    required this.label,
    required this.background,
    required this.foreground,
    required this.borderColor,
  });

  final String label;
  final Color background;
  final Color foreground;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: borderColor, width: 0.9),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.7,
          color: foreground,
        ),
      ),
    );
  }
}

class _CinematicBackdropPainter extends CustomPainter {
  const _CinematicBackdropPainter({
    required this.primaryColor,
    required this.accentColor,
    required this.seed,
  });

  final Color primaryColor;
  final Color accentColor;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // Deep luxury theater gradient base
    final bgPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.lerp(primaryColor, AppColors.obsidian, 0.25) ?? primaryColor,
          AppColors.obsidian,
          Color.lerp(AppColors.goldSurface, primaryColor, 0.45) ?? AppColors.obsidian,
        ],
      ).createShader(rect);
    canvas.drawRect(rect, bgPaint);

    // Primary filmic rim light + secondary warm champagne flare
    final spotCenter = Offset(
      size.width * (0.24 + (seed % 5) * 0.12),
      size.height * (0.22 + (seed % 3) * 0.1),
    );
    final spotlightPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          accentColor.withValues(alpha: 0.56),
          accentColor.withValues(alpha: 0.14),
          Colors.transparent,
        ],
      ).createShader(
        Rect.fromCircle(center: spotCenter, radius: size.longestSide * 0.62),
      );
    canvas.drawRect(rect, spotlightPaint);

    final warmHalo = Paint()
      ..shader = RadialGradient(
        colors: [
          AppColors.champagne.withValues(alpha: 0.22),
          Colors.transparent,
        ],
      ).createShader(
        Rect.fromCircle(
          center: Offset(size.width * 0.82, size.height * 0.72),
          radius: size.longestSide * 0.48,
        ),
      );
    canvas.drawRect(rect, warmHalo);

    // Crisp minimalist cinema lens rings
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = AppColors.champagne.withValues(alpha: 0.2);

    for (int i = 1; i <= 3; i++) {
      canvas.drawCircle(
        Offset(size.width * 0.84, size.height * 0.24),
        size.shortestSide * (0.2 * i + (seed % 2) * 0.06),
        arcPaint,
      );
    }

    // Soft cinema anamorphic diagonal beam
    final beamPaint = Paint()
      ..color = AppColors.champagne.withValues(alpha: 0.06);
    final angleOffset = (seed % 4) * 16.0;
    final beamPath = Path()
      ..moveTo(size.width * 0.12 + angleOffset, 0)
      ..lineTo(size.width * 0.48 + angleOffset, 0)
      ..lineTo(size.width * 0.96, size.height)
      ..lineTo(size.width * 0.44, size.height)
      ..close();
    canvas.drawPath(beamPath, beamPaint);

    // Subtle letterbox champagne framing line
    final horizonY = size.height * (0.58 + math.sin(seed.toDouble()) * 0.05);
    canvas.drawLine(
      Offset(0, horizonY),
      Offset(size.width, horizonY),
      Paint()
        ..strokeWidth = 0.75
        ..color = AppColors.champagne.withValues(alpha: 0.24),
    );
  }

  @override
  bool shouldRepaint(covariant _CinematicBackdropPainter oldDelegate) {
    return oldDelegate.primaryColor != primaryColor ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.seed != seed;
  }
}
