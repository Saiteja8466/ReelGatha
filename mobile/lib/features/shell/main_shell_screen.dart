import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/constants/app_constants.dart';
import 'package:reelgatha/core/constants/app_strings.dart';
import 'package:reelgatha/core/widgets/cinematic_empty_state.dart';
import 'package:reelgatha/core/widgets/drama_poster_art.dart';
import 'package:reelgatha/core/widgets/reelgatha_logo.dart';
import 'package:reelgatha/data/models/series_model.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';
import 'package:reelgatha/features/home/home_screen.dart';
import 'package:reelgatha/features/series/series_details_screen.dart';

/// Root navigation shell hosting Home plus Phase 1 Categories, Watchlist, and Profile previews.
class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key, required this.appState});

  final ReelGathaAppState appState;

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  int _selectedIndex = 0;

  void _openSeries(SeriesModel series) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            SeriesDetailsScreen(series: series, appState: widget.appState),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, _) {
        final strings = AppStrings(widget.appState.languageCode);

        final pages = <Widget>[
          HomeScreen(appState: widget.appState),
          _CategoriesPreviewView(
            appState: widget.appState,
            onBrowseGenreInHome: (genreId) {
              widget.appState.selectGenre(genreId);
              setState(() => _selectedIndex = 0);
            },
          ),
          _WatchlistPreviewView(
            appState: widget.appState,
            onSeriesTap: _openSeries,
            onExploreTap: () => setState(() => _selectedIndex = 0),
          ),
          _ProfilePreviewView(appState: widget.appState),
        ];

        return Scaffold(
          body: IndexedStack(index: _selectedIndex, children: pages),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _selectedIndex,
            onDestinationSelected: (index) =>
                setState(() => _selectedIndex = index),
            destinations: [
              NavigationDestination(
                icon: const Icon(Icons.home_outlined),
                selectedIcon: const Icon(Icons.home_rounded),
                label: strings.homeTab,
              ),
              NavigationDestination(
                icon: const Icon(Icons.grid_view_outlined),
                selectedIcon: const Icon(Icons.grid_view_rounded),
                label: strings.categoriesTab,
              ),
              NavigationDestination(
                icon: const Icon(Icons.bookmark_outline_rounded),
                selectedIcon: const Icon(Icons.bookmark_rounded),
                label: strings.watchlistTab,
              ),
              NavigationDestination(
                icon: const Icon(Icons.person_outline_rounded),
                selectedIcon: const Icon(Icons.person_rounded),
                label: strings.profileTab,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _CategoriesPreviewView extends StatelessWidget {
  const _CategoriesPreviewView({
    required this.appState,
    required this.onBrowseGenreInHome,
  });

  final ReelGathaAppState appState;
  final ValueChanged<String> onBrowseGenreInHome;

  @override
  Widget build(BuildContext context) {
    final genres = appState.repository.getGenres();
    final allSeries = appState.repository.getAllSeries();

    return Scaffold(
      appBar: AppBar(title: const Text('Categories')),
      body: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.55,
        ),
        itemCount: genres.length,
        itemBuilder: (context, index) {
          final genre = genres[index];
          final count =
              allSeries.where((s) => s.genreId == genre.id).length;
          return InkWell(
            onTap: () => onBrowseGenreInHome(genre.id),
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.charcoalCard,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: genre.accentColor.withValues(alpha: 0.45),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(genre.icon, color: genre.accentColor, size: 26),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        genre.localizedName(appState.languageCode),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        '$count sample series',
                        style: Theme.of(context).textTheme.bodySmall,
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

class _WatchlistPreviewView extends StatelessWidget {
  const _WatchlistPreviewView({
    required this.appState,
    required this.onSeriesTap,
    required this.onExploreTap,
  });

  final ReelGathaAppState appState;
  final ValueChanged<SeriesModel> onSeriesTap;
  final VoidCallback onExploreTap;

  @override
  Widget build(BuildContext context) {
    final saved = appState.watchlistSeries;

    return Scaffold(
      appBar: AppBar(title: const Text('My Watchlist')),
      body: saved.isEmpty
          ? CinematicEmptyState(
              icon: Icons.bookmark_border_rounded,
              title: 'Your Watchlist is Empty',
              message:
                  'Tap Save on any drama series to keep it ready for binge watching.',
              actionLabel: 'Browse Dramas',
              onAction: onExploreTap,
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: saved.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final series = saved[index];
                final title = series.localizedTitle(appState.languageCode);

                return InkWell(
                  onTap: () => onSeriesTap(series),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.charcoalCard,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.borderSubtle),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 72,
                          height: 102,
                          child: DramaPosterArtwork(
                            title: title,
                            genre: series.genreName,
                            languageCode: series.languageCode,
                            primaryColor: series.primaryColor,
                            accentColor: series.accentColor,
                            motifSeed: series.motifSeed,
                            imageUrl: series.posterUrl,
                            showTitleOverlay: false,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${series.genreName.toUpperCase()} • ${series.totalEpisodes} EPS',
                                style: Theme.of(context).textTheme.labelMedium,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                title,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                series.description,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Remove from Watchlist',
                          onPressed: () => appState.toggleWatchlist(series.id),
                          icon: const Icon(
                            Icons.bookmark_remove_rounded,
                            color: AppColors.goldBright,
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

class _ProfilePreviewView extends StatelessWidget {
  const _ProfilePreviewView({required this.appState});

  final ReelGathaAppState appState;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Account & Settings Preview')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.charcoalCard,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.goldBorder),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ReelGathaWordmark(markSize: 40, showTagline: true),
                SizedBox(height: 12),
                Text(
                  'Phase 1 Local Preview Mode',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.goldBright,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Authentication, Supabase sync, Cloudflare Stream playback, and Google Play Billing connect in Phases 3–5.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Language Preference',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final code in AppConstants.supportedLanguages)
                ChoiceChip(
                  label: Text(AppStrings.languageLabels[code] ?? code),
                  selected: appState.languageCode == code,
                  onSelected: (_) => appState.setLanguage(code),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
