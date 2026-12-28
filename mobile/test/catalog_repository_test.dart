import 'package:flutter_test/flutter_test.dart';
import 'package:reelgatha/core/constants/app_constants.dart';
import 'package:reelgatha/data/models/episode_model.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';

void main() {
  group('SampleCatalogRepository & ReelGathaAppState', () {
    late SampleCatalogRepository repository;
    late ReelGathaAppState appState;

    setUp(() {
      repository = SampleCatalogRepository();
      appState = ReelGathaAppState(repository: repository);
    });

    test('contains all 10 required drama categories', () {
      final genreNames = repository.getGenres().map((g) => g.nameEn).toSet();
      expect(
        genreNames,
        containsAll(<String>[
          'Romance',
          'Mafia',
          'Thriller',
          'Fantasy',
          'Horror',
          'Comedy',
          'Family',
          'Mystery',
          'Action',
          'Drama',
        ]),
      );
    });

    test('every sample series has 30-40 episodes with first 6 free', () async {
      final seriesList = repository.getAllSeries();
      expect(seriesList, isNotEmpty);

      for (final series in seriesList) {
        expect(series.totalEpisodes, inInclusiveRange(30, 40));
        expect(series.freeEpisodesCount, equals(AppConstants.defaultFreeEpisodes));

        final page1 = await repository.fetchEpisodesPage(
          seriesId: series.id,
          page: 1,
          pageSize: 15,
        );
        expect(page1.items.length, 15);
        for (final ep in page1.items) {
          if (ep.episodeNumber <= 6) {
            expect(ep.accessRule, EpisodeAccessRule.free);
            expect(ep.isFree, isTrue);
          } else {
            expect(ep.accessRule, EpisodeAccessRule.adOrPurchase);
            expect(ep.isFree, isFalse);
          }
        }
      }
    });

    test('episode pagination never loads all episodes at once', () async {
      const seriesId = 'series_hyderabad_heir'; // 38 episodes

      final page1 = await repository.fetchEpisodesPage(
        seriesId: seriesId,
        page: 1,
        pageSize: 15,
      );
      expect(page1.items.length, 15);
      expect(page1.items.first.episodeNumber, 1);
      expect(page1.items.last.episodeNumber, 15);
      expect(page1.hasMore, isTrue);

      final page2 = await repository.fetchEpisodesPage(
        seriesId: seriesId,
        page: 2,
        pageSize: 15,
      );
      expect(page2.items.length, 15);
      expect(page2.items.first.episodeNumber, 16);
      expect(page2.items.last.episodeNumber, 30);
      expect(page2.hasMore, isTrue);

      final page3 = await repository.fetchEpisodesPage(
        seriesId: seriesId,
        page: 3,
        pageSize: 15,
      );
      expect(page3.items.length, 8);
      expect(page3.items.first.episodeNumber, 31);
      expect(page3.items.last.episodeNumber, 38);
      expect(page3.hasMore, isFalse);

      final page4 = await repository.fetchEpisodesPage(
        seriesId: seriesId,
        page: 4,
        pageSize: 15,
      );
      expect(page4.items, isEmpty);
      expect(page4.hasMore, isFalse);
    });

    test('watchlist toggle and genre filter update state accurately', () {
      const targetId = 'series_monsoon_contract';
      expect(appState.isInWatchlist(targetId), isFalse);

      appState.toggleWatchlist(targetId);
      expect(appState.isInWatchlist(targetId), isTrue);

      appState.selectGenre('genre_romance');
      expect(appState.filteredSeries.length, 1);
      expect(appState.filteredSeries.first.id, targetId);

      // Selecting the same genre again resets to all series.
      appState.selectGenre('genre_romance');
      expect(appState.selectedGenreId, isNull);
      expect(appState.filteredSeries.length, repository.getAllSeries().length);
    });
  });
}
