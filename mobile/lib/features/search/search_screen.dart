import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/constants/app_constants.dart';
import 'package:reelgatha/core/constants/app_strings.dart';
import 'package:reelgatha/core/widgets/cinematic_empty_state.dart';
import 'package:reelgatha/core/widgets/drama_poster_art.dart';
import 'package:reelgatha/data/models/series_model.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';
import 'package:reelgatha/features/series/series_details_screen.dart';

/// Search and multi-criteria drama discovery screen (title, genre, language, sort).
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, required this.appState});

  final ReelGathaAppState appState;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _queryController = TextEditingController();
  String? _selectedGenreId;
  String? _selectedLanguage;
  SeriesSortOption _sortOption = SeriesSortOption.popular;

  static const List<String> _suggestions = <String>[
    'Billionaire',
    'Hyderabad',
    'Mafia',
    'Charminar',
    'Mystery',
  ];

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  void _openSeries(SeriesModel series) {
    final q = _queryController.text.trim();
    if (q.isNotEmpty) {
      widget.appState.addRecentSearch(q);
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            SeriesDetailsScreen(series: series, appState: widget.appState),
      ),
    );
  }

  void _resetFilters() {
    setState(() {
      _queryController.clear();
      _selectedGenreId = null;
      _selectedLanguage = null;
      _sortOption = SeriesSortOption.popular;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, _) {
        final genres = widget.appState.repository.getGenres();
        final results = widget.appState.searchSeries(
          query: _queryController.text,
          genreId: _selectedGenreId,
          languageFilter: _selectedLanguage,
          sortBy: _sortOption,
        );
        final recent = widget.appState.recentSearches;
        final isUnfilteredEmpty =
            _queryController.text.trim().isEmpty &&
            _selectedGenreId == null &&
            _selectedLanguage == null;
        final trending = widget.appState
            .searchSeries(sortBy: SeriesSortOption.trending)
            .take(4)
            .toList();

        return Scaffold(
          appBar: AppBar(title: const Text('Search Dramas')),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: TextField(
                  controller: _queryController,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (val) => widget.appState.addRecentSearch(val),
                  decoration: InputDecoration(
                    hintText: 'Search titles, genres, Telugu, Hindi...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _queryController.text.isNotEmpty
                        ? IconButton(
                            tooltip: 'Clear search',
                            onPressed: () {
                              _queryController.clear();
                              setState(() {});
                            },
                            icon: const Icon(Icons.close_rounded),
                          )
                        : null,
                    filled: true,
                    fillColor: AppColors.charcoalCard,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: AppColors.borderSubtle,
                      ),
                    ),
                  ),
                ),
              ),

              // Genre filter chips
              SizedBox(
                height: 40,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: genres.length + 1,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return FilterChip(
                        label: const Text('All Genres'),
                        selected: _selectedGenreId == null,
                        showCheckmark: false,
                        onSelected: (_) =>
                            setState(() => _selectedGenreId = null),
                      );
                    }
                    final genre = genres[index - 1];
                    return FilterChip(
                      label: Text(
                        genre.localizedName(widget.appState.languageCode),
                      ),
                      selected: _selectedGenreId == genre.id,
                      showCheckmark: false,
                      onSelected: (_) => setState(() {
                        _selectedGenreId = _selectedGenreId == genre.id
                            ? null
                            : genre.id;
                      }),
                    );
                  },
                ),
              ),

              // Audio language & Sort row
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ChoiceChip(
                        label: const Text('All Audio'),
                        selected: _selectedLanguage == null,
                        onSelected: (_) =>
                            setState(() => _selectedLanguage = null),
                      ),
                      const SizedBox(width: 6),
                      for (final code in AppConstants.supportedLanguages) ...[
                        ChoiceChip(
                          label: Text(
                            AppStrings.shortLanguageLabels[code] ?? code,
                          ),
                          selected: _selectedLanguage == code,
                          onSelected: (_) => setState(() {
                            _selectedLanguage = _selectedLanguage == code
                                ? null
                                : code;
                          }),
                        ),
                        const SizedBox(width: 6),
                      ],
                      const SizedBox(width: 8),
                      DropdownButton<SeriesSortOption>(
                        value: _sortOption,
                        dropdownColor: AppColors.charcoalCard,
                        underline: const SizedBox.shrink(),
                        items: const [
                          DropdownMenuItem(
                            value: SeriesSortOption.popular,
                            child: Text('Sort: Popular'),
                          ),
                          DropdownMenuItem(
                            value: SeriesSortOption.trending,
                            child: Text('Sort: Trending'),
                          ),
                          DropdownMenuItem(
                            value: SeriesSortOption.recentlyAdded,
                            child: Text('Sort: Recent'),
                          ),
                          DropdownMenuItem(
                            value: SeriesSortOption.highestRated,
                            child: Text('Sort: Top Rated'),
                          ),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            setState(() => _sortOption = val);
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),

              // Recent search pills
              if (recent.isNotEmpty && _queryController.text.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final term in recent) ...[
                                ActionChip(
                                  avatar: const Icon(
                                    Icons.history_rounded,
                                    size: 14,
                                  ),
                                  label: Text(term),
                                  onPressed: () {
                                    _queryController.text = term;
                                    setState(() {});
                                  },
                                ),
                                const SizedBox(width: 6),
                              ],
                            ],
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: widget.appState.clearRecentSearches,
                        child: const Text('Clear'),
                      ),
                    ],
                  ),
                ),

              // Suggestions & Trending discovery when query is empty
              if (isUnfilteredEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final hint in _suggestions)
                          ActionChip(
                            avatar: const Icon(
                              Icons.trending_up_rounded,
                              size: 14,
                              color: AppColors.goldBright,
                            ),
                            label: Text(hint),
                            onPressed: () {
                              _queryController.text = hint;
                              widget.appState.addRecentSearch(hint);
                              setState(() {});
                            },
                          ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Trending Now',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ),
              ],

              // Results
              Expanded(
                child: results.isEmpty
                    ? CinematicEmptyState(
                        icon: Icons.search_off_rounded,
                        title: 'No Matching Dramas',
                        message:
                            'No dramas matched your search or filters. Try resetting filters to explore all series.',
                        actionLabel: 'Reset Filters',
                        onAction: _resetFilters,
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                        itemCount: isUnfilteredEmpty
                            ? trending.length
                            : results.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final series = isUnfilteredEmpty
                              ? trending[index]
                              : results[index];
                          final title = series.localizedTitle(
                            widget.appState.languageCode,
                          );
                          return InkWell(
                            onTap: () => _openSeries(series),
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.charcoalCard,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: AppColors.borderSubtle,
                                ),
                              ),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 68,
                                    height: 98,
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
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                '${series.genreName.toUpperCase()} • ${series.languageCode.toUpperCase()} • ${series.totalEpisodes} EPS',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: Theme.of(
                                                  context,
                                                ).textTheme.labelMedium,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            const Icon(
                                              Icons.star_rounded,
                                              size: 14,
                                              color: AppColors.goldBright,
                                            ),
                                            const SizedBox(width: 2),
                                            Text(
                                              '${series.rating}',
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 5),
                                        Text(
                                          title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(
                                            context,
                                          ).textTheme.titleMedium,
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          series.description,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(
                                            context,
                                          ).textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  const Icon(
                                    Icons.chevron_right_rounded,
                                    color: AppColors.goldBright,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
