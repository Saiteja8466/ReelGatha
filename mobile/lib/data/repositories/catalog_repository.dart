import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/core/constants/app_constants.dart';
import 'package:reelgatha/core/storage/key_value_storage.dart';
import 'package:reelgatha/data/models/account_models.dart';
import 'package:reelgatha/data/models/episode_model.dart';
import 'package:reelgatha/data/models/genre_model.dart';
import 'package:reelgatha/data/models/series_model.dart';
import 'package:reelgatha/data/models/watch_progress_model.dart';
import 'package:reelgatha/data/repositories/service_contracts.dart';
import 'package:reelgatha/data/sample/sample_catalog.dart';
import 'package:reelgatha/domain/monetization/entitlement_evaluator.dart';

/// Sort modes supported by the Search & Discovery engine.
enum SeriesSortOption { popular, trending, recentlyAdded, highestRated }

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

/// Abstract catalog contract (implemented by SampleCatalogRepository now and
/// swapped to SupabaseCatalogRepository in Phase 3).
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

/// In-memory sample repository with real 15-item pagination slicing.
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

/// Application state controller backing all 20 OTT screens with persistence.
class ReelGathaAppState extends ChangeNotifier {
  ReelGathaAppState({
    CatalogRepository? repository,
    KeyValueStorage? storage,
    AuthRepository? authRepository,
    VideoStreamRepository? videoStreamRepository,
    MonetizationRepository? monetizationRepository,
    DateTime Function()? clock,
    bool initialOnboardingComplete = true,
  }) : repository = repository ?? SampleCatalogRepository(),
       _storage = storage ?? InMemoryKeyValueStorage(),
       authRepository = authRepository ?? LocalPreviewAuthRepository(),
       videoStreamRepository =
           videoStreamRepository ?? PreviewVideoStreamRepository(),
       monetizationRepository =
           monetizationRepository ?? PreviewMonetizationRepository(),
       _clock = clock ?? DateTime.now,
       _hasCompletedOnboarding = initialOnboardingComplete {
    // Account-specific watch history and watchlist remain empty in Guest Mode.
    _watchHistory = <WatchProgressModel>[];
    _notifications = _seedNotifications();
  }

  static const String _keyLanguage = 'rg_language_code';
  static const String _keyOnboardingDone = 'rg_onboarding_done';
  static const String _keyWatchlist = 'rg_watchlist_ids';
  static const String _keyWatchHistory = 'rg_watch_history';
  static const String _keyRecentSearches = 'rg_recent_searches';
  static const String _keyAutoPlay = 'rg_setting_autoplay';
  static const String _keyQuality = 'rg_setting_quality';
  static const String _keyWifiOnly = 'rg_setting_wifi_only';
  static const String _keyReadNotifications = 'rg_read_notifications';
  static const String _keyUserJson = 'rg_user_profile';
  static const String _keyTicketsJson = 'rg_support_tickets';
  static const String _keyFavGenres = 'rg_favourite_genres';
  static const String _keyLikedSeries = 'rg_liked_series';
  static const String _keyFollowedCreators = 'rg_followed_creators';
  static const String _keyPrefsJson = 'rg_extended_prefs';

  final CatalogRepository repository;
  final KeyValueStorage _storage;
  final AuthRepository authRepository;
  final VideoStreamRepository videoStreamRepository;
  final MonetizationRepository monetizationRepository;
  final DateTime Function() _clock;

  bool _isHydrated = false;
  bool _hasCompletedOnboarding;
  bool _isGuestSession = false;
  String _languageCode = 'en';
  String? _selectedGenreId;
  UserProfileModel _userProfile = UserProfileModel.guest;
  Set<String> _watchlistSeriesIds = <String>{};
  Set<String> _favouriteGenreIds = <String>{
    'genre_mafia',
    'genre_romance',
    'genre_thriller',
  };
  Set<String> _likedSeriesIds = <String>{};
  Set<String> _followedCreatorIds = <String>{};
  late List<WatchProgressModel> _watchHistory;
  List<String> _recentSearches = <String>[];
  PlaybackSettingsModel _playbackSettings = const PlaybackSettingsModel();
  late List<NotificationItemModel> _notifications;
  final List<SupportTicketModel> _supportTickets = <SupportTicketModel>[];
  final List<PaymentTransactionModel> _transactions =
      <PaymentTransactionModel>[];
  MembershipSubscriptionModel _membership =
      MembershipSubscriptionModel.inactive;
  final List<SeriesPassModel> _seriesPasses = <SeriesPassModel>[];
  final Set<String> _unlockedEpisodeIds = <String>{};
  final Set<String> _processedAdVerificationIds = <String>{};
  DailyAdQuotaState _dailyAdQuota = const DailyAdQuotaState();

