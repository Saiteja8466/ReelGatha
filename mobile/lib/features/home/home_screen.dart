import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/constants/app_strings.dart';
import 'package:reelgatha/core/widgets/cinematic_empty_state.dart';
import 'package:reelgatha/core/widgets/reelgatha_logo.dart';
import 'package:reelgatha/data/models/episode_model.dart';
import 'package:reelgatha/data/models/series_model.dart';
import 'package:reelgatha/data/models/watch_progress_model.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';
import 'package:reelgatha/domain/monetization/entitlement_evaluator.dart';
import 'package:reelgatha/features/episodes/episode_list_screen.dart';
import 'package:reelgatha/features/episodes/widgets/unlock_options_sheet.dart';
import 'package:reelgatha/features/home/widgets/category_chip_strip.dart';
import 'package:reelgatha/features/home/widgets/continue_watching_rail.dart';
import 'package:reelgatha/features/home/widgets/featured_banner_carousel.dart';
import 'package:reelgatha/features/home/widgets/series_poster_rail.dart';
import 'package:reelgatha/features/home/widgets/sponsored_placement_card.dart';
import 'package:reelgatha/features/notifications/notifications_screen.dart';
import 'package:reelgatha/features/player/video_player_screen.dart';
import 'package:reelgatha/features/search/search_screen.dart';
import 'package:reelgatha/features/series/series_details_screen.dart';

