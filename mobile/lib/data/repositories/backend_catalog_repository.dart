import 'package:reelgatha/core/network/backend_api_client.dart';
import 'package:reelgatha/data/models/backend_models.dart';
import 'package:reelgatha/data/models/episode_model.dart';
import 'package:reelgatha/data/models/genre_model.dart';
import 'package:reelgatha/data/models/series_model.dart';
import 'package:reelgatha/data/models/watch_progress_model.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';
import 'package:reelgatha/data/repositories/service_contracts.dart';
import 'package:reelgatha/domain/monetization/entitlement_evaluator.dart';

class BackendCatalogRepository implements CatalogRepository {
  BackendCatalogRepository({
    required this.apiClient,
    CatalogRepository? fallbackRepository,
  }) : _fallback = fallbackRepository ?? SampleCatalogRepository();

  final BackendApiClient apiClient;
  final CatalogRepository _fallback;

  List<GenreModel>? _remoteGenres;
  List<SeriesModel>? _remoteSeries;
  List<WatchProgressModel>? _remoteContinueWatching;
  final Map<String, BackendSeriesExtras> _seriesExtras =
      <String, BackendSeriesExtras>{};
  bool _backendReachable = false;

  bool get isBackendReachable => _backendReachable;
  BackendSeriesExtras? extrasForSeries(String seriesId) =>
      _seriesExtras[seriesId];

  Future<bool> refreshBootstrap() async {
    try {
      final data = await apiClient.fetchBootstrap();
      final genresJson = (data['genres'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map<String, dynamic>>();
      final seriesJson = (data['allSeries'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map<String, dynamic>>();
      final continueJson =
          (data['continueWatching'] as List<dynamic>? ?? <dynamic>[])
              .whereType<Map<String, dynamic>>();

      _remoteGenres = genresJson.map(BackendDtoMapper.genreFromJson).toList();
      _remoteSeries = seriesJson.map(BackendDtoMapper.seriesFromJson).toList();
      _remoteContinueWatching = continueJson
          .map(
            (w) => WatchProgressModel(
              seriesId: (w['seriesId'] ?? '').toString(),
              episodeNumber: (w['episodeNumber'] as num?)?.toInt() ?? 1,
              progressSeconds: (w['progressSeconds'] as num?)?.toInt() ?? 0,
              durationSeconds: (w['durationSeconds'] as num?)?.toInt() ?? 90,
            ),
          )
          .toList();
      _backendReachable = true;
      return true;
    } catch (_) {
      _backendReachable = false;
      return false;
    }
  }

  @override
  List<GenreModel> getGenres() => _remoteGenres ?? _fallback.getGenres();

  @override
  List<SeriesModel> getAllSeries() => _remoteSeries ?? _fallback.getAllSeries();

  @override
  SeriesModel? findSeriesById(String seriesId) {
    final list = getAllSeries();
    for (final s in list) {
      if (s.id == seriesId) return s;
    }
    return _fallback.findSeriesById(seriesId);
  }

  @override
  List<WatchProgressModel> getContinueWatching() =>
      _remoteContinueWatching ?? _fallback.getContinueWatching();

  @override
  Future<PaginatedEpisodesResult> fetchEpisodesPage({
    required String seriesId,
    required int page,
    int pageSize = 15,
  }) async {
    try {
      final res = await apiClient.fetchSeriesDetail(
        seriesId,
        page: page,
        limit: pageSize,
      );
      final seriesMap = res['series'] as Map<String, dynamic>?;
      final seasonsRaw = (res['seasons'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map<String, dynamic>>();
      final castRaw =
          (seriesMap?['castInfo'] as List<dynamic>? ?? <dynamic>[])
              .whereType<Map<String, dynamic>>();
      _seriesExtras[seriesId] = BackendSeriesExtras(
        seasons: seasonsRaw.map(SeasonModel.fromJson).toList(),
        castInfo: castRaw.map(CastMemberModel.fromJson).toList(),
      );

      final episodes = (res['episodes'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .map(BackendDtoMapper.episodeFromJson)
          .toList();
      final pagination = res['pagination'] as Map<String, dynamic>? ?? <String, dynamic>{};

      return PaginatedEpisodesResult(
        items: episodes,
        page: (pagination['page'] as num?)?.toInt() ?? page,
        pageSize: (pagination['limit'] as num?)?.toInt() ?? pageSize,
        totalItems: (pagination['total'] as num?)?.toInt() ?? episodes.length,
        hasMore: pagination['hasMore'] == true,
      );
    } catch (_) {
      return _fallback.fetchEpisodesPage(
        seriesId: seriesId,
        page: page,
        pageSize: pageSize,
      );
    }
  }
}

class BackendVideoStreamRepository implements VideoStreamRepository {
  BackendVideoStreamRepository({
    required this.apiClient,
    VideoStreamRepository? fallback,
  }) : _fallback = fallback ?? PreviewVideoStreamRepository();

  final BackendApiClient apiClient;
  final VideoStreamRepository _fallback;

  @override
  Future<VideoPlaybackDescriptor> resolvePlayback({
    required SeriesModel series,
    required EpisodeModel episode,
    required bool isGuest,
    required EpisodeEntitlementStatus entitlementStatus,
  }) async {
    try {
      final res = await apiClient.createPlaybackSession(episode.id);
      final streamUrl = res['streamUrl']?.toString();
      final hasMedia = res['hasVideoMedia'] == true && streamUrl != null;

      return VideoPlaybackDescriptor(
        episodeId: episode.id,
        videoAssetId: episode.videoAssetId,
        availableQualities: hasMedia
            ? const <String>['Auto', '1080p', '720p', '480p']
            : const <String>['Preview'],
        isCloudflareLive: hasMedia,
        requiresAuthentication: false,
        accessReason: (res['reason'] ?? 'authorized').toString(),
        signedHlsUrl: streamUrl,
      );
    } on BackendApiException {
      rethrow;
    } catch (_) {
      return _fallback.resolvePlayback(
        series: series,
        episode: episode,
        isGuest: isGuest,
        entitlementStatus: entitlementStatus,
      );
    }
  }
}
