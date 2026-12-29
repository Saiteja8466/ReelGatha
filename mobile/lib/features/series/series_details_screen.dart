import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/constants/app_strings.dart';
import 'package:reelgatha/core/network/live_app_state.dart';
import 'package:reelgatha/core/widgets/cinema_ui.dart';
import 'package:reelgatha/core/widgets/cinematic_error_state.dart';
import 'package:reelgatha/core/widgets/cinematic_loader.dart';
import 'package:reelgatha/core/widgets/drama_poster_art.dart';
import 'package:reelgatha/core/widgets/guest_auth_prompt.dart';
import 'package:reelgatha/core/widgets/responsive_center.dart';
import 'package:reelgatha/data/models/episode_model.dart';
import 'package:reelgatha/data/models/series_model.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';
import 'package:reelgatha/domain/monetization/entitlement_evaluator.dart';
import 'package:reelgatha/features/episodes/episode_list_screen.dart';
import 'package:reelgatha/features/episodes/widgets/episode_tile.dart';
import 'package:reelgatha/features/episodes/widgets/unlock_options_sheet.dart';
import 'package:reelgatha/features/player/video_player_screen.dart';
import 'package:reelgatha/features/series/widgets/monetization_info_card.dart';

/// Displays complete details, synopsis, monetization guide, and episode preview for a drama series.
class SeriesDetailsScreen extends StatefulWidget {
  const SeriesDetailsScreen({
    super.key,
    required this.series,
    required this.appState,
  });

  final SeriesModel series;
  final ReelGathaAppState appState;

  @override
  State<SeriesDetailsScreen> createState() => _SeriesDetailsScreenState();
}

class _SeriesDetailsScreenState extends State<SeriesDetailsScreen> {
  List<EpisodeModel> _previewEpisodes = const <EpisodeModel>[];
  bool _isLoadingPreview = true;
  String? _previewError;

  @override
  void initState() {
    super.initState();
    _loadFirstPagePreview();
  }

  Future<void> _loadFirstPagePreview() async {
    setState(() {
      _isLoadingPreview = true;
      _previewError = null;
    });
    try {
      final page = await widget.appState.repository.fetchEpisodesPage(
        seriesId: widget.series.id,
        page: 1,
        pageSize: 6,
      );
      if (!mounted) return;
      setState(() {
        _previewEpisodes = page.items;
        _isLoadingPreview = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _previewError = 'Unable to load episodes preview: $err';
        _isLoadingPreview = false;
      });
    }
  }

  void _openAllEpisodes({int? highlightEpisodeNumber}) {
    Navigator.of(context).push(
      cinemaPageRoute<void>(
        EpisodeListScreen(
          series: widget.series,
          appState: widget.appState,
          highlightEpisodeNumber: highlightEpisodeNumber,
        ),
      ),
    );
  }

  void _openEpisodePlayer(EpisodeModel episode, {int initialPos = 0}) {
    final status = widget.appState.evaluateEpisodeEntitlement(
      widget.series,
      episode,
    );
    if (!EntitlementEvaluator.isUnlocked(status)) {
      showUnlockOptionsSheet(
        context,
        series: widget.series,
        episode: episode,
        appState: widget.appState,
      );
      return;
    }

    Navigator.of(context).push(
      cinemaPageRoute<void>(
        VideoPlayerScreen(
          series: widget.series,
          initialEpisode: episode,
          appState: widget.appState,
          initialPositionSeconds: initialPos,
        ),
      ),
    );
  }

  Future<void> _handleWatchOrResume() async {
    final progress = widget.appState.latestProgressForSeries(widget.series.id);
    final targetEpNum = progress?.episodeNumber ?? 1;
    final pageIndex = ((targetEpNum - 1) ~/ 15) + 1;

    final page = await widget.appState.repository.fetchEpisodesPage(
      seriesId: widget.series.id,
      page: pageIndex,
      pageSize: 15,
    );
    if (!mounted) return;

    EpisodeModel? found;
    for (final ep in page.items) {
      if (ep.episodeNumber == targetEpNum) {
        found = ep;
        break;
      }
    }
    if (found != null) {
      _openEpisodePlayer(
        found,
        initialPos: progress?.progressSeconds ?? 0,
      );
    } else {
      _openAllEpisodes(highlightEpisodeNumber: targetEpNum);
    }
  }

