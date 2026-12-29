import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/widgets/drama_poster_art.dart';
import 'package:reelgatha/core/widgets/guest_auth_prompt.dart';
import 'package:reelgatha/data/models/episode_model.dart';
import 'package:reelgatha/data/models/series_model.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';
import 'package:reelgatha/domain/monetization/entitlement_evaluator.dart';
import 'package:reelgatha/features/episodes/episode_list_screen.dart';
import 'package:reelgatha/features/episodes/widgets/unlock_options_sheet.dart';
import 'package:reelgatha/features/player/video_player_screen.dart';
import 'package:reelgatha/features/series/series_details_screen.dart';

/// Swipeable Instagram-Reels-style vertical short-drama feed with creator follow,
/// like, bookmark, share, and full-player launch.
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
    final status = widget.appState.evaluateEpisodeEntitlement(series, ep1);
    if (!EntitlementEvaluator.isUnlocked(status)) {
      showUnlockOptionsSheet(
        context,
        series: series,
        episode: ep1,
        appState: widget.appState,
      );
      return;
    }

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

  void _showShareSheet(BuildContext context, SeriesModel series) {
    final title = series.localizedTitle(widget.appState.languageCode);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.charcoalCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Share "$title"',
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                'Deep link ready for Phase 3 sharing:\nhttps://reelgatha.in/series/${series.id}',
                style: Theme.of(sheetContext).textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Share preview ready for $title')),
                    );
                  },
                  icon: const Icon(Icons.share_rounded),
                  label: const Text('Copy Drama Link'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatCount(int count) {
    if (count >= 1000) {
      return '${(count / 1000).toStringAsFixed(1)}K';
    }
    return '$count';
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
              final isLiked = widget.appState.isSeriesLiked(series.id);
              final isFollowing = widget.appState.isFollowingCreator(
                series.creatorId,
              );
              final likes = widget.appState.displayLikesCount(series);

              return Stack(
                fit: StackFit.expand,
                children: [
                  Center(
                    child: AspectRatio(
                      aspectRatio: 9 / 16,
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: AppColors.goldBorder.withValues(alpha: 0.45),
                            width: 0.8,
                          ),
                        ),
                        child: DramaPosterArtwork(
                          title: title,
                          genre: series.genreName,
                          languageCode: series.languageCode,
                          primaryColor: series.primaryColor,
                          accentColor: series.accentColor,
                          motifSeed: series.motifSeed,
                          imageUrl: series.posterUrl,
                          isBanner: true,
                          showTitleOverlay: false,
                        ),
                      ),
                    ),
                  ),

                  // Top & Bottom theatrical contrast gradients
                  IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0.0, 0.22, 0.58, 1.0],
                          colors: [
                            AppColors.obsidian.withValues(alpha: 0.72),
                            Colors.transparent,
                            Colors.transparent,
                            AppColors.obsidian.withValues(alpha: 0.94),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Top header
                  Positioned(
                    top: MediaQuery.paddingOf(context).top + 10,
                    left: 16,
                    right: 16,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.obsidian.withValues(alpha: 0.78),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: AppColors.goldBorder),
                            ),
                            child: Text(
                              widget.isActiveTab
                                  ? 'REELS FEED • SWIPE UP'
                                  : 'REELS FEED',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                                color: AppColors.goldBright,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            '${_activeIndex + 1} / ${seriesList.length} • ${series.viewsLabel}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.end,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.white70,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Right vertical engagement stack (48x48+ touch targets)
                  Positioned(
                    right: 12,
                    bottom: 28,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _FeedActionIcon(
                          icon: isLiked
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          label: _formatCount(likes),
                          highlight: isLiked,
                          activeColor: AppColors.crimson,
                          onTap: () =>
                              widget.appState.toggleLikeSeries(series.id),
                        ),
                        const SizedBox(height: 12),
                        _FeedActionIcon(
                          icon: inWatchlist
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_border_rounded,
                          label: inWatchlist ? 'Saved' : 'Save',
                          highlight: inWatchlist,
                          onTap: () async {
                            if (widget.appState.isGuest) {
                              final signedIn = await showGuestAuthPrompt(
                                context,
                                appState: widget.appState,
                                feature: GuestRestrictedFeature.watchlist,
                              );
                              if (!signedIn || !context.mounted) return;
                            }
                            widget.appState.toggleWatchlist(series.id);
                          },
                        ),
                        const SizedBox(height: 12),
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
                        const SizedBox(height: 12),
                        _FeedActionIcon(
                          icon: Icons.share_outlined,
                          label: 'Share',
                          onTap: () => _showShareSheet(context, series),
                        ),
                      ],
                    ),
                  ),

                  // Bottom creator + drama overlay
                  Positioned(
                    left: 16,
                    right: 84,
                    bottom: 22,
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            AppColors.obsidian.withValues(alpha: 0.45),
                            AppColors.obsidian.withValues(alpha: 0.86),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.1),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  color: AppColors.goldSurface,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppColors.goldBright
                                        .withValues(alpha: 0.65),
                                  ),
                                ),
                                child: const Icon(
                                  Icons.movie_creation_outlined,
                                  size: 12,
                                  color: AppColors.goldBright,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  series.creatorHandle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton(
                                onPressed: () => widget.appState
                                    .toggleFollowCreator(series.creatorId),
                                style: OutlinedButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 4,
                                  ),
                                  shape: const StadiumBorder(),
                                  side: BorderSide(
                                    color: isFollowing
                                        ? AppColors.goldBright
                                        : Colors.white38,
                                  ),
                                  backgroundColor: isFollowing
                                      ? AppColors.goldSurface
                                      : Colors.black45,
                                ),
                                child: Text(
                                  isFollowing ? 'Following' : 'Follow',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: isFollowing
                                        ? AppColors.goldBright
                                        : Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.goldBright,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'EP 1 OF ${series.totalEpisodes} • EP 1–${series.freeEpisodesCount} FREE • ${series.genreName.toUpperCase()}',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: AppColors.obsidian,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          GestureDetector(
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
                            child: Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            series.description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () => _playFirstEpisode(series),
                              style: ElevatedButton.styleFrom(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              icon: const Icon(Icons.play_arrow_rounded),
                              label: const Text(
                                'Watch Ep 1',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                      ),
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
    this.activeColor = AppColors.goldBright,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool highlight;
  final Color activeColor;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: highlight
                  ? activeColor.withValues(alpha: 0.18)
                  : AppColors.obsidian.withValues(alpha: 0.78),
              shape: BoxShape.circle,
              border: Border.all(
                color: highlight
                    ? activeColor
                    : Colors.white.withValues(alpha: 0.22),
              ),
              boxShadow: highlight
                  ? [
                      BoxShadow(
                        color: activeColor.withValues(alpha: 0.25),
                        blurRadius: 12,
                      ),
                    ]
                  : null,
            ),
            child: Icon(
              icon,
              color: highlight ? activeColor : Colors.white,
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
