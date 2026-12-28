import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/constants/app_strings.dart';
import 'package:reelgatha/core/widgets/cinematic_empty_state.dart';
import 'package:reelgatha/core/widgets/reelgatha_logo.dart';
import 'package:reelgatha/data/models/series_model.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';
import 'package:reelgatha/features/episodes/episode_list_screen.dart';
import 'package:reelgatha/features/home/widgets/category_chip_strip.dart';
import 'package:reelgatha/features/home/widgets/continue_watching_rail.dart';
import 'package:reelgatha/features/home/widgets/featured_banner_carousel.dart';
import 'package:reelgatha/features/home/widgets/series_poster_rail.dart';
import 'package:reelgatha/features/home/widgets/sponsored_placement_card.dart';
import 'package:reelgatha/features/series/series_details_screen.dart';

/// Main ReelGatha Home Screen displaying featured dramas, rails, categories, and sponsored slots.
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

  void _openEpisodeList(
    BuildContext context,
    SeriesModel series, {
    int? highlightEpisodeNumber,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EpisodeListScreen(
          series: series,
          appState: appState,
          highlightEpisodeNumber: highlightEpisodeNumber,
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
          'Phase 1 Preview Mode:\n\n'
          '• First 6 episodes of every series are free.\n'
          '• Rewarded ads unlock 1 episode permanently (up to 10/day resetting midnight IST).\n'
          '• Full series unlock intro price: ₹2 (one-time).\n'
          '• Optional Premium Membership: ₹699/month.\n\n'
          'Real billing & AdMob integration will be enabled only after backend verification in Phase 5.',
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
        final recommended = filtered.where((s) => s.isRecommended).toList();
        final continueWatching = appState.repository.getContinueWatching();

        return Scaffold(
          appBar: AppBar(
            titleSpacing: 16,
            title: const ReelGathaWordmark(markSize: 32),
            actions: [
              TextButton.icon(
                onPressed: () => _showLanguagePicker(context),
                icon: const Icon(
                  Icons.translate_rounded,
                  size: 16,
                  color: AppColors.goldBright,
                ),
                label: Text(
                  AppStrings.shortLanguageLabels[appState.languageCode] ?? 'EN',
                  style: const TextStyle(
                    color: AppColors.goldBright,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 6),
            ],
          ),
          body: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.charcoalCard,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.borderSubtle),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.auto_awesome_rounded,
                          size: 15,
                          color: AppColors.goldBright,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${strings.sampleModeBadge} • ${strings.tagline}',
                            style: Theme.of(context).textTheme.bodySmall,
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
                  onWatchTap: (series) =>
                      _openEpisodeList(context, series, highlightEpisodeNumber: 1),
                  onDetailsTap: (series) => _openSeriesDetails(context, series),
                ),
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 22)),

              // Continue Watching
              if (continueWatching.isNotEmpty) ...[
                _SectionHeader(title: strings.continueWatching),
                const SliverToBoxAdapter(child: SizedBox(height: 10)),
                SliverToBoxAdapter(
                  child: ContinueWatchingRail(
                    items: continueWatching,
                    seriesLookup: appState.repository.findSeriesById,
                    languageCode: appState.languageCode,
                    onItemTap: (series, progress) => _openEpisodeList(
                      context,
                      series,
                      highlightEpisodeNumber: progress.episodeNumber,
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
                _SectionHeader(title: 'Matching Dramas (${filtered.length})'),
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

                // Sponsored Content Placement (clearly labeled sample)
                SliverToBoxAdapter(
                  child: SponsoredPlacementCard(
                    strings: strings,
                    onLearnMore: () => _showSponsoredPreviewInfo(context),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 24)),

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
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Container(
              width: 3,
              height: 18,
              decoration: BoxDecoration(
                color: AppColors.goldBright,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            const SizedBox(width: 8),
            Text(title, style: Theme.of(context).textTheme.titleLarge),
          ],
        ),
      ),
    );
  }
}
