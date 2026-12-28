import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/widgets/drama_poster_art.dart';
import 'package:reelgatha/data/models/series_model.dart';

/// Swipeable hero banner carousel showcasing featured Indian short dramas.
class FeaturedBannerCarousel extends StatefulWidget {
  const FeaturedBannerCarousel({
    super.key,
    required this.featuredSeries,
    required this.languageCode,
    required this.onWatchTap,
    required this.onDetailsTap,
  });

  final List<SeriesModel> featuredSeries;
  final String languageCode;
  final ValueChanged<SeriesModel> onWatchTap;
  final ValueChanged<SeriesModel> onDetailsTap;

  @override
  State<FeaturedBannerCarousel> createState() => _FeaturedBannerCarouselState();
}

class _FeaturedBannerCarouselState extends State<FeaturedBannerCarousel> {
  PageController? _pageController;
  double? _lastFraction;
  int _activeIndex = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final width = MediaQuery.sizeOf(context).width;
    final targetFraction = width >= 900 ? 0.56 : (width >= 600 ? 0.72 : 0.92);
    if (_pageController == null || _lastFraction != targetFraction) {
      _pageController?.dispose();
      _pageController = PageController(
        viewportFraction: targetFraction,
        initialPage: _activeIndex,
      );
      _lastFraction = targetFraction;
    }
  }

  @override
  void dispose() {
    _pageController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.featuredSeries.isEmpty) {
      return const SizedBox.shrink();
    }

    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 600;

    return Column(
      children: [
        SizedBox(
          height: 294,
          child: Padding(
            padding: EdgeInsets.only(left: isWide ? 10 : 0),
            child: PageView.builder(
              controller: _pageController,
              padEnds: !isWide,
              itemCount: widget.featuredSeries.length,
              onPageChanged: (index) => setState(() => _activeIndex = index),
              itemBuilder: (context, index) {
              final series = widget.featuredSeries[index];
              final title = series.localizedTitle(widget.languageCode);

              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: GestureDetector(
                  onTap: () => widget.onDetailsTap(series),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.goldBorder, width: 1),
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        DramaPosterArtwork(
                          title: title,
                          genre: series.genreName,
                          languageCode: series.languageCode,
                          primaryColor: series.primaryColor,
                          accentColor: series.accentColor,
                          motifSeed: series.motifSeed,
                          imageUrl: series.bannerUrl,
                          isBanner: true,
                          showTitleOverlay: false,
                        ),
                        Positioned(
                          left: 16,
                          right: 16,
                          bottom: 16,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.goldBright,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      'FEATURED • ${series.totalEpisodes} EPS',
                                      style: const TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.obsidian,
                                        letterSpacing: 0.6,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    'Ep 1–${series.freeEpisodesCount} Free',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.goldBright,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.headlineSmall,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                series.description,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 10,
                                runSpacing: 8,
                                children: [
                                  ElevatedButton.icon(
                                    onPressed: () => widget.onWatchTap(series),
                                    icon: const Icon(
                                      Icons.play_arrow_rounded,
                                      size: 20,
                                    ),
                                    label: const Text('Watch Free Ep 1'),
                                    style: ElevatedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 10,
                                      ),
                                    ),
                                  ),
                                  OutlinedButton(
                                    onPressed: () => widget.onDetailsTap(series),
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 10,
                                      ),
                                    ),
                                    child: const Text('Details'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List<Widget>.generate(widget.featuredSeries.length, (i) {
            final isActive = i == _activeIndex;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: isActive ? 20 : 6,
              height: 6,
              decoration: BoxDecoration(
                color: isActive ? AppColors.goldBright : AppColors.borderSubtle,
                borderRadius: BorderRadius.circular(999),
              ),
            );
          }),
        ),
      ],
    );
  }
}