  // Getters
  bool get isHydrated => _isHydrated;
  bool get hasCompletedOnboarding => _hasCompletedOnboarding;
  bool get isGuest => _userProfile.isGuest;
  bool get isAuthenticated => !_userProfile.isGuest;
  bool get isGuestSession => _isGuestSession && _userProfile.isGuest;
  DateTime get currentTime => _clock();
  String get languageCode => _languageCode;
  String? get selectedGenreId => _selectedGenreId;
  UserProfileModel get userProfile => _userProfile;
  Set<String> get watchlistSeriesIds =>
      isGuest ? const <String>{} : Set.unmodifiable(_watchlistSeriesIds);
  Set<String> get favouriteGenreIds => Set.unmodifiable(_favouriteGenreIds);
  Set<String> get likedSeriesIds => Set.unmodifiable(_likedSeriesIds);
  Set<String> get followedCreatorIds => Set.unmodifiable(_followedCreatorIds);
  List<WatchProgressModel> get watchHistory =>
      isGuest ? const <WatchProgressModel>[] : List.unmodifiable(_watchHistory);
  List<String> get recentSearches => List.unmodifiable(_recentSearches);
  PlaybackSettingsModel get playbackSettings => _playbackSettings;
  List<NotificationItemModel> get notifications =>
      List.unmodifiable(_notifications);
  int get unreadNotificationCount =>
      _notifications.where((n) => !n.isRead).length;
  List<SupportTicketModel> get supportTickets =>
      List.unmodifiable(_supportTickets);
  List<PaymentTransactionModel> get transactions =>
      isGuest ? const <PaymentTransactionModel>[] : List.unmodifiable(_transactions);
  MembershipSubscriptionModel get membership =>
      isGuest ? MembershipSubscriptionModel.inactive : _membership;
  bool get hasActiveMembership =>
      isAuthenticated && _membership.isActiveAt(_clock());
  bool get isAdFreeUser =>
      hasActiveMembership && _membership.benefits.adFree;
  List<SeriesPassModel> get seriesPasses =>
      isGuest ? const <SeriesPassModel>[] : List.unmodifiable(_seriesPasses);
  Set<String> get unlockedEpisodeIds =>
      isGuest ? const <String>{} : Set.unmodifiable(_unlockedEpisodeIds);

  int get remainingAdUnlocksToday {
    if (isGuest) return 0;
    return IstQuotaCalculator.remainingDailyUnlocks(
      now: _clock(),
      lastQuotaDateIst: _dailyAdQuota.lastQuotaDateIst,
      unlocksUsedOnRecordedDate: _dailyAdQuota.unlocksUsed,
      maxDailyQuota: _dailyAdQuota.maxDailyQuota,
    );
  }

  SeriesPassModel? activeSeriesPassFor(String seriesId) {
    if (isGuest) return null;
    final now = _clock();
    SeriesPassModel? latestActive;
    for (final pass in _seriesPasses) {
      if (pass.seriesId == seriesId && pass.isActiveAt(now)) {
        if (latestActive == null ||
            pass.expiresAt.isAfter(latestActive.expiresAt)) {
          latestActive = pass;
        }
      }
    }
    return latestActive;
  }

  bool hasActiveSeriesPass(String seriesId) =>
      activeSeriesPassFor(seriesId) != null;

