import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/core/constants/app_constants.dart';
import 'package:reelgatha/data/models/episode_model.dart';
import 'package:reelgatha/data/models/genre_model.dart';
import 'package:reelgatha/data/models/series_model.dart';
import 'package:reelgatha/data/models/watch_progress_model.dart';
import 'package:reelgatha/data/sample/sample_catalog.dart';

/// Paginated response wrapper so episode lists never load all items at once.
class PaginatedEpisodesResult {
  const PaginatedEpisodesResult({
    required this.items,
    required this.page,
    required this.pageSize,
    required this.totalItems,
    required this.hasMore,
  });

  final List<EpisodeModel> items;
  final int page;
  final int pageSize;
  final int totalItems;
  final bool hasMore;
}

/// Abstract catalog contract (implemented by SampleCatalogRepository in Phase 1
/// and swapped to SupabaseCatalogRepository in Phase 3).
abstract class CatalogRepository {
  List<GenreModel> getGenres();
  List<SeriesModel> getAllSeries();
  SeriesModel? findSeriesById(String seriesId);
  List<WatchProgressModel> getContinueWatching();

  Future<PaginatedEpisodesResult> fetchEpisodesPage({
    required String seriesId,
    required int page,
    int pageSize = AppConstants.episodePageSize,
  });
}

/// Phase 1 in-memory sample repository with real pagination slicing.
class SampleCatalogRepository implements CatalogRepository {
  SampleCatalogRepository() {
    for (final series in SampleCatalog.seriesList) {
      _episodesBySeries[series.id] = SampleCatalog.buildEpisodesForSeries(
        series,
      );
    }
  }

  final Map<String, List<EpisodeModel>> _episodesBySeries =
      <String, List<EpisodeModel>>{};

  @override
  List<GenreModel> getGenres() => SampleCatalog.genres;

  @override
  List<SeriesModel> getAllSeries() => SampleCatalog.seriesList;

  @override
  SeriesModel? findSeriesById(String seriesId) {
    for (final series in SampleCatalog.seriesList) {
      if (series.id == seriesId) return series;
    }
    return null;
  }

  @override
  List<WatchProgressModel> getContinueWatching() =>
      SampleCatalog.sampleContinueWatching;

  @override
  Future<PaginatedEpisodesResult> fetchEpisodesPage({
    required String seriesId,
    required int page,
    int pageSize = AppConstants.episodePageSize,
  }) async {
    assert(page >= 1, 'Page index must be 1-based');
    assert(pageSize > 0, 'Page size must be positive');

    final allEpisodes = _episodesBySeries[seriesId] ?? const <EpisodeModel>[];
    final startIndex = (page - 1) * pageSize;

    if (startIndex >= allEpisodes.length) {
      return PaginatedEpisodesResult(
        items: const <EpisodeModel>[],
        page: page,
        pageSize: pageSize,
        totalItems: allEpisodes.length,
        hasMore: false,
      );
    }

    final endIndex = (startIndex + pageSize).clamp(0, allEpisodes.length);
    final slice = allEpisodes.sublist(startIndex, endIndex);

    return PaginatedEpisodesResult(
      items: slice,
      page: page,
      pageSize: pageSize,
      totalItems: allEpisodes.length,
      hasMore: endIndex < allEpisodes.length,
    );
  }
}

/// Lightweight Phase 1 state holder for language, watchlist, and category filters.
class ReelGathaAppState extends ChangeNotifier {
  ReelGathaAppState({CatalogRepository? repository})
    : repository = repository ?? SampleCatalogRepository();

  final CatalogRepository repository;

  String _languageCode = 'en';
  String? _selectedGenreId;
  final Set<String> _watchlistSeriesIds = <String>{'series_hyderabad_heir'};

  String get languageCode => _languageCode;
  String? get selectedGenreId => _selectedGenreId;
  Set<String> get watchlistSeriesIds => Set.unmodifiable(_watchlistSeriesIds);

  void setLanguage(String code) {
    if (!AppConstants.supportedLanguages.contains(code) ||
        _languageCode == code) {
      return;
    }
    _languageCode = code;
    notifyListeners();
  }

  void selectGenre(String? genreId) {
    if (_selectedGenreId == genreId) {
      _selectedGenreId = null;
    } else {
      _selectedGenreId = genreId;
    }
    notifyListeners();
  }

  bool isInWatchlist(String seriesId) => _watchlistSeriesIds.contains(seriesId);

  void toggleWatchlist(String seriesId) {
    if (!_watchlistSeriesIds.add(seriesId)) {
      _watchlistSeriesIds.remove(seriesId);
    }
    notifyListeners();
  }

  List<SeriesModel> get filteredSeries {
    final all = repository.getAllSeries();
    if (_selectedGenreId == null) return all;
    return all.where((s) => s.genreId == _selectedGenreId).toList();
  }

  List<SeriesModel> get watchlistSeries {
    return repository
        .getAllSeries()
        .where((s) => _watchlistSeriesIds.contains(s.id))
        .toList();
  }
}
