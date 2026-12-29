import 'package:reelgatha/core/constants/app_constants.dart';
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
    bool membershipCoversPremiumSeries = true,
    bool membershipCoversPremiumEpisodes = true,
  }) {
    // 1. Free episodes (first N episodes of any non-premium-only series,
    // unless marked premiumOnly) are accessible without authentication.
    if (!series.isPremiumOnly &&
        episode.accessRule != EpisodeAccessRule.premiumOnly &&
        (episode.isFree || episode.episodeNumber <= series.freeEpisodesCount)) {
      return EpisodeEntitlementStatus.free;
    }

    // Guests cannot claim rewarded-ad unlocks, ₹2 series passes, or memberships.
    if (isGuest) {
      return EpisodeEntitlementStatus.locked;
    }

    // 2. Active optional membership benefits
    if (hasActiveMembership) {
      if (series.isPremiumOnly && membershipCoversPremiumSeries) {
        return EpisodeEntitlementStatus.unlockedByMembership;
      }
      if (!series.isPremiumOnly && membershipCoversPremiumEpisodes) {
        return EpisodeEntitlementStatus.unlockedByMembership;
      }
    }

    // 3. One-time permanent series purchase (₹2 intro price)
    if (purchasedSeriesIds.contains(series.id)) {
      return EpisodeEntitlementStatus.unlockedBySeriesPurchase;
    }

    // 4. Permanent single-episode unlock (earned via verified rewarded ad)
    if (unlockedEpisodeIds.contains(episode.id)) {
      return EpisodeEntitlementStatus.unlockedByAd;
    }

    return EpisodeEntitlementStatus.locked;
  }

  static bool isUnlocked(EpisodeEntitlementStatus status) {
    return status != EpisodeEntitlementStatus.locked;
  }
}
