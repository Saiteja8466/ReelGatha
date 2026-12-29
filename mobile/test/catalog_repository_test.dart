import 'package:flutter_test/flutter_test.dart';
import 'package:reelgatha/core/constants/app_constants.dart';
import 'package:reelgatha/core/storage/key_value_storage.dart';
import 'package:reelgatha/data/models/account_models.dart';
import 'package:reelgatha/data/models/episode_model.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';

void main() {
  group('SampleCatalogRepository & ReelGathaAppState', () {
    late SampleCatalogRepository repository;
    late InMemoryKeyValueStorage storage;
    late ReelGathaAppState appState;

    setUp(() {
      repository = SampleCatalogRepository();
      storage = InMemoryKeyValueStorage();
      appState = ReelGathaAppState(
        repository: repository,
        storage: storage,
      );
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
        expect(
          series.freeEpisodesCount,
          equals(AppConstants.defaultFreeEpisodes),
        );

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
      const seriesId = 'series_hyderabad_heir';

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

    test('guest mode blocks account watchlist/history/profile and creates no fake session', () async {
      appState.enterGuestMode();
      expect(appState.isGuest, isTrue);
      expect(appState.isGuestSession, isTrue);
      expect(appState.watchlistSeries, isEmpty);
      expect(appState.watchHistory, isEmpty);
      expect(appState.transactions, isEmpty);

      expect(appState.toggleWatchlist('series_monsoon_contract'), isFalse);
      expect(appState.isInWatchlist('series_monsoon_contract'), isFalse);

      appState.recordWatchProgress(
        seriesId: 'series_hyderabad_heir',
        episodeNumber: 2,
        progressSeconds: 20,
        durationSeconds: 90,
      );
      expect(appState.watchHistory, isEmpty);

      appState.updateUserProfile(fullName: 'Fake Name');
      expect(appState.userProfile.fullName, 'Guest Viewer');
      expect(appState.userProfile.isGuest, isTrue);

      // Re-hydrating must never restore a fake authenticated session.
      final fresh = ReelGathaAppState(
        repository: repository,
        storage: storage,
        initialOnboardingComplete: false,
      );
      await fresh.hydrate();
      expect(fresh.isGuest, isTrue);
      expect(fresh.hasCompletedOnboarding, isFalse);
      expect(fresh.watchlistSeries, isEmpty);
      expect(fresh.watchHistory, isEmpty);
    });

    test('watchlist toggle, likes, creator follows, and genre filter work', () async {
      await appState.signInPreview(
        email: 'viewer@reelgatha.in',
        password: 'password123',
      );
      const targetId = 'series_monsoon_contract';
      expect(appState.isInWatchlist(targetId), isFalse);

      expect(appState.toggleWatchlist(targetId), isTrue);
      expect(appState.isInWatchlist(targetId), isTrue);

      final series = repository.findSeriesById(targetId)!;
      final baseLikes = appState.displayLikesCount(series);
      appState.toggleLikeSeries(targetId);
      expect(appState.isSeriesLiked(targetId), isTrue);
      expect(appState.displayLikesCount(series), baseLikes + 1);

      appState.toggleFollowCreator(series.creatorId);
      expect(appState.isFollowingCreator(series.creatorId), isTrue);

      appState.selectGenre('genre_romance');
      expect(appState.filteredSeries.length, 1);
      expect(appState.filteredSeries.first.id, targetId);

      appState.selectGenre('genre_romance');
      expect(appState.selectedGenreId, isNull);
      expect(appState.filteredSeries.length, repository.getAllSeries().length);
    });

    test('search filters across multi-language titles, genres, and audio', () {
      final cipherResults = appState.searchSeries(query: 'Charminar');
      expect(cipherResults.length, 1);
      expect(cipherResults.first.id, 'series_clocktower_cipher');

      final teluguTitleResults = appState.searchSeries(query: 'మాన్సూన్');
      expect(teluguTitleResults.length, 1);
      expect(teluguTitleResults.first.id, 'series_monsoon_contract');

      final hindiAudioOnly = appState.searchSeries(languageFilter: 'hi');
      expect(hindiAudioOnly, isNotEmpty);
      expect(hindiAudioOnly.every((s) => s.languageCode == 'hi'), isTrue);
    });

    test('watch history individual removal and privacy opt-out work', () async {
      await appState.signInPreview(
        email: 'viewer@reelgatha.in',
        password: 'password123',
      );
      final initialCount = appState.watchHistory.length;
      expect(initialCount, greaterThan(0));

      final firstSeriesId = appState.watchHistory.first.seriesId;
      appState.removeWatchHistoryItem(firstSeriesId);
      expect(appState.watchHistory.length, initialCount - 1);

      appState.updatePlaybackSettings(
        appState.playbackSettings.copyWith(saveWatchHistory: false),
      );
      appState.recordWatchProgress(
        seriesId: firstSeriesId,
        episodeNumber: 2,
        progressSeconds: 30,
        durationSeconds: 90,
      );
      expect(
        appState.watchHistory.any((w) => w.seriesId == firstSeriesId),
        isFalse,
      );
    });

    test('persists preferences, likes, follows, history, and tickets across hydration', () async {
      await appState.signInPreview(
        email: 'viewer@reelgatha.in',
        password: 'password123',
      );
      appState.setLanguage('te');
      appState.toggleWatchlist('series_courtroom_gold');
      appState.toggleLikeSeries('series_courtroom_gold');
      appState.toggleFollowCreator('studio_deccan');
      appState.toggleFavouriteGenre('genre_horror');
      appState.recordWatchProgress(
        seriesId: 'series_courtroom_gold',
        episodeNumber: 3,
        progressSeconds: 45,
        durationSeconds: 100,
      );
      appState.updatePlaybackSettings(
        const PlaybackSettingsModel(
          autoPlayNextEpisode: false,
          preferredQuality: '720p',
          wifiOnlyStreaming: true,
          amoledHighContrast: true,
          notifyPromotions: false,
        ),
      );
      appState.submitSupportTicket(
        category: 'playback',
        subject: 'Buffering on 4G',
        description: 'Testing adaptive bitrate switch behavior.',
      );
      appState.markAllNotificationsRead();

      final restored = ReelGathaAppState(
        repository: repository,
        storage: storage,
        initialOnboardingComplete: false,
      );
      await restored.hydrate();

      expect(restored.isGuest, isFalse);
      expect(restored.languageCode, 'te');
      expect(restored.isInWatchlist('series_courtroom_gold'), isTrue);
      expect(restored.isSeriesLiked('series_courtroom_gold'), isTrue);
      expect(restored.isFollowingCreator('studio_deccan'), isTrue);
      expect(restored.isFavouriteGenre('genre_horror'), isTrue);
      expect(restored.watchHistory.first.seriesId, 'series_courtroom_gold');
      expect(restored.watchHistory.first.episodeNumber, 3);
      expect(restored.playbackSettings.autoPlayNextEpisode, isFalse);
      expect(restored.playbackSettings.preferredQuality, '720p');
      expect(restored.playbackSettings.wifiOnlyStreaming, isTrue);
      expect(restored.playbackSettings.amoledHighContrast, isTrue);
      expect(restored.playbackSettings.notifyPromotions, isFalse);
      expect(restored.supportTickets.length, 1);
      expect(restored.unreadNotificationCount, 0);
    });
  });
}
