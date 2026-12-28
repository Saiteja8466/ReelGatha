import 'package:reelgatha/core/constants/app_constants.dart';
import 'package:reelgatha/data/models/account_models.dart';
import 'package:reelgatha/data/models/episode_model.dart';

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
    this.signedHlsUrl,
  });

  final String episodeId;
  final String videoAssetId;
  final List<String> availableQualities;
  final bool isCloudflareLive;
  final String? signedHlsUrl;
}

/// Video streaming contract (Cloudflare Stream signed HLS tokens in Phase 4).
abstract class VideoStreamRepository {
  Future<VideoPlaybackDescriptor> resolvePlayback(EpisodeModel episode);
}

/// Local preview stream descriptor clearly indicating Cloudflare Stream is pending.
class PreviewVideoStreamRepository implements VideoStreamRepository {
  @override
  Future<VideoPlaybackDescriptor> resolvePlayback(EpisodeModel episode) async {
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
    );
  }
}

/// Monetization & billing status contract (Play Billing + AdMob SSV in Phase 5).
class BillingReadinessInfo {
  const BillingReadinessInfo({
    required this.isPlayBillingConfigured,
    required this.isAdMobSsvConfigured,
    required this.seriesUnlockPriceInr,
    required this.monthlyMembershipPriceInr,
    required this.maxDailyRewardedAds,
  });

  final bool isPlayBillingConfigured;
  final bool isAdMobSsvConfigured;
  final int seriesUnlockPriceInr;
  final int monthlyMembershipPriceInr;
  final int maxDailyRewardedAds;
}

abstract class MonetizationRepository {
  BillingReadinessInfo getReadiness();
}

class PreviewMonetizationRepository implements MonetizationRepository {
  @override
  BillingReadinessInfo getReadiness() {
    return const BillingReadinessInfo(
      isPlayBillingConfigured: false,
      isAdMobSsvConfigured: false,
      seriesUnlockPriceInr: AppConstants.introSeriesPriceInr,
      monthlyMembershipPriceInr: AppConstants.monthlyMembershipPriceInr,
      maxDailyRewardedAds: AppConstants.maxRewardedAdsPerDay,
    );
  }
}
