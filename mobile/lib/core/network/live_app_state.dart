import 'package:reelgatha/core/network/backend_api_client.dart';
import 'package:reelgatha/core/storage/key_value_storage.dart';
import 'package:reelgatha/data/models/account_models.dart';
import 'package:reelgatha/data/models/backend_models.dart';
import 'package:reelgatha/data/models/episode_model.dart';
import 'package:reelgatha/data/models/series_model.dart';
import 'package:reelgatha/data/repositories/backend_catalog_repository.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';
import 'package:reelgatha/data/repositories/service_contracts.dart';
import 'package:reelgatha/domain/monetization/entitlement_evaluator.dart';

class LiveReelGathaAppState extends ReelGathaAppState {
  LiveReelGathaAppState({
    required this.apiClient,
    required this.backendCatalog,
    required this.backendVideoStream,
    required this.persistentStorage,
    super.clock,
    super.initialOnboardingComplete = false,
  }) : super(
         repository: backendCatalog,
         storage: persistentStorage,
         videoStreamRepository: backendVideoStream,
       ) {
    apiClient.onTokensChanged = _persistTokens;
  }

  static const String _kAccessTokenKey = 'rg_backend_access_token';
  static const String _kRefreshTokenKey = 'rg_backend_refresh_token';

  final BackendApiClient apiClient;
  final BackendCatalogRepository backendCatalog;
  final BackendVideoStreamRepository backendVideoStream;
  final KeyValueStorage persistentStorage;

  WalletSummaryModel _walletSummary = WalletSummaryModel.empty();
  String _razorpayMode = 'sandbox_local';
  final Set<String> _walletUnlockedEpisodeIds = <String>{};
  String? _lastBackendError;

  WalletSummaryModel get walletSummary => _walletSummary;
  String get razorpayMode => _razorpayMode;
  bool get isBackendOnline => backendCatalog.isBackendReachable;
  String? get lastBackendError => _lastBackendError;

  BackendSeriesExtras? seriesExtras(String seriesId) =>
      backendCatalog.extrasForSeries(seriesId);

  Future<void> _persistTokens(String? access, String? refresh) async {
    if (access != null && access.isNotEmpty) {
      await persistentStorage.setString(_kAccessTokenKey, access);
    } else {
      await persistentStorage.remove(_kAccessTokenKey);
    }
    if (refresh != null && refresh.isNotEmpty) {
      await persistentStorage.setString(_kRefreshTokenKey, refresh);
    } else {
      await persistentStorage.remove(_kRefreshTokenKey);
    }
  }

  @override
  EpisodeEntitlementStatus evaluateEpisodeEntitlement(
    SeriesModel series,
    EpisodeModel episode,
  ) {
    if (_walletUnlockedEpisodeIds.contains(episode.id)) {
      return EpisodeEntitlementStatus.unlockedByAd;
    }
    return super.evaluateEpisodeEntitlement(series, episode);
  }

  @override
  Future<void> hydrate() async {
    final savedAccess = await persistentStorage.getString(_kAccessTokenKey);
    final savedRefresh = await persistentStorage.getString(_kRefreshTokenKey);
    if (savedAccess != null && savedAccess.isNotEmpty) {
      apiClient.setTokens(accessToken: savedAccess, refreshToken: savedRefresh);
    }

    await backendCatalog.refreshBootstrap();
    await super.hydrate();

    if (apiClient.hasTokens && backendCatalog.isBackendReachable) {
      try {
        final me = await apiClient.fetchMe();
        await _applyAuthResponse(me);
      } catch (_) {
        apiClient.clearTokens();
        await super.signOut();
      }
    }
    notifyListeners();
  }

  Future<void> refreshCatalogFromBackend() async {
    await backendCatalog.refreshBootstrap();
    notifyListeners();
  }

  Future<void> _applyAuthResponse(Map<String, dynamic> authPayload) async {
    final accessToken = authPayload['accessToken']?.toString();
    final refreshToken = authPayload['refreshToken']?.toString();
    if (accessToken != null && accessToken.isNotEmpty) {
      apiClient.setTokens(
        accessToken: accessToken,
        refreshToken: refreshToken ?? apiClient.refreshToken,
      );
      await _persistTokens(apiClient.accessToken, apiClient.refreshToken);
    }

    final userMap =
        authPayload['user'] as Map<String, dynamic>? ?? <String, dynamic>{};
    final email = (userMap['email'] ?? '').toString();
    if (email.isNotEmpty) {
      await super.signInPreview(email: email, password: 'backend-verified');
      super.updateUserProfile(
        fullName: (userMap['fullName'] ?? 'ReelGatha Member').toString(),
        phoneNumber: userMap['phoneNumber']?.toString(),
        avatarIndex: (userMap['avatarIndex'] as num?)?.toInt() ?? 0,
      );
      final lang = userMap['preferredLanguage']?.toString();
      if (lang == 'en' || lang == 'te' || lang == 'hi') {
        super.setLanguage(lang!);
      }
    }

    await syncAuthenticatedData();
  }

