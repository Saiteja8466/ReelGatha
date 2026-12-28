import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/constants/app_constants.dart';
import 'package:reelgatha/data/models/episode_model.dart';
import 'package:reelgatha/data/models/series_model.dart';

/// Shows a Phase 1 episode preview modal for free episodes before Phase 4 video player wiring.
void showEpisodePreviewModal(
  BuildContext context, {
  required SeriesModel series,
  required EpisodeModel episode,
}) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.charcoalCard,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'FREE EPISODE • PHASE 1 PREVIEW',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: AppColors.success,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                series.title,
                style: Theme.of(sheetContext).textTheme.bodyMedium,
              ),
              const SizedBox(height: 4),
              Text(
                episode.title,
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.obsidian,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.goldBorder),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.smart_display_rounded,
                      size: 44,
                      color: AppColors.goldBright,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Vertical 9:16 Player Ready for Phase 4',
                      style: Theme.of(sheetContext).textTheme.titleMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Duration: ${episode.formattedDuration} • Asset: ${episode.videoAssetId}\n'
                      'Cloudflare Stream adaptive HLS playback and resume-watching connect in Phase 4.',
                      style: Theme.of(sheetContext).textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                episode.description,
                style: Theme.of(sheetContext).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Shows transparent Phase 5 unlock options without simulating fake payments or fake ad rewards.
void showUnlockOptionsSheet(
  BuildContext context, {
  required SeriesModel series,
  required EpisodeModel episode,
}) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.charcoalCard,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.lock_outline_rounded,
                    color: AppColors.goldBright,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Unlock ${episode.title}',
                      style: Theme.of(sheetContext).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Episodes 1–${series.freeEpisodesCount} are free. Choose how you want to unlock Episode ${episode.episodeNumber} once backend verification is connected in Phase 5:',
                style: Theme.of(sheetContext).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              _OptionCard(
                icon: Icons.ondemand_video_rounded,
                title: 'Watch Ad to Unlock (Free)',
                subtitle:
                    '1 completed rewarded ad = 1 episode permanently unlocked. Up to ${AppConstants.maxRewardedAdsPerDay}/day (resets midnight IST).',
                badge: 'PHASE 5 ADMOB',
              ),
              const SizedBox(height: 10),
              _OptionCard(
                icon: Icons.workspace_premium_rounded,
                title: 'Unlock All ${series.totalEpisodes} Episodes — ₹${series.seriesPriceInr}',
                subtitle:
                    'One-time purchase for this series. Permanent access; never enrolls into a subscription.',
                badge: 'PLAY BILLING',
              ),
              const SizedBox(height: 10),
              _OptionCard(
                icon: Icons.diamond_outlined,
                title:
                    'Premium Membership — ₹${AppConstants.monthlyMembershipPriceInr}/month',
                subtitle:
                    'Optional monthly plan with ad-free viewing & exclusive series. Cancel anytime.',
                badge: 'OPTIONAL',
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.obsidian,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: Text(
                  'Notice: Payments and rewarded ads are intentionally disabled during Phase 1 Foundation so no unverified transactions occur.',
                  style: Theme.of(sheetContext).textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _OptionCard extends StatelessWidget {
  const _OptionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.badge,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String badge;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.charcoalElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.goldBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.goldBright, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      badge,
                      style: const TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.goldBright,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
