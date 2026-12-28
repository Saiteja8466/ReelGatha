import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/constants/app_strings.dart';

/// Clearly marked sample sponsored card placeholder (non-monetized in Phase 1).
class SponsoredPlacementCard extends StatelessWidget {
  const SponsoredPlacementCard({
    super.key,
    required this.strings,
    required this.onLearnMore,
  });

  final AppStrings strings;
  final VoidCallback onLearnMore;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.goldSurface, AppColors.charcoalCard],
          ),
          border: Border.all(color: AppColors.goldBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.goldBright.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.goldBorder),
              ),
              child: const Icon(
                Icons.workspace_premium_rounded,
                color: AppColors.goldBright,
                size: 26,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.sponsoredLabel,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: AppColors.goldBright,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'ReelGatha Originals • Unlock Full Series at ₹2',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Introductory one-time series unlock or optional ₹699/mo ad-free membership (Phase 5).',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: onLearnMore,
              child: const Text(
                'Preview',
                style: TextStyle(
                  color: AppColors.goldBright,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