  Future<void> syncAuthenticatedData() async {
    if (!apiClient.hasTokens || isGuest) return;
    try {
      final results = await Future.wait<Map<String, dynamic>>([
        apiClient.fetchWalletSummary(),
        apiClient.fetchMonetizationSummary(),
        apiClient.fetchWatchlist(),
        apiClient.fetchWatchHistory(),
      ]);

      _walletSummary = WalletSummaryModel.fromJson(results[0]);

      final mon = results[1];
      _razorpayMode = (mon['razorpayMode'] ?? 'sandbox_local').toString();

      final activeMem = mon['activeMembership'] as Map<String, dynamic>?;
      final latestSub = mon['latestSubscription'] as Map<String, dynamic>?;
      if (activeMem != null) {
        final statusStr = (activeMem['status'] ?? 'active').toString();
        final status = switch (statusStr) {
          'cancelled' => MembershipStatus.cancelled,
          'grace_period' => MembershipStatus.gracePeriod,
          _ => MembershipStatus.active,
        };
        super.applyServerVerifiedMembership(
          MembershipSubscriptionModel(
            id: (activeMem['id'] ?? '').toString(),
            planCode:
                (activeMem['planCode'] ?? 'reelgatha_premium_monthly_699')
                    .toString(),
            provider: (activeMem['provider'] ?? 'razorpay').toString(),
            priceInr:
                (((activeMem['pricePaise'] as num?)?.toInt() ?? 69900) ~/ 100),
            status: status,
            currentPeriodStart:
                DateTime.tryParse(
                  (latestSub?['current_period_start'] ?? '').toString(),
                ) ??
                currentTime,
            currentPeriodEnd:
                DateTime.tryParse(
                  (activeMem['currentPeriodEnd'] ?? '').toString(),
                ) ??
                currentTime.add(const Duration(days: 30)),
            autoRenew: activeMem['autoRenew'] == true,
          ),
        );
      } else {
        super.applyServerVerifiedMembership(MembershipSubscriptionModel.inactive);
      }

      final activePasses =
          (mon['activeSeriesPasses'] as List<dynamic>? ?? <dynamic>[])
              .whereType<Map<String, dynamic>>();
      for (final pass in activePasses) {
        final passId = (pass['id'] ?? '').toString();
        final txId = 'backend_synced_$passId';
        if (seriesPasses.any((p) => p.id == passId || p.transactionId == txId)) {
          continue;
        }
        final purchasedAt =
            DateTime.tryParse((pass['purchasedAt'] ?? '').toString()) ??
            currentTime;
        super.applyServerVerifiedSeriesPass(
          SeriesPassModel.fromVerifiedPurchase(
            id: passId,
            seriesId: (pass['seriesId'] ?? '').toString(),
            transactionId: txId,
            verifiedAt: purchasedAt,
          ),
        );
      }

      // Sync Watchlist & History onto parent view state cleanly
      final wlItems = (results[2]['items'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map<String, dynamic>>();
      for (final item in wlItems) {
        final sId = (item['seriesId'] ?? '').toString();
        if (sId.isNotEmpty && !super.isInWatchlist(sId)) {
          super.toggleWatchlist(sId);
        }
      }

      final histItems = (results[3]['items'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .toList();
      for (final item in histItems.reversed) {
        final sId = (item['seriesId'] ?? '').toString();
        if (sId.isNotEmpty) {
          super.recordWatchProgress(
            seriesId: sId,
            episodeNumber: (item['episodeNumber'] as num?)?.toInt() ?? 1,
            progressSeconds: (item['progressSeconds'] as num?)?.toInt() ?? 0,
            durationSeconds: (item['durationSeconds'] as num?)?.toInt() ?? 90,
          );
        }
      }

      _lastBackendError = null;
      notifyListeners();
    } catch (e) {
      _lastBackendError = e.toString();
    }
  }

  @override
  Future<void> signInPreview({
    required String email,
    required String password,
  }) async {
    final res = await apiClient.login(email: email.trim(), password: password);
    await backendCatalog.refreshBootstrap();
    await _applyAuthResponse(res);
  }

  @override
  Future<void> registerPreview({
    required String fullName,
    required String email,
    required String phoneNumber,
    required String password,
  }) async {
    await registerWithReferral(
      fullName: fullName,
      email: email,
      phoneNumber: phoneNumber,
      password: password,
    );
  }

  Future<void> registerWithReferral({
    required String fullName,
    required String email,
    required String phoneNumber,
    required String password,
    String? referralCode,
  }) async {
    final res = await apiClient.register(
      fullName: fullName.trim(),
      email: email.trim(),
      phoneNumber: phoneNumber.trim(),
      password: password,
      preferredLanguage: languageCode,
      referralCode: referralCode,
    );
    await backendCatalog.refreshBootstrap();
    await _applyAuthResponse(res);
  }

  @override
  Future<void> signOut() async {
    apiClient.clearTokens();
    _walletSummary = WalletSummaryModel.empty();
    _walletUnlockedEpisodeIds.clear();
    await super.signOut();
  }

  @override
  bool toggleWatchlist(String seriesId) {
    final added = super.toggleWatchlist(seriesId);
    if (isAuthenticated && apiClient.hasTokens) {
      if (added) {
        apiClient.addToWatchlist(seriesId).catchError((_) => <String, dynamic>{});
      } else {
        apiClient
            .removeFromWatchlist(seriesId)
            .catchError((_) => <String, dynamic>{});
      }
    }
    return added;
  }

  @override
  void recordWatchProgress({
    required String seriesId,
    required int episodeNumber,
    required int progressSeconds,
    required int durationSeconds,
  }) {
    super.recordWatchProgress(
      seriesId: seriesId,
      episodeNumber: episodeNumber,
      progressSeconds: progressSeconds,
      durationSeconds: durationSeconds,
    );
    if (isAuthenticated &&
        apiClient.hasTokens &&
        playbackSettings.saveWatchHistory) {
      final episodeId = '${seriesId}_ep_$episodeNumber';
      apiClient
          .recordWatchProgress(
            episodeId: episodeId,
            progressSeconds: progressSeconds,
            durationSeconds: durationSeconds,
          )
          .catchError((_) => <String, dynamic>{});
    }
  }

  @override
  void updateUserProfile({
    String? fullName,
    String? phoneNumber,
    int? avatarIndex,
  }) {
    final safeName = (fullName != null && fullName.trim().isNotEmpty)
        ? fullName.trim()
        : userProfile.fullName;
    super.updateUserProfile(
      fullName: safeName,
      phoneNumber: phoneNumber,
      avatarIndex: avatarIndex,
    );
    if (isAuthenticated && apiClient.hasTokens) {
      apiClient
          .updateProfile(
            fullName: fullName,
            phoneNumber: phoneNumber,
            avatarIndex: avatarIndex,
          )
          .catchError((_) => <String, dynamic>{});
    }
  }

  // Wallet & Rewards Actions
  Future<void> refreshWallet() async {
    if (!apiClient.hasTokens || isGuest) return;
    final data = await apiClient.fetchWalletSummary();
    _walletSummary = WalletSummaryModel.fromJson(data);
    notifyListeners();
  }

  Future<int> claimDailyCheckin() async {
    final res = await apiClient.claimDailyCheckin();
    await refreshWallet();
    return (res['coinsAwarded'] as num?)?.toInt() ?? 15;
  }

  Future<void> unlockEpisodeWithCoins(EpisodeModel episode) async {
    await apiClient.unlockEpisodeWithCoins(episode.id);
    _walletUnlockedEpisodeIds.add(episode.id);
    await refreshWallet();
    notifyListeners();
  }

  Future<int> applyReferralCode(String code) async {
    final res = await apiClient.applyReferralCode(code);
    await refreshWallet();
    return (res['coinsAwarded'] as num?)?.toInt() ?? 25;
  }

  // Rewarded Ad Verification via Server
  @override
  Future<RewardedAdVerificationResult> requestRewardedAdUnlock({
    required SeriesModel series,
    required EpisodeModel episode,
    required String adVerificationId,
  }) async {
    if (isGuest || !apiClient.hasTokens) {
      return const RewardedAdVerificationResult(
        isVerified: false,
        remainingQuotaToday: 0,
        message: 'Sign in required to claim rewarded ad unlocks.',
      );
    }

    try {
      final res = await apiClient.verifyRewardedAdUnlock(
        episodeId: episode.id,
        adVerificationId: adVerificationId,
      );
      super.applyServerVerifiedRewardedAdUnlock(
        series: series,
        episode: episode,
        adVerificationId: adVerificationId,
      );
      await refreshWallet();
      return RewardedAdVerificationResult(
        isVerified: true,
        remainingQuotaToday: (res['dailyAdRemaining'] as num?)?.toInt() ?? 0,
        unlockedEpisodeId: episode.id,
        message: 'Unlocked via verified rewarded advertisement (+5 bonus coins).',
      );
    } on BackendApiException catch (e) {
      return RewardedAdVerificationResult(
        isVerified: false,
        remainingQuotaToday: remainingAdUnlocksToday,
        message: e.message,
      );
    }
  }

  // Razorpay Orders & Verification
  Future<RazorpayOrderModel> createRazorpayOrder({
    required String productType,
    String? seriesId,
    String? planCode,
  }) async {
    final res = await apiClient.createRazorpayOrder(
      productType: productType,
      seriesId: seriesId,
      planCode: planCode,
    );
    return RazorpayOrderModel.fromJson(res);
  }

  Future<Map<String, dynamic>> completeSandboxRazorpayAndSync(
    String orderId,
  ) async {
    final res = await apiClient.completeSandboxRazorpayOrder(orderId);
    await syncAuthenticatedData();
    return res;
  }

  Future<Map<String, dynamic>> verifyRazorpayAndSync({
    required String orderId,
    required String paymentId,
    required String signature,
  }) async {
    final res = await apiClient.verifyRazorpayPayment(
      orderId: orderId,
      paymentId: paymentId,
      signature: signature,
    );
    await syncAuthenticatedData();
    return res;
  }

  Future<void> cancelSubscriptionWithBackend() async {
    await apiClient.cancelSubscription();
    await syncAuthenticatedData();
  }
}