  /// Hydrates persisted preferences and any real non-guest session.
  /// Never restores a fake auth session or exposes account history/watchlist to guests.
  Future<void> hydrate() async {
    if (_isHydrated) return;

    final savedLang = await _storage.getString(_keyLanguage);
    if (savedLang != null && AppConstants.supportedLanguages.contains(savedLang)) {
      _languageCode = savedLang;
    }

    final savedSearches = await _storage.getStringList(_keyRecentSearches);
    if (savedSearches != null) {
      _recentSearches = List<String>.from(savedSearches);
    }

    final autoPlay = await _storage.getBool(_keyAutoPlay);
    final quality = await _storage.getString(_keyQuality);
    final wifiOnly = await _storage.getBool(_keyWifiOnly);
    _playbackSettings = _playbackSettings.copyWith(
      autoPlayNextEpisode: autoPlay,
      preferredQuality: quality,
      wifiOnlyStreaming: wifiOnly,
    );

    final prefsRaw = await _storage.getString(_keyPrefsJson);
    if (prefsRaw != null && prefsRaw.isNotEmpty) {
      try {
        final p = jsonDecode(prefsRaw) as Map<String, dynamic>;
        _playbackSettings = _playbackSettings.copyWith(
          amoledHighContrast: p['amoledHighContrast'] as bool?,
          notifyNewEpisodes: p['notifyNewEpisodes'] as bool?,
          notifyMembership: p['notifyMembership'] as bool?,
          notifyPromotions: p['notifyPromotions'] as bool?,
          saveWatchHistory: p['saveWatchHistory'] as bool?,
          personalizedRecommendations:
              p['personalizedRecommendations'] as bool?,
        );
      } catch (_) {}
    }

    final savedFavs = await _storage.getStringList(_keyFavGenres);
    if (savedFavs != null) {
      _favouriteGenreIds = savedFavs.toSet();
    }

    final savedLikes = await _storage.getStringList(_keyLikedSeries);
    if (savedLikes != null) {
      _likedSeriesIds = savedLikes.toSet();
    }

    final savedFollows = await _storage.getStringList(_keyFollowedCreators);
    if (savedFollows != null) {
      _followedCreatorIds = savedFollows.toSet();
    }

    final readIds = (await _storage.getStringList(_keyReadNotifications)) ??
        const <String>[];
    if (readIds.isNotEmpty) {
      final readSet = readIds.toSet();
      _notifications = _notifications
          .map((n) => readSet.contains(n.id) ? n.copyWith(isRead: true) : n)
          .toList();
    }

    final userRaw = await _storage.getString(_keyUserJson);
    if (userRaw != null && userRaw.isNotEmpty) {
      try {
        final map = jsonDecode(userRaw) as Map<String, dynamic>;
        final restoredGuestFlag = (map['isGuest'] as bool?) ?? true;
        if (!restoredGuestFlag) {
          _userProfile = UserProfileModel(
            id: map['id'] as String,
            fullName: map['fullName'] as String,
            email: map['email'] as String,
            phoneNumber: map['phoneNumber'] as String?,
            avatarIndex: (map['avatarIndex'] as num?)?.toInt() ?? 0,
            isGuest: false,
          );
          _isGuestSession = false;
        } else {
          // Discard any stale guest blob; guests never persist a fake session.
          await _storage.remove(_keyUserJson);
        }
      } catch (_) {
        _userProfile = UserProfileModel.guest;
        await _storage.remove(_keyUserJson);
      }
    }

    if (isAuthenticated) {
      final onboarding = await _storage.getBool(_keyOnboardingDone);
      if (onboarding != null) {
        _hasCompletedOnboarding = onboarding;
      }
      await _loadAuthenticatedAccountData();
    } else {
      _watchlistSeriesIds.clear();
      _watchHistory = <WatchProgressModel>[];
    }

    final ticketsRaw = await _storage.getString(_keyTicketsJson);
    if (ticketsRaw != null && ticketsRaw.isNotEmpty) {
      try {
        final list = jsonDecode(ticketsRaw) as List<dynamic>;
        _supportTickets
          ..clear()
          ..addAll(
            list.map((raw) {
              final map = raw as Map<String, dynamic>;
              return SupportTicketModel(
                id: map['id'] as String,
                category: map['category'] as String,
                subject: map['subject'] as String,
                description: map['description'] as String,
                status: map['status'] as String,
                createdAt:
                    DateTime.tryParse(map['createdAt'] as String? ?? '') ??
                    DateTime.now(),
              );
            }),
          );
      } catch (_) {
        // Ignore malformed local ticket cache.
      }
    }

    _isHydrated = true;
    notifyListeners();
  }

  Future<void> _loadAuthenticatedAccountData() async {
    final savedWatchlist = await _storage.getStringList(_keyWatchlist);
    if (savedWatchlist != null) {
      _watchlistSeriesIds = savedWatchlist.toSet();
    } else if (_watchlistSeriesIds.isEmpty) {
      _watchlistSeriesIds = <String>{'series_hyderabad_heir'};
    }

    final historyRaw = await _storage.getString(_keyWatchHistory);
    if (historyRaw != null) {
      if (historyRaw.isEmpty) {
        _watchHistory = <WatchProgressModel>[];
      } else {
        try {
          final decoded = jsonDecode(historyRaw) as List<dynamic>;
          _watchHistory = decoded
              .map(
                (item) =>
                    WatchProgressModel.fromJson(item as Map<String, dynamic>),
              )
              .toList();
        } catch (_) {
          _watchHistory = List<WatchProgressModel>.from(
            repository.getContinueWatching(),
          );
        }
      }
    } else if (_watchHistory.isEmpty) {
      _watchHistory = List<WatchProgressModel>.from(
        repository.getContinueWatching(),
      );
    }
  }

