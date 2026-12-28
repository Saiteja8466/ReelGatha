import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/widgets/drama_poster_art.dart';
import 'package:reelgatha/data/models/episode_model.dart';
import 'package:reelgatha/data/models/series_model.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';
import 'package:reelgatha/features/episodes/episode_list_screen.dart';
import 'package:reelgatha/features/player/video_player_screen.dart';
import 'package:reelgatha/features/series/series_details_screen.dart';

/// Swipeable Instagram-Reels-style vertical short-drama teaser feed.
class VerticalFeedScreen extends StatefulWidget {
  const VerticalFeedScreen({
    super.key,
    required this.appState,
    required this.isActiveTab,
  });

  final ReelGathaAppState appState;
  final bool isActiveTab;

  @override
  State<VerticalFeedScreen> createState() => _VerticalFeedScreenState();
}

class _VerticalFeedScreenState extends State<VerticalFeedScreen> {
  final PageController _pageController = PageController();
  int _activeIndex = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _playFirstEpisode(SeriesModel series) async {
    final page = await widget.appState.repository.fetchEpisodesPage(
      seriesId: series.id,
      page: 1,
      pageSize: 1,
    );
    if (!mounted || page.items.isEmpty) return;

    final EpisodeModel ep1 = page.items.first;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VideoPlayerScreen(
          series: series,
          initialEpisode: ep1,
          appState: widget.appState,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, _) {
        final seriesList = widget.appState.repository.getAllSeries();

        return Scaffold(
          backgroundColor: Colors.black,
          body: PageView.builder(
            controller: _pageController,
            scrollDirection: Axis.vertical,
            itemCount: seriesList.length,
            onPageChanged: (index) => setState(() => _activeIndex = index),
            itemBuilder: (context, index) {
              final series = seriesList[index];
              final title = series.localizedTitle(widget.appState.languageCode);
              final inWatchlist = widget.appState.isInWatchlist(series.id);

              return Stack(
                fit: StackFit.expand,
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: DramaPosterArtwork(
                        title: title,
                        genre: series.genreName,
                        languageCode: series.languageCode,
                        primaryColor: series.primaryColor,
                        accentColor: series.accentColor,
                        motifSeed: series.motifSeed,
                        isBanner: true,
                        showTitleOverlay: false,
                      ),
                    ),
                  ),

                  // Top feed header
                  Positioned(
                    top: MediaQuery.paddingOf(context).top + 10,
                    left: 16,
                    right: 16,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.obsidian.withValues(alpha: 0.75),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: AppColors.goldBorder),
                          ),
                          child: Text(
                            widget.isActiveTab
                                ? 'REELS FEED • SWIPE UP'
                                : 'REELS FEED',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                              color: AppColors.goldBright,
                            ),
                          ),
                        ),
                        Text(
                          '${_activeIndex + 1} / ${seriesList.length}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Right vertical action stack
                  Positioned(
                    right: 14,
                    bottom: 34,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _FeedActionIcon(
                          icon: inWatchlist
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_border_rounded,
                          label: inWatchlist ? 'Saved' : 'Save',
                          highlight: inWatchlist,
                          onTap: () =>
                              widget.appState.toggleWatchlist(series.id),
                        ),
                        const SizedBox(height: 16),
                        _FeedActionIcon(
                          icon: Icons.view_list_rounded,
                          label: '${series.totalEpisodes} Eps',
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => EpisodeListScreen(
                                  series: series,
                                  appState: widget.appState,
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 16),
                        _FeedActionIcon(
                          icon: Icons.info_outline_rounded,
                          label: 'Details',
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => SeriesDetailsScreen(
                                  series: series,
                                  appState: widget.appState,
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),

                  // Bottom overlay metadata + watch Ep 1 CTA
                  Positioned(
                    left: 16,
                    right: 84,
                    bottom: 24,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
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
                            'EP 1–${series.freeEpisodesCount} FREE • ${series.genreName.toUpperCase()}',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: AppColors.obsidian,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          series.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: () => _playFirstEpisode(series),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: const Text('Watch Episode 1 Full-Screen'),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

class _FeedActionIcon extends StatelessWidget {
  const _FeedActionIcon({
    required this.icon,
    required this.label,
    required this.onTap,
    this.highlight = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: AppColors.obsidian.withValues(alpha: 0.72),
              shape: BoxShape.circle,
              border: Border.all(
                color: highlight ? AppColors.goldBright : AppColors.borderSubtle,
              ),
            ),
            child: Icon(
              icon,
              color: highlight ? AppColors.goldBright : Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
