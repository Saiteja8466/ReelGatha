import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/widgets/drama_poster_art.dart';
import 'package:reelgatha/data/models/series_model.dart';

/// Horizontal 2:3 cinematic poster rail for Popular, Trending, Recently Added, and Recommended sections.
class SeriesPosterRail extends StatelessWidget {
  const SeriesPosterRail({
    super.key,
    required this.seriesList,
    required this.languageCode,
    required this.onSeriesTap,
    this.showRankBadges = false,
  });

  final List<SeriesModel> seriesList;
  final String languageCode;
  final ValueChanged<SeriesModel> onSeriesTap;
  final bool showRankBadges;

  @override
  Widget build(BuildContext context) {
    if (seriesList.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 236,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: seriesList.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final series = seriesList[index];
          final title = series.localizedTitle(languageCode);

          return GestureDetector(
            onTap: () => onSeriesTap(series),
            child: SizedBox(
              width: 138,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Stack(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.borderSubtle),
                          ),
                          child: DramaPosterArtwork(
                            title: title,
                            genre: series.genreName,
                            languageCode: series.languageCode,
                            primaryColor: series.primaryColor,
                            accentColor: series.accentColor,
                            motifSeed: series.motifSeed,
                            imageUrl: series.posterUrl,
                            episodeBadge: '${series.totalEpisodes} EPS',
                          ),
                        ),
                        if (showRankBadges)
                          Positioned(
                            bottom: 8,
                            right: 8,
                            child: Container(
                              width: 28,
                              height: 28,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: AppColors.goldBright,
                                borderRadius: BorderRadius.circular(8),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Colors.black54,
                                    blurRadius: 6,
                                  ),
                                ],
                              ),
                              child: Text(
                                '#${index + 1}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.obsidian,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(
                        Icons.star_rounded,
                        size: 14,
                        color: AppColors.goldBright,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        series.rating.toStringAsFixed(1),
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${series.viewsLabel} views',
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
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
