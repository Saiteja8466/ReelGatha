import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/widgets/drama_poster_art.dart';
import 'package:reelgatha/data/models/series_model.dart';
import 'package:reelgatha/data/models/watch_progress_model.dart';

/// Horizontal rail displaying in-progress episodes with resume bars.
class ContinueWatchingRail extends StatelessWidget {
  const ContinueWatchingRail({
    super.key,
    required this.items,
    required this.seriesLookup,
    required this.languageCode,
    required this.onItemTap,
  });

  final List<WatchProgressModel> items;
  final SeriesModel? Function(String seriesId) seriesLookup;
  final String languageCode;
  final void Function(SeriesModel series, WatchProgressModel progress)
      onItemTap;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 162,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final progress = items[index];
          final series = seriesLookup(progress.seriesId);
          if (series == null) return const SizedBox.shrink();

          return GestureDetector(
            onTap: () => onItemTap(series, progress),
            child: Container(
              width: 230,
              decoration: BoxDecoration(
                color: AppColors.charcoalCard,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 92,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        DramaPosterArtwork(
                          title: series.localizedTitle(languageCode),
                          genre: series.genreName,
                          languageCode: series.languageCode,
                          primaryColor: series.primaryColor,
                          accentColor: series.accentColor,
                          motifSeed: series.motifSeed,
                          imageUrl: series.posterUrl,
                          showTitleOverlay: false,
                        ),
                        Center(
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: AppColors.obsidian.withValues(alpha: 0.78),
                              shape: BoxShape.circle,
                              border: Border.all(color: AppColors.goldBright),
                            ),
                            child: const Icon(
                              Icons.play_arrow_rounded,
                              color: AppColors.goldBright,
                              size: 22,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'EPISODE ${progress.episodeNumber}',
                                style: Theme.of(context).textTheme.labelMedium,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                series.localizedTitle(languageCode),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: LinearProgressIndicator(
                                  value: progress.fraction,
                                  minHeight: 5,
                                  backgroundColor: AppColors.charcoalElevated,
                                  color: AppColors.goldBright,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.play_circle_filled_rounded,
                                    size: 14,
                                    color: AppColors.goldBright,
                                  ),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(
                                      'Resume watching',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: AppColors.textSecondary,
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${(progress.fraction * 100).round()}%',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.goldBright,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
