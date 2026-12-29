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
      height: 242,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: seriesList.length,
        separatorBuilder: (_, _) => const SizedBox(width: 14),
        itemBuilder: (context, index) {
          final series = seriesList[index];
          final title = series.localizedTitle(languageCode);

          return GestureDetector(
            onTap: () => onSeriesTap(series),
            child: SizedBox(
              width: 142,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Stack(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: AppColors.borderSubtle,
                              width: 1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.4),
                                blurRadius: 10,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: DramaPosterArtwork(
                            title: title,
                            genre: series.genreName,
                            languageCode: series.languageCode,
                            primaryColor: series.primaryColor,
                            accentColor: series.accentColor,
                            motifSeed: series.motifSeed,
                            imageUrl: series.posterUrl,
                            borderRadius: 15,
                            episodeBadge: '${series.totalEpisodes} EPS',
                          ),
                        ),
                        if (showRankBadges)
                          Positioned(
                            top: 38,
                            left: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    AppColors.champagne,
                                    AppColors.goldBright,
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(8),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Colors.black87,
                                    blurRadius: 8,
                                  ),
                                ],
                              ),
                              child: Text(
                                '#${index + 1}',
                                style: const TextStyle(
                                  fontSize: 11.5,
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