/// Main ReelGatha Home Screen displaying featured dramas, rails, categories, search, and notifications.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.appState});

  final ReelGathaAppState appState;

  void _openSeriesDetails(BuildContext context, SeriesModel series) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            SeriesDetailsScreen(series: series, appState: appState),
      ),
    );
  }

  Future<void> _playEpisode(
    BuildContext context,
    SeriesModel series, {
    required int episodeNumber,
    int initialPositionSeconds = 0,
  }) async {
    final pageIndex = ((episodeNumber - 1) ~/ 15) + 1;
    final page = await appState.repository.fetchEpisodesPage(
      seriesId: series.id,
      page: pageIndex,
      pageSize: 15,
    );
    if (!context.mounted) return;

    EpisodeModel? target;
    for (final ep in page.items) {
      if (ep.episodeNumber == episodeNumber) {
        target = ep;
        break;
      }
    }
    if (target == null) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => EpisodeListScreen(
            series: series,
            appState: appState,
            highlightEpisodeNumber: episodeNumber,
          ),
        ),
      );
      return;
    }

    final status = appState.evaluateEpisodeEntitlement(series, target);
    if (!EntitlementEvaluator.isUnlocked(status)) {
      showUnlockOptionsSheet(
        context,
        series: series,
        episode: target,
        appState: appState,
      );
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VideoPlayerScreen(
          series: series,
          initialEpisode: target!,
          appState: appState,
          initialPositionSeconds: initialPositionSeconds,
        ),
      ),
    );
  }

  void _showLanguagePicker(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.charcoalCard,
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
                Text(
                  'Choose Interface Language',
                  style: Theme.of(sheetContext).textTheme.titleLarge,
                ),
                const SizedBox(height: 6),
                Text(
                  'English is primary initially; Telugu & Hindi localized series titles are ready.',
                  style: Theme.of(sheetContext).textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                for (final entry in AppStrings.languageLabels.entries)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      appState.languageCode == entry.key
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded,
                      color: appState.languageCode == entry.key
                          ? AppColors.goldBright
                          : AppColors.textMuted,
                    ),
                    title: Text(entry.value),
                    onTap: () {
                      appState.setLanguage(entry.key);
                      Navigator.of(sheetContext).pop();
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showSponsoredPreviewInfo(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.charcoalCard,
        title: const Text('Monetization & Ads Preview'),
        content: const Text(
          'Preview Mode:\n\n'
          '• First 6 episodes of every published series are free.\n'
          '• Rewarded ads unlock 1 eligible episode each (up to 10/day resetting midnight IST).\n'
          '• ₹2 Series Pass: one-time payment for 24-hour access to one series (no auto-renewal).\n'
          '• Optional Premium Membership: ₹699/month (ad-free & all eligible premium episodes).\n\n'
          'Real billing & AdMob SSV activate only after backend verification in Phase 5.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final strings = AppStrings(appState.languageCode);
        final allSeries = appState.repository.getAllSeries();
        final filtered = appState.filteredSeries;
        final featured = allSeries.where((s) => s.isFeatured).toList();
        final popular = filtered.where((s) => s.isPopular).toList();
        final trending = filtered.where((s) => s.isTrending).toList();
        final recentlyAdded = filtered.where((s) => s.isRecentlyAdded).toList();
        final recommended = appState.personalizedRecommendations;
        final continueWatching =
            appState.isGuest ? const <WatchProgressModel>[] : appState.watchHistory;
        final unreadCount = appState.unreadNotificationCount;

        String? activeGenreName;
        if (appState.selectedGenreId != null) {
          for (final g in appState.repository.getGenres()) {
            if (g.id == appState.selectedGenreId) {
              activeGenreName = g.localizedName(appState.languageCode);
              break;
            }
          }
        }

        return Scaffold(
          appBar: AppBar(
            titleSpacing: 16,
            title: const ReelGathaWordmark(markSize: 32),
            actions: [
              Container(
                margin: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.charcoalCard.withValues(alpha: 0.85),
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: IconButton(
                  tooltip: 'Search dramas',
                  constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                  padding: EdgeInsets.zero,
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => SearchScreen(appState: appState),
                      ),
                    );
                  },
                  icon: const Icon(Icons.search_rounded, size: 20),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                margin: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.charcoalCard.withValues(alpha: 0.85),
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: IconButton(
                  tooltip: 'Notifications',
                  constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                  padding: EdgeInsets.zero,
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => NotificationsScreen(appState: appState),
                      ),
                    );
                  },
                  icon: Badge(
                    isLabelVisible: unreadCount > 0,
                    label: Text('$unreadCount'),
                    backgroundColor: AppColors.goldBright,
                    textColor: AppColors.obsidian,
                    child: const Icon(Icons.notifications_outlined, size: 20),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: OutlinedButton.icon(
                  onPressed: () => _showLanguagePicker(context),
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    backgroundColor:
                        AppColors.charcoalCard.withValues(alpha: 0.85),
                    side: const BorderSide(color: AppColors.borderSubtle),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    shape: const StadiumBorder(),
                  ),
                  icon: const Icon(
                    Icons.translate_rounded,
                    size: 14,
                    color: AppColors.goldBright,
                  ),
                  label: Text(
                    AppStrings.shortLanguageLabels[appState.languageCode] ??
                        'EN',
                    style: const TextStyle(
                      color: AppColors.goldBright,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          appState.isGuest
                              ? AppColors.goldSurface.withValues(alpha: 0.45)
                              : AppColors.charcoalElevated,
                          AppColors.charcoalCard,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: appState.isGuest
                            ? AppColors.goldBright.withValues(alpha: 0.35)
                            : AppColors.borderSubtle,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: AppColors.goldBright.withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.auto_awesome_rounded,
                            size: 14,
                            color: AppColors.goldBright,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            appState.isGuest
                                ? 'GUEST MODE • EP 1–6 FREE • ${strings.tagline}'
                                : '${strings.sampleModeBadge} • ${strings.tagline}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.2,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Featured Drama Banner
              SliverToBoxAdapter(
                child: FeaturedBannerCarousel(
                  featuredSeries: featured,
                  languageCode: appState.languageCode,
                  onWatchTap: (series) => _playEpisode(
                    context,
                    series,
                    episodeNumber: 1,
                  ),
                  onDetailsTap: (series) => _openSeriesDetails(context, series),
                ),
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 22)),

              // Continue Watching (live synced from watch history)
              if (continueWatching.isNotEmpty) ...[
                _SectionHeader(title: strings.continueWatching),
                const SliverToBoxAdapter(child: SizedBox(height: 10)),
                SliverToBoxAdapter(
                  child: ContinueWatchingRail(
                    items: continueWatching,
                    seriesLookup: appState.repository.findSeriesById,
                    languageCode: appState.languageCode,
                    onItemTap:
                        (SeriesModel series, WatchProgressModel progress) =>
                            _playEpisode(
                              context,
                              series,
                              episodeNumber: progress.episodeNumber,
                              initialPositionSeconds: progress.progressSeconds,
                            ),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],

              // Categories Strip
              _SectionHeader(title: strings.browseCategories),
              const SliverToBoxAdapter(child: SizedBox(height: 10)),
              SliverToBoxAdapter(
                child: CategoryChipStrip(
                  genres: appState.repository.getGenres(),
                  selectedGenreId: appState.selectedGenreId,
                  languageCode: appState.languageCode,
                  onGenreTap: appState.selectGenre,
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 22)),

              if (filtered.isEmpty)
                SliverToBoxAdapter(
                  child: CinematicEmptyState(
                    icon: Icons.movie_filter_rounded,
                    title: 'No dramas in this category yet',
                    message:
                        'Try selecting another genre or reset the filter to browse all ReelGatha series.',
                    actionLabel: 'Show All Dramas',
                    onAction: () => appState.selectGenre(null),
                  ),
                )
              else if (appState.selectedGenreId != null) ...[
                _SectionHeader(
                  title:
                      '${activeGenreName ?? "Filtered"} Dramas (${filtered.length})',
                  trailing: TextButton(
                    onPressed: () => appState.selectGenre(null),
                    child: const Text(
                      'Clear Filter',
                      style: TextStyle(color: AppColors.goldBright),
                    ),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 10)),
                SliverToBoxAdapter(
                  child: SeriesPosterRail(
                    seriesList: filtered,
                    languageCode: appState.languageCode,
                    onSeriesTap: (s) => _openSeriesDetails(context, s),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ] else ...[
                // Popular Dramas
                _SectionHeader(title: strings.popularDramas),
                const SliverToBoxAdapter(child: SizedBox(height: 10)),
                SliverToBoxAdapter(
                  child: SeriesPosterRail(
                    seriesList: popular,
                    languageCode: appState.languageCode,
                    onSeriesTap: (s) => _openSeriesDetails(context, s),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 24)),

                // Sponsored Content Placement (hidden for ad-free ₹699 members)
                if (!appState.isAdFreeUser) ...[
                  SliverToBoxAdapter(
                    child: SponsoredPlacementCard(
                      strings: strings,
                      onLearnMore: () => _showSponsoredPreviewInfo(context),
                    ),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                ],

                // Trending Series
                _SectionHeader(title: strings.trendingSeries),
                const SliverToBoxAdapter(child: SizedBox(height: 10)),
                SliverToBoxAdapter(
                  child: SeriesPosterRail(
                    seriesList: trending,
                    languageCode: appState.languageCode,
                    showRankBadges: true,
                    onSeriesTap: (s) => _openSeriesDetails(context, s),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 24)),

                // Recently Added
                _SectionHeader(title: strings.recentlyAdded),
                const SliverToBoxAdapter(child: SizedBox(height: 10)),
                SliverToBoxAdapter(
                  child: SeriesPosterRail(
                    seriesList: recentlyAdded,
                    languageCode: appState.languageCode,
                    onSeriesTap: (s) => _openSeriesDetails(context, s),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 24)),

                // Recommended Dramas
                _SectionHeader(title: strings.recommendedDramas),
                const SliverToBoxAdapter(child: SizedBox(height: 10)),
                SliverToBoxAdapter(
                  child: SeriesPosterRail(
                    seriesList: recommended,
                    languageCode: appState.languageCode,
                    onSeriesTap: (s) => _openSeriesDetails(context, s),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 32)),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Container(
              width: 3.5,
              height: 20,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.goldBright,
                    AppColors.goldBright.withValues(alpha: 0.25),
                  ],
                ),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      letterSpacing: 0.2,
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}