  String _formatDate(DateTime date) {
    const months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, _) {
        final lang = widget.appState.languageCode;
        final title = widget.series.localizedTitle(lang);
        final inWatchlist = widget.appState.isInWatchlist(widget.series.id);
        final progress =
            widget.appState.latestProgressForSeries(widget.series.id);

        return Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 300,
                pinned: true,
                backgroundColor: AppColors.obsidian,
                leading: Padding(
                  padding: const EdgeInsets.all(8),
                  child: CircleAvatar(
                    backgroundColor: AppColors.obsidian.withValues(alpha: 0.72),
                    child: IconButton(
                      tooltip: 'Back',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(
                        Icons.arrow_back_rounded,
                        color: AppColors.textPrimary,
                        size: 20,
                      ),
                    ),
                  ),
                ),
                flexibleSpace: FlexibleSpaceBar(
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      DramaPosterArtwork(
                        title: title,
                        genre: widget.series.genreName,
                        languageCode: widget.series.languageCode,
                        primaryColor: widget.series.primaryColor,
                        accentColor: widget.series.accentColor,
                        motifSeed: widget.series.motifSeed,
                        imageUrl: widget.series.bannerUrl,
                        isBanner: true,
                        showTitleOverlay: false,
                        showTopBadges: false,
                        borderRadius: 0,
                      ),
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                AppColors.obsidian.withValues(alpha: 0.45),
                                Colors.transparent,
                                AppColors.obsidian.withValues(alpha: 0.85),
                                AppColors.obsidian,
                              ],
                              stops: const [0.0, 0.28, 0.72, 1.0],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 16,
                        child: ResponsiveCenter(
                          maxWidth: 860,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                            SizedBox(
                              width: 96,
                              height: 140,
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: AppColors.goldBorder,
                                    width: 1.4,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.65),
                                      blurRadius: 18,
                                      offset: const Offset(0, 8),
                                    ),
                                  ],
                                ),
                                child: DramaPosterArtwork(
                                  title: title,
                                  genre: widget.series.genreName,
                                  languageCode: widget.series.languageCode,
                                  primaryColor: widget.series.primaryColor,
                                  accentColor: widget.series.accentColor,
                                  motifSeed: widget.series.motifSeed,
                                  imageUrl: widget.series.posterUrl,
                                  showTitleOverlay: false,
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CinemaStatusBadge(
                                    label:
                                        '${widget.series.genreName.toUpperCase()} • ${widget.series.totalEpisodes} EPISODES',
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.headlineSmall,
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 10,
                                    runSpacing: 4,
                                    children: [
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.star_rounded,
                                            size: 15,
                                            color: AppColors.goldBright,
                                          ),
                                          const SizedBox(width: 3),
                                          Text(
                                            '${widget.series.rating}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                      Text(
                                        '${widget.series.viewsLabel} views',
                                        style: Theme.of(
                                          context,
                                        ).textTheme.bodySmall,
                                      ),
                                      Text(
                                        'Released ${_formatDate(widget.series.releaseDate)}',
                                        style: Theme.of(
                                          context,
                                        ).textTheme.bodySmall,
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
                    ],
                  ),
                ),
              ),

              SliverToBoxAdapter(
                child: ResponsiveCenter(
                  maxWidth: 860,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    // Primary actions
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _handleWatchOrResume,
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: Text(
                              progress != null
                                  ? 'Resume Ep ${progress.episodeNumber}'
                                  : 'Watch Free Ep 1',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        OutlinedButton.icon(
                          onPressed: () async {
                            if (widget.appState.isGuest) {
                              final signedIn = await showGuestAuthPrompt(
                                context,
                                appState: widget.appState,
                                feature: GuestRestrictedFeature.watchlist,
                              );
                              if (!signedIn || !context.mounted) return;
                            }
                            widget.appState.toggleWatchlist(widget.series.id);
                            final savedNow = widget.appState.isInWatchlist(
                              widget.series.id,
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  savedNow
                                      ? 'Added to My Watchlist'
                                      : 'Removed from My Watchlist',
                                ),
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          },
                          icon: Icon(
                            inWatchlist
                                ? Icons.bookmark_added_rounded
                                : Icons.bookmark_add_outlined,
                          ),
                          label: Text(inWatchlist ? 'Saved' : 'Watchlist'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // Metadata chips
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        Chip(
                          avatar: const Icon(
                            Icons.language_rounded,
                            size: 16,
                            color: AppColors.goldBright,
                          ),
                          label: Text(
                            'Audio: ${AppStrings.languageLabels[widget.series.languageCode] ?? widget.series.languageCode}',
                          ),
                        ),
                        Chip(
                          avatar: const Icon(
                            Icons.lock_open_rounded,
                            size: 16,
                            color: AppColors.success,
                          ),
                          label: Text(
                            'First ${widget.series.freeEpisodesCount} Eps Free',
                          ),
                        ),
                        const Chip(
                          avatar: Icon(
                            Icons.check_circle_outline_rounded,
                            size: 16,
                            color: AppColors.goldBright,
                          ),
                          label: Text('Published'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Synopsis
                    Text(
                      'Storyline',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.series.description,
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 20),

                    // Cast & Seasons metadata from backend (when available)
                    if (widget.appState is LiveReelGathaAppState) ...[
                      Builder(
                        builder: (_) {
                          final extras = (widget.appState as LiveReelGathaAppState)
                              .seriesExtras(widget.series.id);
                          if (extras == null ||
                              (extras.castInfo.isEmpty && extras.seasons.isEmpty)) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 20),
                            child: CinemaGlassSurface(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (extras.seasons.isNotEmpty) ...[
                                    const Text(
                                      'SEASONS',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.8,
                                        color: AppColors.goldBright,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 6,
                                      children: [
                                        for (final season in extras.seasons)
                                          CinemaStatusBadge(
                                            label: season.title,
                                          ),
                                      ],
                                    ),
                                  ],
                                  if (extras.castInfo.isNotEmpty) ...[
                                    if (extras.seasons.isNotEmpty)
                                      const SizedBox(height: 14),
                                    Text(
                                      'Cast & Credits',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                    const SizedBox(height: 10),
                                    SizedBox(
                                      height: 64,
                                      child: ListView.separated(
                                        scrollDirection: Axis.horizontal,
                                        itemCount: extras.castInfo.length,
                                        separatorBuilder: (_, _) =>
                                            const SizedBox(width: 10),
                                        itemBuilder: (context, index) {
                                          final c = extras.castInfo[index];
                                          final initial = c.name.trim().isNotEmpty
                                              ? c.name.trim()[0].toUpperCase()
                                              : 'R';
                                          return Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 8,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.obsidian
                                                  .withValues(alpha: 0.55),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(
                                                color: AppColors.borderSubtle,
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                CircleAvatar(
                                                  radius: 16,
                                                  backgroundColor:
                                                      AppColors.goldSurface,
                                                  child: Text(
                                                    initial,
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      color:
                                                          AppColors.goldBright,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 10),
                                                Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: [
                                                    Text(
                                                      c.name,
                                                      style: const TextStyle(
                                                        fontSize: 12.5,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                    Text(
                                                      c.characterName.isNotEmpty
                                                          ? c.characterName
                                                          : c.role,
                                                      style: Theme.of(context)
                                                          .textTheme
                                                          .bodySmall,
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ],

                    // Monetization guide
                    MonetizationInfoCard(
                      series: widget.series,
                      onBrowseEpisodes: _openAllEpisodes,
                      activeSeriesPass:
                          widget.appState.activeSeriesPassFor(widget.series.id),
                      hasActiveMembership: widget.appState.hasActiveMembership,
                    ),
                    const SizedBox(height: 24),

                    // Preview first 6 free episodes
                    CinemaSectionHeader(
                      padding: EdgeInsets.zero,
                      title:
                          'Free Episodes (1–${widget.series.freeEpisodesCount})',
                      actionLabel: 'All ${widget.series.totalEpisodes}',
                      onActionTap: _openAllEpisodes,
                    ),
                    const SizedBox(height: 8),
                    if (_isLoadingPreview)
                      const CinematicLoader(label: 'Loading preview...')
                    else if (_previewError != null)
                      CinematicErrorState(
                        title: 'Preview Failed',
                        message: _previewError!,
                        onRetry: _loadFirstPagePreview,
                      )
                    else
                      for (final ep in _previewEpisodes)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: EpisodeTile(
                            series: widget.series,
                            episode: ep,
                            entitlementStatus: widget.appState
                                .evaluateEpisodeEntitlement(widget.series, ep),
                            onTap: () => _openEpisodePlayer(ep),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
