import 'package:reelgatha/core/constants/app_constants.dart';
import 'package:reelgatha/data/models/account_models.dart';
import 'package:reelgatha/data/models/episode_model.dart';
import 'package:reelgatha/data/models/series_model.dart';
import 'package:reelgatha/domain/monetization/entitlement_evaluator.dart';

/// Authentication service boundary (implemented via Supabase Auth in Phase 3).
abstract class AuthRepository {
  bool get isCloudConnected;
  Future<UserProfileModel> signIn({
    required String email,
    required String password,
  });
  Future<UserProfileModel> register({
    required String fullName,
    required String email,
    required String phoneNumber,
    required String password,
  });
  Future<void> requestPasswordReset({required String email});
  Future<bool> verifyOtp({
    required String destination,
    required String otpCode,
  });
  Future<void> signOut();
}

/// Local UI-preview authentication implementation (never claims live cloud auth).
class LocalPreviewAuthRepository implements AuthRepository {
  @override
  bool get isCloudConnected => false;

  @override
  Future<UserProfileModel> signIn({
    required String email,
    required String password,
  }) async {
    final trimmed = email.trim();
    final derivedName = trimmed.contains('@')
        ? trimmed.split('@').first
        : trimmed;
    return UserProfileModel(
      id: 'local_preview_${trimmed.hashCode.abs()}',
      fullName: derivedName.isEmpty ? 'ReelGatha Viewer' : derivedName,
      email: trimmed,
      isGuest: false,
    );
  }

  @override
  Future<UserProfileModel> register({
    required String fullName,
    required String email,
    required String phoneNumber,
    required String password,
  }) async {
    return UserProfileModel(
      id: 'local_preview_${email.trim().hashCode.abs()}',
      fullName: fullName.trim(),
      email: email.trim(),
      phoneNumber: phoneNumber.trim(),
      isGuest: false,
    );
  }

  @override
  Future<void> requestPasswordReset({required String email}) async {}

  @override
  Future<bool> verifyOtp({
    required String destination,
    required String otpCode,
  }) async {
    return otpCode.trim().length == 6;
  }

  @override
  Future<void> signOut() async {}
}

/// Playback URL & quality descriptor issued after backend entitlement check.
class VideoPlaybackDescriptor {
  const VideoPlaybackDescriptor({
    required this.episodeId,
    required this.videoAssetId,
    required this.availableQualities,
    required this.isCloudflareLive,
    required this.requiresAuthentication,
    required this.accessReason,
    this.signedHlsUrl,
  });

  final String episodeId;
  final String videoAssetId;
  final List<String> availableQualities;
  final bool isCloudflareLive;
  final bool requiresAuthentication;
  final String accessReason;
  final String? signedHlsUrl;
}

/// Video streaming contract (Edge Function entitlement check + Cloudflare Stream
/// signed HLS tokens in Phase 4). Free episodes resolve without a user login
/// via server-side `free_episode` verification without issuing fake user tokens.
abstract class VideoStreamRepository {
  Future<VideoPlaybackDescriptor> resolvePlayback({
    required SeriesModel series,
    required EpisodeModel episode,
    required bool isGuest,
    required EpisodeEntitlementStatus entitlementStatus,
  });
}

/// Local preview stream descriptor clearly indicating Cloudflare Stream is pending.
class PreviewVideoStreamRepository implements VideoStreamRepository {
  @override
  Future<VideoPlaybackDescriptor> resolvePlayback({
    required SeriesModel series,
    required EpisodeModel episode,
    required bool isGuest,
    required EpisodeEntitlementStatus entitlementStatus,
  }) async {
    if (!EntitlementEvaluator.isUnlocked(entitlementStatus)) {
      throw StateError(
        'Access denied: Episode ${episode.episodeNumber} requires server-verified entitlement.',
      );
    }
    if (isGuest && entitlementStatus != EpisodeEntitlementStatus.free) {
      throw StateError(
        'Authentication required: Guest sessions may only play verified free episodes.',
      );
    }

    return VideoPlaybackDescriptor(
      episodeId: episode.id,
      videoAssetId: episode.videoAssetId,
      availableQualities: const <String>[
        'Auto',
        '1080p',
        '720p',
        '480p',
        '360p',
      ],
      isCloudflareLive: false,
      requiresAuthentication: entitlementStatus != EpisodeEntitlementStatus.free,
      accessReason: entitlementStatus == EpisodeEntitlementStatus.free
          ? 'free_episode'
          : entitlementStatus.name,
    );
  }
}

/// Monetization & billing status contract (Play Billing + AdMob SSV + Edge Functions).
enum BillingPurchaseType { oneTimeSeriesPass, monthlyMembership }

class PlayBillingPurchaseTokenRequest {
  const PlayBillingPurchaseTokenRequest({
    required this.productId,
    required this.purchaseToken,
    required this.providerTransactionId,
    required this.purchaseType,
    this.seriesId,
    this.userConsentAccepted = false,
  });

