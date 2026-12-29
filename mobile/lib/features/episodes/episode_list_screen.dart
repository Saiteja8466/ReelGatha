import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/constants/app_constants.dart';
import 'package:reelgatha/core/widgets/cinematic_empty_state.dart';
import 'package:reelgatha/core/widgets/cinematic_error_state.dart';
import 'package:reelgatha/core/widgets/cinematic_loader.dart';
import 'package:reelgatha/data/models/episode_model.dart';
import 'package:reelgatha/data/models/series_model.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';
import 'package:reelgatha/domain/monetization/entitlement_evaluator.dart';
import 'package:reelgatha/features/episodes/widgets/episode_tile.dart';
import 'package:reelgatha/features/episodes/widgets/unlock_options_sheet.dart';
import 'package:reelgatha/features/player/video_player_screen.dart';

/// Paginated episode list screen loading episodes in lazy batches (15 per page).
class EpisodeListScreen extends StatefulWidget {
  const EpisodeListScreen({
    super.key,
    required this.series,
    required this.appState,
    this.highlightEpisodeNumber,
  });

  final SeriesModel series;
  final ReelGathaAppState appState;
  final int? highlightEpisodeNumber;

  @override
  State<EpisodeListScreen> createState() => _EpisodeListScreenState();
}

class _EpisodeListScreenState extends State<EpisodeListScreen> {
  final ScrollController _scrollController = ScrollController();
  final List<EpisodeModel> _episodes = <EpisodeModel>[];

  int _currentPage = 0;
  int _totalItems = 0;
  bool _hasMore = true;
  bool _isInitialLoading = true;
  bool _isLoadingMore = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _loadNextPage(isInitial: true);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
            _scrollController.position.maxScrollExtent - 220 &&
        !_isLoadingMore &&
        !_isInitialLoading &&
        _hasMore) {
      _loadNextPage();
    }
  }

  Future<void> _loadNextPage({bool isInitial = false}) async {
    if (_isLoadingMore && !isInitial) return;

    setState(() {
      if (isInitial) {
        _isInitialLoading = true;
        _errorMessage = null;
      } else {
        _isLoadingMore = true;
      }
    });

    try {
      final nextPage = _currentPage + 1;
      final result = await widget.appState.repository.fetchEpisodesPage(
        seriesId: widget.series.id,
        page: nextPage,
        pageSize: AppConstants.episodePageSize,
      );

      if (!mounted) return;
      setState(() {
        _episodes.addAll(result.items);
        _currentPage = result.page;
        _totalItems = result.totalItems;
        _hasMore = result.hasMore;
        _isInitialLoading = false;
        _isLoadingMore = false;
      });

      final targetEp = widget.highlightEpisodeNumber;
      if (isInitial &&
          targetEp != null &&
          targetEp > _episodes.length &&
          _hasMore) {
        await _loadNextPage();
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Could not load episodes: $error';
        _isInitialLoading = false;
        _isLoadingMore = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, _) {
        final seriesTitle = widget.series.localizedTitle(
          widget.appState.languageCode,
        );

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  seriesTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  'Episodes • Ep 1–${widget.series.freeEpisodesCount} Free',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          body: _buildBody(),
        );
      },
    );
  }

  Widget _buildBody() {
    if (_isInitialLoading) {
      return const CinematicLoader(label: 'Loading episodes...');
    }

    if (_errorMessage != null && _episodes.isEmpty) {
      return CinematicErrorState(
        title: 'Unable to Load Episodes',
        message: _errorMessage!,
        onRetry: () => _loadNextPage(isInitial: true),
      );
    }

    if (_episodes.isEmpty) {
      return const CinematicEmptyState(
        icon: Icons.movie_creation_outlined,
        title: 'No Episodes Published Yet',
        message:
            'Episodes for this drama series are being prepared. Check back soon!',
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.charcoalCard,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Loaded ${_episodes.length} of $_totalItems episodes',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Text(
                  'Page $_currentPage • Lazy Loaded',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.goldBright,
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            controller: _scrollController,
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 28),
            itemCount: _episodes.length + 1,
            itemBuilder: (context, index) {
              if (index == _episodes.length) {
                if (_isLoadingMore) {
                  return const CinematicLoader(label: 'Loading next batch...');
                }
                if (_hasMore) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: OutlinedButton.icon(
                      onPressed: _loadNextPage,
                      icon: const Icon(Icons.expand_more_rounded),
                      label: Text(
                        'Load More Episodes (${_totalItems - _episodes.length} remaining)',
                      ),
                    ),
                  );
                }
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'All $_totalItems episodes loaded.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                );
              }

              final episode = _episodes[index];
              final status = widget.appState.evaluateEpisodeEntitlement(
                widget.series,
                episode,
              );
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: EpisodeTile(
                  series: widget.series,
                  episode: episode,
                  entitlementStatus: status,
                  isHighlighted:
                      widget.highlightEpisodeNumber == episode.episodeNumber,
                  onTap: () {
                    final latestStatus =
                        widget.appState.evaluateEpisodeEntitlement(
                          widget.series,
                          episode,
                        );
                    if (EntitlementEvaluator.isUnlocked(latestStatus)) {
                      final progress = widget.appState.latestProgressForSeries(
                        widget.series.id,
                      );
                      final resumePos =
                          progress?.episodeNumber == episode.episodeNumber
                          ? progress!.progressSeconds
                          : 0;
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => VideoPlayerScreen(
                            series: widget.series,
                            initialEpisode: episode,
                            appState: widget.appState,
                            initialPositionSeconds: resumePos,
                          ),
                        ),
                      );
                    } else {
                      showUnlockOptionsSheet(
                        context,
                        series: widget.series,
                        episode: episode,
                        appState: widget.appState,
                      );
                    }
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