  void _clearMonetizationState() {
    _membership = MembershipSubscriptionModel.inactive;
    _seriesPasses.clear();
    _unlockedEpisodeIds.clear();
    _processedAdVerificationIds.clear();
    _transactions.clear();
    _dailyAdQuota = const DailyAdQuotaState();
  }

  /// Starts a session-only Guest Mode experience without creating a fake account.
  void enterGuestMode() {
    _userProfile = UserProfileModel.guest;
    _isGuestSession = true;
    _hasCompletedOnboarding = true;
    _watchlistSeriesIds.clear();
    _watchHistory = <WatchProgressModel>[];
    _clearMonetizationState();
    _storage.remove(_keyUserJson);
    notifyListeners();
  }

  void completeOnboarding() {
    if (isGuest) {
      enterGuestMode();
      return;
    }
    if (_hasCompletedOnboarding) return;
    _hasCompletedOnboarding = true;
    _storage.setBool(_keyOnboardingDone, true);
    notifyListeners();
  }

  void setLanguage(String code) {
    if (!AppConstants.supportedLanguages.contains(code) ||
        _languageCode == code) {
      return;
    }
    _languageCode = code;
    _storage.setString(_keyLanguage, code);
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

  bool isInWatchlist(String seriesId) =>
      !isGuest && _watchlistSeriesIds.contains(seriesId);

  /// Toggles Watchlist membership for authenticated users; returns false for guests.
  bool toggleWatchlist(String seriesId) {
    if (isGuest) return false;
    if (!_watchlistSeriesIds.add(seriesId)) {
      _watchlistSeriesIds.remove(seriesId);
    }
    _storage.setStringList(_keyWatchlist, _watchlistSeriesIds.toList());
    notifyListeners();
    return true;
  }

  WatchProgressModel? latestProgressForSeries(String seriesId) {
    if (isGuest) return null;
    for (final entry in _watchHistory) {
      if (entry.seriesId == seriesId) return entry;
    }
    return null;
  }

  /// Updates Continue Watching & Watch History for signed-in users only.
  void recordWatchProgress({
    required String seriesId,
    required int episodeNumber,
    required int progressSeconds,
    required int durationSeconds,
  }) {
    if (isGuest || !_playbackSettings.saveWatchHistory) return;
    _watchHistory.removeWhere((item) => item.seriesId == seriesId);
    _watchHistory.insert(
      0,
      WatchProgressModel(
        seriesId: seriesId,
        episodeNumber: episodeNumber,
        progressSeconds: progressSeconds,
        durationSeconds: durationSeconds,
        watchedAt: DateTime.now(),
      ),
    );
    _persistWatchHistory();
    notifyListeners();
  }

  void removeWatchHistoryItem(String seriesId) {
    if (isGuest) return;
    _watchHistory.removeWhere((item) => item.seriesId == seriesId);
    _persistWatchHistory();
    notifyListeners();
  }

  void clearWatchHistory() {
    if (isGuest) return;
    _watchHistory.clear();
    _persistWatchHistory();
    notifyListeners();
  }

  void _persistWatchHistory() {
    final encoded = jsonEncode(_watchHistory.map((e) => e.toJson()).toList());
    _storage.setString(_keyWatchHistory, encoded);
  }

  /// Searches across English, Telugu, and Hindi titles, descriptions, and genres.
  List<SeriesModel> searchSeries({
    String query = '',
    String? genreId,
    String? languageFilter,
    SeriesSortOption sortBy = SeriesSortOption.popular,
  }) {
    final normalizedQuery = query.trim().toLowerCase();
    final results = repository.getAllSeries().where((series) {
      if (genreId != null && series.genreId != genreId) return false;
      if (languageFilter != null && series.languageCode != languageFilter) {
        return false;
      }
      if (normalizedQuery.isEmpty) return true;

      return series.title.toLowerCase().contains(normalizedQuery) ||
          series.titleTe.toLowerCase().contains(normalizedQuery) ||
          series.titleHi.toLowerCase().contains(normalizedQuery) ||
          series.genreName.toLowerCase().contains(normalizedQuery) ||
          series.description.toLowerCase().contains(normalizedQuery);
    }).toList();

    switch (sortBy) {
      case SeriesSortOption.popular:
        results.sort((a, b) {
          if (a.isPopular != b.isPopular) return a.isPopular ? -1 : 1;
          return b.rating.compareTo(a.rating);
        });
      case SeriesSortOption.trending:
        results.sort((a, b) {
          if (a.isTrending != b.isTrending) return a.isTrending ? -1 : 1;
          return b.totalEpisodes.compareTo(a.totalEpisodes);
        });
      case SeriesSortOption.recentlyAdded:
        results.sort((a, b) => b.releaseDate.compareTo(a.releaseDate));
      case SeriesSortOption.highestRated:
        results.sort((a, b) => b.rating.compareTo(a.rating));
    }

    return results;
  }

  void addRecentSearch(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    _recentSearches.removeWhere(
      (item) => item.toLowerCase() == trimmed.toLowerCase(),
    );
    _recentSearches.insert(0, trimmed);
    if (_recentSearches.length > 8) {
      _recentSearches = _recentSearches.sublist(0, 8);
    }
    _storage.setStringList(_keyRecentSearches, _recentSearches);
    notifyListeners();
  }

  void clearRecentSearches() {
    _recentSearches.clear();
    _storage.remove(_keyRecentSearches);
    notifyListeners();
  }

  void updatePlaybackSettings(PlaybackSettingsModel updated) {
    _playbackSettings = updated;
    _storage.setBool(_keyAutoPlay, updated.autoPlayNextEpisode);
    _storage.setString(_keyQuality, updated.preferredQuality);
    _storage.setBool(_keyWifiOnly, updated.wifiOnlyStreaming);
    _storage.setString(
      _keyPrefsJson,
      jsonEncode(<String, dynamic>{
        'amoledHighContrast': updated.amoledHighContrast,
        'notifyNewEpisodes': updated.notifyNewEpisodes,
        'notifyMembership': updated.notifyMembership,
        'notifyPromotions': updated.notifyPromotions,
        'saveWatchHistory': updated.saveWatchHistory,
        'personalizedRecommendations': updated.personalizedRecommendations,
      }),
    );
    notifyListeners();
  }

  bool isFavouriteGenre(String genreId) => _favouriteGenreIds.contains(genreId);

  void toggleFavouriteGenre(String genreId) {
    if (!_favouriteGenreIds.add(genreId)) {
      _favouriteGenreIds.remove(genreId);
    }
    _storage.setStringList(_keyFavGenres, _favouriteGenreIds.toList());
    notifyListeners();
  }

  bool isSeriesLiked(String seriesId) => _likedSeriesIds.contains(seriesId);

  void toggleLikeSeries(String seriesId) {
    if (!_likedSeriesIds.add(seriesId)) {
      _likedSeriesIds.remove(seriesId);
    }
    _storage.setStringList(_keyLikedSeries, _likedSeriesIds.toList());
    notifyListeners();
  }

  int displayLikesCount(SeriesModel series) {
    return series.likesCount + (_likedSeriesIds.contains(series.id) ? 1 : 0);
  }

  bool isFollowingCreator(String creatorId) =>
      _followedCreatorIds.contains(creatorId);

  void toggleFollowCreator(String creatorId) {
    if (!_followedCreatorIds.add(creatorId)) {
      _followedCreatorIds.remove(creatorId);
    }
    _storage.setStringList(
      _keyFollowedCreators,
      _followedCreatorIds.toList(),
    );
    notifyListeners();
  }

  void updateUserProfile({
    required String fullName,
    String? phoneNumber,
    int? avatarIndex,
  }) {
    if (isGuest) return;
    _setUserProfile(
      _userProfile.copyWith(
        fullName: fullName.trim(),
        phoneNumber: phoneNumber?.trim(),
        avatarIndex: avatarIndex,
      ),
    );
  }

  Future<void> signInPreview({
    required String email,
    required String password,
  }) async {
    final profile = await authRepository.signIn(
      email: email,
      password: password,
    );
    _isGuestSession = false;
    _hasCompletedOnboarding = true;
    await _storage.setBool(_keyOnboardingDone, true);
    await _loadAuthenticatedAccountData();
    _setUserProfile(profile);
  }

  Future<void> registerPreview({
    required String fullName,
    required String email,
    required String phoneNumber,
    required String password,
  }) async {
    final profile = await authRepository.register(
      fullName: fullName,
      email: email,
      phoneNumber: phoneNumber,
      password: password,
    );
    _isGuestSession = false;
    _hasCompletedOnboarding = true;
    await _storage.setBool(_keyOnboardingDone, true);
    await _loadAuthenticatedAccountData();
    _setUserProfile(profile);
  }

  Future<void> signOut() async {
    await authRepository.signOut();
    _userProfile = UserProfileModel.guest;
    _isGuestSession = true;
    _watchlistSeriesIds.clear();
    _watchHistory = <WatchProgressModel>[];
    _clearMonetizationState();
    await _storage.remove(_keyUserJson);
    notifyListeners();
  }

  void _setUserProfile(UserProfileModel profile) {
    _userProfile = profile;
    if (profile.isGuest) {
      _storage.remove(_keyUserJson);
    } else {
      _storage.setString(
        _keyUserJson,
        jsonEncode(<String, dynamic>{
          'id': profile.id,
          'fullName': profile.fullName,
          'email': profile.email,
          'phoneNumber': profile.phoneNumber,
          'avatarIndex': profile.avatarIndex,
          'isGuest': false,
        }),
      );
    }
    notifyListeners();
  }

  void markNotificationRead(String notificationId) {
    _notifications = _notifications
        .map((n) => n.id == notificationId ? n.copyWith(isRead: true) : n)
        .toList();
    _persistReadNotifications();
    notifyListeners();
  }

  void markAllNotificationsRead() {
    _notifications = _notifications
        .map((n) => n.copyWith(isRead: true))
        .toList();
    _persistReadNotifications();
    notifyListeners();
  }

  void _persistReadNotifications() {
    final readIds = _notifications
        .where((n) => n.isRead)
        .map((n) => n.id)
        .toList();
    _storage.setStringList(_keyReadNotifications, readIds);
  }

  void submitSupportTicket({
    required String category,
    required String subject,
    required String description,
  }) {
    final ticket = SupportTicketModel(
      id: 'TKT-${DateTime.now().millisecondsSinceEpoch % 100000}',
      category: category,
      subject: subject.trim(),
      description: description.trim(),
      status: 'open',
      createdAt: DateTime.now(),
    );
    _supportTickets.insert(0, ticket);
    _storage.setString(
      _keyTicketsJson,
      jsonEncode(
        _supportTickets
            .map(
              (t) => <String, dynamic>{
                'id': t.id,
                'category': t.category,
                'subject': t.subject,
                'description': t.description,
                'status': t.status,
                'createdAt': t.createdAt.toIso8601String(),
              },
            )
            .toList(),
      ),
    );
    notifyListeners();
  }

  /// Applies a server-verified 24-hour ₹2 series pass without affecting membership.
  void applyServerVerifiedSeriesPass(
    SeriesPassModel pass, {
    PaymentTransactionModel? transaction,
  }) {
    if (isGuest) {
      throw StateError('Authentication required to hold a series pass.');
    }
    if (repository.findSeriesById(pass.seriesId) == null) {
      throw StateError('Unknown seriesId: ${pass.seriesId}');
    }
    if (pass.expiresAt.toUtc().difference(pass.purchasedAt.toUtc()) !=
        AppConstants.seriesPassDuration) {
      throw StateError('₹2 series pass must grant access for exact 24 hours.');
    }
    if (_seriesPasses.any((p) => p.transactionId == pass.transactionId)) {
      throw StateError(
        'Duplicate transaction_id ${pass.transactionId} cannot unlock another pass.',
      );
    }
    _seriesPasses.add(pass);
    if (transaction != null) {
      _transactions.insert(0, transaction);
    }
    notifyListeners();
  }

  /// Updates an existing ₹2 pass status from backend sync (refund / revoke / expire).
  void updateServerSeriesPassStatus({
    required String transactionId,
    required SeriesPassStatus status,
    DateTime? revokedAt,
  }) {
    final index = _seriesPasses.indexWhere(
      (p) => p.transactionId == transactionId,
    );
    if (index == -1) return;
    _seriesPasses[index] = _seriesPasses[index].copyWith(
      status: status,
      revokedAt: revokedAt ?? (status == SeriesPassStatus.active ? null : _clock()),
    );
    notifyListeners();
  }

  /// Applies a server-verified subscription state (active, cancelled, expired, refunded).
  void applyServerVerifiedMembership(
    MembershipSubscriptionModel subscription, {
    PaymentTransactionModel? transaction,
  }) {
    if (isGuest) {
      throw StateError('Authentication required to hold membership.');
    }
    _membership = subscription;
    if (transaction != null) {
      _transactions.insert(0, transaction);
    }
    notifyListeners();
  }

  /// Applies one server-verified rewarded-ad episode unlock enforcing 10/day IST
  /// limit, non-free validation, and duplicate adVerificationId rejection.
  void applyServerVerifiedRewardedAdUnlock({
    required SeriesModel series,
    required EpisodeModel episode,
    required String adVerificationId,
  }) {
    if (isGuest) {
      throw StateError('Authentication required to unlock via rewarded ads.');
    }
    final cleanId = adVerificationId.trim();
    if (cleanId.isEmpty) {
      throw ArgumentError('adVerificationId is required.');
    }
    if (series.isPremiumOnly ||
        episode.accessRule == EpisodeAccessRule.premiumOnly) {
      throw StateError('Premium-only episodes require membership.');
    }
    if (episode.isFree || episode.episodeNumber <= series.freeEpisodesCount) {
      throw StateError(
        'Free episodes are already unlocked and must not consume ad quota.',
      );
    }
    if (_processedAdVerificationIds.contains(cleanId)) {
      throw StateError('Duplicate ad verification ID: $cleanId');
    }
    if (_unlockedEpisodeIds.contains(episode.id)) {
      throw StateError('Episode ${episode.episodeNumber} is already unlocked.');
    }

    final now = _clock();
    final todayKey = IstQuotaCalculator.istDateKey(now);
    final remaining = IstQuotaCalculator.remainingDailyUnlocks(
      now: now,
      lastQuotaDateIst: _dailyAdQuota.lastQuotaDateIst,
      unlocksUsedOnRecordedDate: _dailyAdQuota.unlocksUsed,
      maxDailyQuota: _dailyAdQuota.maxDailyQuota,
    );
    if (remaining <= 0) {
      throw StateError(
        'Daily rewarded-ad limit (${AppConstants.maxRewardedAdsPerDay}/day IST) reached.',
      );
    }

    final nextUsed =
        _dailyAdQuota.lastQuotaDateIst == todayKey
            ? _dailyAdQuota.unlocksUsed + 1
            : 1;
    _dailyAdQuota = DailyAdQuotaState(
      lastQuotaDateIst: todayKey,
      unlocksUsed: nextUsed,
      maxDailyQuota: AppConstants.maxRewardedAdsPerDay,
    );
    _processedAdVerificationIds.add(cleanId);
    _unlockedEpisodeIds.add(episode.id);
    notifyListeners();
  }

  /// Sends a Play Billing ₹2 series purchase token to the backend verification contract.
  Future<ServerPurchaseVerificationResult> requestSeriesPassPurchase({
    required SeriesModel series,
    required String purchaseToken,
    required String providerTransactionId,
  }) async {
    if (isGuest) {
      return const ServerPurchaseVerificationResult(
        isVerified: false,
        isTestEnvironment: true,
        message: 'Login required before purchasing a ₹2 series pass.',
      );
    }
    final result = await monetizationRepository.verifySeriesPassPurchase(
      PlayBillingPurchaseTokenRequest(
        productId: AppConstants.seriesPassProductId,
        purchaseToken: purchaseToken,
        providerTransactionId: providerTransactionId,
        purchaseType: BillingPurchaseType.oneTimeSeriesPass,
        seriesId: series.id,
        userConsentAccepted: true,
      ),
    );
    if (result.isVerified && result.verifiedSeriesPass != null) {
      applyServerVerifiedSeriesPass(
        result.verifiedSeriesPass!,
        transaction: result.transaction,
      );
    }
    return result;
  }

  /// Sends a ₹699/mo subscription token only with explicit opt-in user consent.
  Future<ServerPurchaseVerificationResult> requestMembershipPurchase({
    required bool userConsentAccepted,
    required String purchaseToken,
    required String providerTransactionId,
  }) async {
    if (isGuest) {
      return const ServerPurchaseVerificationResult(
        isVerified: false,
        isTestEnvironment: true,
        message: 'Login required before subscribing to Premium Membership.',
      );
    }
    if (!userConsentAccepted) {
      return const ServerPurchaseVerificationResult(
        isVerified: false,
        isTestEnvironment: true,
        message: 'Explicit recurring billing consent is required.',
      );
    }
    final result = await monetizationRepository.verifyMembershipPurchase(
      PlayBillingPurchaseTokenRequest(
        productId: AppConstants.monthlyMembershipProductId,
        purchaseToken: purchaseToken,
        providerTransactionId: providerTransactionId,
        purchaseType: BillingPurchaseType.monthlyMembership,
        userConsentAccepted: true,
      ),
    );
    if (result.isVerified && result.verifiedMembership != null) {
      applyServerVerifiedMembership(
        result.verifiedMembership!,
        transaction: result.transaction,
      );
    }
    return result;
  }

  /// Submits a rewarded-ad claim for SSV verification without granting client-only unlocks.
  Future<RewardedAdVerificationResult> requestRewardedAdUnlock({
    required SeriesModel series,
    required EpisodeModel episode,
    required String adVerificationId,
  }) async {
    if (isGuest) {
      return const RewardedAdVerificationResult(
        isVerified: false,
        remainingQuotaToday: 0,
        message: 'Login required to claim rewarded-ad unlocks.',
      );
    }
    final result = await monetizationRepository.verifyRewardedAdCompletion(
      RewardedAdClaimRequest(
        seriesId: series.id,
        episodeId: episode.id,
        adVerificationId: adVerificationId,
      ),
    );
    if (result.isVerified && result.unlockedEpisodeId == episode.id) {
      applyServerVerifiedRewardedAdUnlock(
        series: series,
        episode: episode,
        adVerificationId: adVerificationId,
      );
    }
    return result;
  }

  EpisodeEntitlementStatus evaluateEpisodeEntitlement(
    SeriesModel series,
    EpisodeModel episode,
  ) {
    return EntitlementEvaluator.evaluate(
      series: series,
      episode: episode,
      unlockedEpisodeIds: unlockedEpisodeIds,
      purchasedSeriesIds: const <String>{},
      hasActiveMembership: hasActiveMembership,
      isGuest: isGuest,
      now: _clock(),
      activeSeriesPass: activeSeriesPassFor(series.id),
      membership: isGuest ? MembershipSubscriptionModel.inactive : _membership,
    );
  }

  List<SeriesModel> get filteredSeries {
    final all = repository.getAllSeries();
    if (_selectedGenreId == null) return all;
    return all.where((s) => s.genreId == _selectedGenreId).toList();
  }

  List<SeriesModel> get watchlistSeries {
    if (isGuest) return const <SeriesModel>[];
    return repository
        .getAllSeries()
        .where((s) => _watchlistSeriesIds.contains(s.id))
        .toList();
  }

  List<SeriesModel> get personalizedRecommendations {
    final all = repository.getAllSeries();
    if (!_playbackSettings.personalizedRecommendations ||
        _favouriteGenreIds.isEmpty) {
      return all.where((s) => s.isRecommended).toList();
    }
    final matching = all
        .where((s) => _favouriteGenreIds.contains(s.genreId))
        .toList();
    final rest = all
        .where((s) => !_favouriteGenreIds.contains(s.genreId) && s.isRecommended)
        .toList();
    return <SeriesModel>[...matching, ...rest];
  }

  static List<NotificationItemModel> _seedNotifications() {
    return <NotificationItemModel>[
      NotificationItemModel(
        id: 'notif_welcome',
        title: 'Welcome to ReelGatha',
        body:
            'First 6 episodes of every short-drama series are free to watch.',
        type: 'system',
        createdAt: DateTime(2026, 12, 28, 10, 0),
      ),
      NotificationItemModel(
        id: 'notif_new_ep',
        title: 'New Finale Episodes Added',
        body:
            'The Secret Heir of Jubilee Hills now features all 38 short episodes.',
        type: 'new_episode',
        seriesId: 'series_hyderabad_heir',
        createdAt: DateTime(2026, 12, 28, 18, 30),
      ),
      NotificationItemModel(
        id: 'notif_membership',
        title: 'Optional ₹699/mo Premium Plan Info',
        body:
            'Enjoy ad-free streaming when Play Billing connects in Phase 5. Cancel anytime.',
        type: 'membership',
        createdAt: DateTime(2026, 12, 29, 6, 45),
      ),
      NotificationItemModel(
        id: 'notif_promo',
        title: '₹2 Series Pass • 24-Hour Full Access',
        body:
            'Unlock all episodes of any selected series for 24 hours with a single ₹2 pass—no recurring charges.',
        type: 'promo',
        seriesId: 'series_monsoon_contract',
        createdAt: DateTime(2026, 12, 29, 7, 30),
      ),
      NotificationItemModel(
        id: 'notif_thriller',
        title: 'Trending in Thriller',
        body: 'Platform 9 After Midnight climbed to #2 on ReelGatha India.',
        type: 'new_episode',
        seriesId: 'series_midnight_platform',
        createdAt: DateTime(2026, 12, 29, 8, 15),
      ),
    ];
  }
}