  final String productId;
  final String purchaseToken;
  final String providerTransactionId;
  final BillingPurchaseType purchaseType;
  final String? seriesId;
  final bool userConsentAccepted;
}

class ServerPurchaseVerificationResult {
  const ServerPurchaseVerificationResult({
    required this.isVerified,
    required this.isTestEnvironment,
    required this.message,
    this.verifiedSeriesPass,
    this.verifiedMembership,
    this.transaction,
  });

  final bool isVerified;
  final bool isTestEnvironment;
  final String message;
  final SeriesPassModel? verifiedSeriesPass;
  final MembershipSubscriptionModel? verifiedMembership;
  final PaymentTransactionModel? transaction;
}

class RewardedAdClaimRequest {
  const RewardedAdClaimRequest({
    required this.seriesId,
    required this.episodeId,
    required this.adVerificationId,
    this.adNetwork = 'admob',
  });

  final String seriesId;
  final String episodeId;
  final String adVerificationId;
  final String adNetwork;
}

class RewardedAdVerificationResult {
  const RewardedAdVerificationResult({
    required this.isVerified,
    required this.remainingQuotaToday,
    required this.message,
    this.unlockedEpisodeId,
  });

  final bool isVerified;
  final int remainingQuotaToday;
  final String message;
  final String? unlockedEpisodeId;
}

class BillingReadinessInfo {
  const BillingReadinessInfo({
    required this.isPlayBillingConfigured,
    required this.isAdMobSsvConfigured,
    required this.isTestBillingOnly,
    required this.edgeFunctionsConfigured,
    required this.seriesUnlockPriceInr,
    required this.seriesPassDurationHours,
    required this.monthlyMembershipPriceInr,
    required this.maxDailyRewardedAds,
  });

  final bool isPlayBillingConfigured;
  final bool isAdMobSsvConfigured;
  final bool isTestBillingOnly;
  final bool edgeFunctionsConfigured;
  final int seriesUnlockPriceInr;
  final int seriesPassDurationHours;
  final int monthlyMembershipPriceInr;
  final int maxDailyRewardedAds;
}

abstract class MonetizationRepository {
  BillingReadinessInfo getReadiness();

  Future<ServerPurchaseVerificationResult> verifySeriesPassPurchase(
    PlayBillingPurchaseTokenRequest request,
  );

  Future<ServerPurchaseVerificationResult> verifyMembershipPurchase(
    PlayBillingPurchaseTokenRequest request,
  );

  Future<ServerPurchaseVerificationResult> syncSubscriptionLifecycle({
    required String providerSubscriptionId,
  });

  Future<RewardedAdVerificationResult> verifyRewardedAdCompletion(
    RewardedAdClaimRequest request,
  );
}

/// Fail-closed preview monetization contract. Never fakes successful payments,
/// never activates memberships from client callbacks, and never unlocks episodes
/// from client-only ad callbacks.
class PreviewMonetizationRepository implements MonetizationRepository {
  @override
  BillingReadinessInfo getReadiness() {
    return const BillingReadinessInfo(
      isPlayBillingConfigured: false,
      isAdMobSsvConfigured: false,
      isTestBillingOnly: true,
      edgeFunctionsConfigured: false,
      seriesUnlockPriceInr: AppConstants.introSeriesPriceInr,
      seriesPassDurationHours: 24,
      monthlyMembershipPriceInr: AppConstants.monthlyMembershipPriceInr,
      maxDailyRewardedAds: AppConstants.maxRewardedAdsPerDay,
    );
  }

  @override
  Future<ServerPurchaseVerificationResult> verifySeriesPassPurchase(
    PlayBillingPurchaseTokenRequest request,
  ) async {
    return const ServerPurchaseVerificationResult(
      isVerified: false,
      isTestEnvironment: true,
      message:
          'Google Play Billing and Supabase Edge Function verification are not connected yet. No payment was processed.',
    );
  }

  @override
  Future<ServerPurchaseVerificationResult> verifyMembershipPurchase(
    PlayBillingPurchaseTokenRequest request,
  ) async {
    return const ServerPurchaseVerificationResult(
      isVerified: false,
      isTestEnvironment: true,
      message:
          'Subscription verification requires live Play Billing test configuration and Edge Function secrets. Recurring billing was not activated.',
    );
  }

  @override
  Future<ServerPurchaseVerificationResult> syncSubscriptionLifecycle({
    required String providerSubscriptionId,
  }) async {
    return const ServerPurchaseVerificationResult(
      isVerified: false,
      isTestEnvironment: true,
      message:
          'Subscription renewal, cancellation, and refund sync require connected Supabase Edge Functions.',
    );
  }

  @override
  Future<RewardedAdVerificationResult> verifyRewardedAdCompletion(
    RewardedAdClaimRequest request,
  ) async {
    return const RewardedAdVerificationResult(
      isVerified: false,
      remainingQuotaToday: AppConstants.maxRewardedAdsPerDay,
      message:
          'AdMob Server-Side Verification (SSV) is not connected yet. Episode unlocks cannot be granted from the Flutter client alone.',
    );
  }
}
