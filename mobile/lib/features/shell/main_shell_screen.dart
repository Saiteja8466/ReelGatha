import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/constants/app_strings.dart';
import 'package:reelgatha/core/widgets/cinema_ui.dart';
import 'package:reelgatha/core/widgets/cinematic_empty_state.dart';
import 'package:reelgatha/core/widgets/drama_poster_art.dart';
import 'package:reelgatha/core/widgets/guest_auth_prompt.dart';
import 'package:reelgatha/data/models/series_model.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';
import 'package:reelgatha/features/feed/vertical_feed_screen.dart';
import 'package:reelgatha/features/history/watch_history_screen.dart';
import 'package:reelgatha/features/home/home_screen.dart';
import 'package:reelgatha/features/profile/profile_screen.dart';
import 'package:reelgatha/features/series/series_details_screen.dart';

/// Root 5-tab OTT navigation shell (Home, Reels Feed, Categories, Watchlist, Profile).
class MainShellScreen extends StatefulWidget {
  const MainShellScreen({
    super.key,
    required this.appState,
    this.initialIndex = 0,
  });

  final ReelGathaAppState appState;
  final int initialIndex;

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  late int _selectedIndex;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex;
  }

  void _openSeries(SeriesModel series) {
    Navigator.of(context).push(
      cinemaPageRoute<void>(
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
          VerticalFeedScreen(
            appState: widget.appState,
            isActiveTab: _selectedIndex == 1,
          ),
          _CategoriesGridView(
            appState: widget.appState,
            onBrowseGenreInHome: (genreId) {
              widget.appState.selectGenre(genreId);
              setState(() => _selectedIndex = 0);
            },
          ),
          _WatchlistView(
            appState: widget.appState,
            onSeriesTap: _openSeries,
            onExploreTap: () => setState(() => _selectedIndex = 0),
          ),
          ProfileScreen(
            appState: widget.appState,
            onOpenWatchlistTab: () => setState(() => _selectedIndex = 3),
          ),
        ];

        return Scaffold(
          body: IndexedStack(index: _selectedIndex, children: pages),
          bottomNavigationBar: Container(
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(color: AppColors.borderSubtle, width: 0.8),
              ),
            ),
            child: NavigationBar(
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
                icon: const Icon(Icons.play_circle_outline_rounded),
                selectedIcon: const Icon(Icons.play_circle_fill_rounded),
                label: strings.feedTab,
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
          ),
        );
      },
    );
  }
}

class _CategoriesGridView extends StatelessWidget {
  const _CategoriesGridView({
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
      body: LayoutBuilder(
        builder: (context, constraints) {
          final crossAxisCount = constraints.maxWidth >= 900
              ? 4
              : (constraints.maxWidth >= 600 ? 3 : 2);
          return GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.55,
            ),
            itemCount: genres.length,
            itemBuilder: (context, index) {
              final genre = genres[index];
              final count = allSeries
                  .where((s) => s.genreId == genre.id)
                  .length;
              return InkWell(
                onTap: () => onBrowseGenreInHome(genre.id),
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: <Color>[
                        genre.accentColor.withValues(alpha: 0.14),
                        AppColors.charcoalCard,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: genre.accentColor.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppColors.obsidian.withValues(alpha: 0.72),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              genre.icon,
                              color: genre.accentColor,
                              size: 20,
                            ),
                          ),
                          CinemaStatusBadge(
                            label: '$count DRAMA${count == 1 ? '' : 'S'}',
                            color: genre.accentColor,
                          ),
                        ],
                      ),
                      Text(
                        genre.localizedName(appState.languageCode),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _WatchlistView extends StatelessWidget {
  const _WatchlistView({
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
      appBar: AppBar(
        title: const Text('My Watchlist'),
        actions: [
          IconButton(
            tooltip: 'Watch History',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => WatchHistoryScreen(appState: appState),
                ),
              );
            },
            icon: const Icon(Icons.history_rounded),
          ),
        ],
      ),
      body: appState.isGuest
          ? GuestRestrictedPlaceholder(
              appState: appState,
              feature: GuestRestrictedFeature.watchlist,
              onContinueBrowsing: onExploreTap,
            )
          : saved.isEmpty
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
