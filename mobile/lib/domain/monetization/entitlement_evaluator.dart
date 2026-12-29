import 'package:reelgatha/core/constants/app_constants.dart';
import 'package:reelgatha/data/models/account_models.dart';
import 'package:reelgatha/data/models/episode_model.dart';
import 'package:reelgatha/data/models/series_model.dart';

/// India Standard Time (`Asia/Kolkata`, constant UTC+05:30 with no DST) quota rules.
class IstQuotaCalculator {
  const IstQuotaCalculator._();

  static const Duration istOffset = Duration(hours: 5, minutes: 30);

  /// Converts a timestamp into the `Asia/Kolkata` wall-clock date/time.
  static DateTime toIst(DateTime timestamp) {
    return timestamp.toUtc().add(istOffset);
  }

  /// Canonical `YYYY-MM-DD` date string in `Asia/Kolkata` for daily ad limits.
  static String istDateKey(DateTime timestamp) {
    final ist = toIst(timestamp);
    final yyyy = ist.year.toString().padLeft(4, '0');
    final mm = ist.month.toString().padLeft(2, '0');
    final dd = ist.day.toString().padLeft(2, '0');
    return '$yyyy-$mm-$dd';
  }

  /// Returns how many rewarded ad unlocks remain today, resetting at midnight IST.
  static int remainingDailyUnlocks({
    required DateTime now,
    required String? lastQuotaDateIst,
    required int unlocksUsedOnRecordedDate,
    int maxDailyQuota = AppConstants.maxRewardedAdsPerDay,
  }) {
    final todayKey = istDateKey(now);
    if (lastQuotaDateIst == null || lastQuotaDateIst != todayKey) {
      return maxDailyQuota;
    }
    final remaining = maxDailyQuota - unlocksUsedOnRecordedDate;
    return remaining.clamp(0, maxDailyQuota);
  }

  /// Returns the UTC timestamp of the next midnight in `Asia/Kolkata`.
  static DateTime nextMidnightUtc(DateTime now) {
    final ist = toIst(now);
    final nextIstMidnight = DateTime.utc(ist.year, ist.month, ist.day + 1);
    return nextIstMidnight.subtract(istOffset);
  }
}

/// Resolved entitlement state for a specific episode and user.
enum EpisodeEntitlementStatus {
  free,
  unlockedByAd,
  unlockedBySeriesPurchase,
  unlockedByMembership,
  locked,
}

/// Pure business rule evaluator mirroring backend PostgreSQL entitlement checks.
class EntitlementEvaluator {
  const EntitlementEvaluator._();

  static EpisodeEntitlementStatus evaluate({
    required SeriesModel series,
    required EpisodeModel episode,
    required Set<String> unlockedEpisodeIds,
    required Set<String> purchasedSeriesIds,
    required bool hasActiveMembership,
    bool isGuest = false,
    DateTime? now,
    SeriesPassModel? activeSeriesPass,
    MembershipSubscriptionModel? membership,
    bool membershipCoversPremiumSeries = true,
    bool membershipCoversPremiumEpisodes = true,
  }) {
    final effectiveNow = now ?? DateTime.now();

    // Priority 1: Free episodes (first 6 episodes of any non-premium-only series,
    // unless explicitly marked premiumOnly) require no payment and no login.
    if (!series.isPremiumOnly &&
        episode.accessRule != EpisodeAccessRule.premiumOnly &&
        (episode.isFree || episode.episodeNumber <= series.freeEpisodesCount)) {
      return EpisodeEntitlementStatus.free;
    }

    // Guests cannot claim rewarded-ad unlocks, ₹2 passes, or memberships.
    if (isGuest) {
      return EpisodeEntitlementStatus.locked;
    }

    // Priority 2: Active ₹699 membership across all eligible series/episodes.
    final bool effectiveMembershipActive =
        membership != null ? membership.isActiveAt(effectiveNow) : hasActiveMembership;
    final bool coversPremiumSeries =
        membership != null ? membership.benefits.premiumSeries : membershipCoversPremiumSeries;
    final bool coversPremiumEpisodes =
        membership != null ? membership.benefits.premiumEpisodes : membershipCoversPremiumEpisodes;
    final bool coversExclusiveContent =
        membership != null ? membership.benefits.exclusiveContent : true;

    if (effectiveMembershipActive) {
      final eligibleSeries = !series.isPremiumOnly || coversPremiumSeries;
      final eligibleEpisode =
          episode.accessRule != EpisodeAccessRule.premiumOnly ||
          coversExclusiveContent;
      if (eligibleSeries && eligibleEpisode && coversPremiumEpisodes) {
        return EpisodeEntitlementStatus.unlockedByMembership;
      }
    }

    // Non-members cannot unlock premium-only series or exclusive episodes via
    // ₹2 passes or rewarded ads.
    if (series.isPremiumOnly || episode.accessRule == EpisodeAccessRule.premiumOnly) {
      return EpisodeEntitlementStatus.locked;
    }

    // Priority 3: Active 24-hour ₹2 series pass for this selected series.
    final bool hasVerifiedSeriesPass =
        (activeSeriesPass != null &&
            activeSeriesPass.seriesId == series.id &&
            activeSeriesPass.isActiveAt(effectiveNow)) ||
        (activeSeriesPass == null && purchasedSeriesIds.contains(series.id));
    if (hasVerifiedSeriesPass) {
      return EpisodeEntitlementStatus.unlockedBySeriesPurchase;
    }

    // Priority 4: Existing server-verified rewarded-ad unlock for this episode.
    if (unlockedEpisodeIds.contains(episode.id)) {
      return EpisodeEntitlementStatus.unlockedByAd;
    }

    // Priority 5: Locked (show unlock options).
    return EpisodeEntitlementStatus.locked;
  }

  static bool isUnlocked(EpisodeEntitlementStatus status) {
    return status != EpisodeEntitlementStatus.locked;
  }
}
