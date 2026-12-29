import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/widgets/drama_poster_art.dart';
import 'package:reelgatha/data/models/episode_model.dart';
import 'package:reelgatha/data/models/series_model.dart';
import 'package:reelgatha/domain/monetization/entitlement_evaluator.dart';

/// Displays an individual vertical episode row with thumbnail, duration, and access badge.
class EpisodeTile extends StatelessWidget {
  const EpisodeTile({
    super.key,
    required this.series,
    required this.episode,
    required this.onTap,
    this.isHighlighted = false,
    this.entitlementStatus,
  });

  final SeriesModel series;
  final EpisodeModel episode;
  final VoidCallback onTap;
  final bool isHighlighted;
  final EpisodeEntitlementStatus? entitlementStatus;

  @override
  Widget build(BuildContext context) {
    final effectiveStatus =
        entitlementStatus ??
        (episode.isFree
            ? EpisodeEntitlementStatus.free
            : EpisodeEntitlementStatus.locked);
    final isUnlocked = EntitlementEvaluator.isUnlocked(effectiveStatus);
    final isFree = effectiveStatus == EpisodeEntitlementStatus.free;

    final String badgeLabel = switch (effectiveStatus) {
      EpisodeEntitlementStatus.free => 'FREE',
      EpisodeEntitlementStatus.unlockedByMembership => 'MEMBER',
      EpisodeEntitlementStatus.unlockedBySeriesPurchase => '24H PASS',
      EpisodeEntitlementStatus.unlockedByAd => 'UNLOCKED',
      EpisodeEntitlementStatus.locked => 'AD / ₹${series.seriesPriceInr}',
    };

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isHighlighted
              ? AppColors.goldSurface
              : AppColors.charcoalCard,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isHighlighted
                ? AppColors.goldBright
                : AppColors.borderSubtle,
          ),
        ),
        child: Row(
          children: [
            // 9:16 vertical reel mini-thumbnail
            SizedBox(
              width: 56,
              height: 80,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  DramaPosterArtwork(
                    title: 'Ep ${episode.episodeNumber}',
                    genre: '${episode.episodeNumber}',
                    languageCode: series.languageCode,
                    primaryColor: series.primaryColor,
                    accentColor: series.accentColor,
                    motifSeed: series.motifSeed + episode.episodeNumber,
                    imageUrl: episode.thumbnailUrl,
                    showTitleOverlay: false,
                  ),
                  Center(
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: AppColors.obsidian.withValues(alpha: 0.78),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isFree
                              ? AppColors.goldBright
                              : AppColors.textMuted,
                        ),
                      ),
                      child: Icon(
                        isUnlocked
                            ? Icons.play_arrow_rounded
                            : Icons.lock_rounded,
                        size: 16,
                        color: isUnlocked
                            ? AppColors.goldBright
                            : AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),

            // Episode info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: isFree
                              ? AppColors.success.withValues(alpha: 0.14)
                              : AppColors.goldSurface,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: isFree
                                ? AppColors.success.withValues(alpha: 0.5)
                                : AppColors.goldBorder,
                          ),
                        ),
                        child: Text(
                          badgeLabel,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                            color: isFree
                                ? AppColors.success
                                : AppColors.goldBright,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        episode.formattedDuration,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    episode.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    episode.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: isUnlocked
                    ? AppColors.goldSurface
                    : AppColors.charcoalElevated,
                shape: BoxShape.circle,
                border: Border.all(
                  color: isUnlocked
                      ? AppColors.goldBorder
                      : AppColors.borderSubtle,
                ),
              ),
              child: Icon(
                isUnlocked ? Icons.play_arrow_rounded : Icons.lock_outline_rounded,
                size: 16,
                color: isUnlocked ? AppColors.goldBright : AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
