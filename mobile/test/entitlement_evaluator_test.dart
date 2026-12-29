import 'package:flutter_test/flutter_test.dart';
import 'package:reelgatha/core/constants/app_constants.dart';
import 'package:reelgatha/data/models/episode_model.dart';
import 'package:reelgatha/data/models/series_model.dart';
import 'package:reelgatha/data/repositories/service_contracts.dart';
import 'package:reelgatha/data/sample/sample_catalog.dart';
import 'package:reelgatha/domain/monetization/entitlement_evaluator.dart';

void main() {
  group('IstQuotaCalculator (Asia/Kolkata midnight reset)', () {
    test('rolls over precisely at 18:30:00 UTC (00:00:00 IST)', () {
      // 2026-12-28 18:29:59 UTC == 2026-12-28 23:59:59 IST
      final beforeMidnightIst = DateTime.utc(2026, 12, 28, 18, 29, 59);
      // 2026-12-28 18:30:00 UTC == 2026-12-29 00:00:00 IST
      final atMidnightIst = DateTime.utc(2026, 12, 28, 18, 30, 0);

      expect(IstQuotaCalculator.istDateKey(beforeMidnightIst), '2026-12-28');
      expect(IstQuotaCalculator.istDateKey(atMidnightIst), '2026-12-29');

      expect(
        IstQuotaCalculator.remainingDailyUnlocks(
          now: beforeMidnightIst,
          lastQuotaDateIst: '2026-12-28',
          unlocksUsedOnRecordedDate: 10,
        ),
        0,
      );

      // Unused or exhausted quota resets cleanly to 10 at midnight IST.
      expect(
        IstQuotaCalculator.remainingDailyUnlocks(
          now: atMidnightIst,
          lastQuotaDateIst: '2026-12-28',
          unlocksUsedOnRecordedDate: 10,
        ),
        AppConstants.maxRewardedAdsPerDay,
      );
    });

    test('unused daily quota does not accumulate across days', () {
      final newDay = DateTime.utc(2026, 12, 30, 6, 0);
      expect(
        IstQuotaCalculator.remainingDailyUnlocks(
          now: newDay,
          lastQuotaDateIst: '2026-12-28',
          unlocksUsedOnRecordedDate: 2,
        ),
        AppConstants.maxRewardedAdsPerDay,
      );
    });
  });

  group('EntitlementEvaluator', () {
    final SeriesModel standardSeries = SampleCatalog.seriesList.first;
    final List<EpisodeModel> episodes =
        SampleCatalog.buildEpisodesForSeries(standardSeries);
    final EpisodeModel ep1 = episodes[0];
    final EpisodeModel ep6 = episodes[5];
    final EpisodeModel ep7 = episodes[6];

    test('first 6 episodes are always free without purchase', () {
      expect(
        EntitlementEvaluator.evaluate(
          series: standardSeries,
          episode: ep1,
          unlockedEpisodeIds: const <String>{},
          purchasedSeriesIds: const <String>{},
          hasActiveMembership: false,
        ),
        EpisodeEntitlementStatus.free,
      );
      expect(
        EntitlementEvaluator.evaluate(
          series: standardSeries,
          episode: ep6,
          unlockedEpisodeIds: const <String>{},
          purchasedSeriesIds: const <String>{},
          hasActiveMembership: false,
        ),
        EpisodeEntitlementStatus.free,
      );
    });

    test('episode 7+ requires ad unlock, series purchase, or membership', () {
      expect(
        EntitlementEvaluator.evaluate(
          series: standardSeries,
          episode: ep7,
          unlockedEpisodeIds: const <String>{},
          purchasedSeriesIds: const <String>{},
          hasActiveMembership: false,
        ),
        EpisodeEntitlementStatus.locked,
      );

      expect(
        EntitlementEvaluator.evaluate(
          series: standardSeries,
          episode: ep7,
          unlockedEpisodeIds: <String>{ep7.id},
          purchasedSeriesIds: const <String>{},
          hasActiveMembership: false,
        ),
        EpisodeEntitlementStatus.unlockedByAd,
      );

      expect(
        EntitlementEvaluator.evaluate(
          series: standardSeries,
          episode: ep7,
          unlockedEpisodeIds: const <String>{},
          purchasedSeriesIds: <String>{standardSeries.id},
          hasActiveMembership: false,
        ),
        EpisodeEntitlementStatus.unlockedBySeriesPurchase,
      );

      expect(
        EntitlementEvaluator.evaluate(
          series: standardSeries,
          episode: ep7,
          unlockedEpisodeIds: const <String>{},
          purchasedSeriesIds: const <String>{},
          hasActiveMembership: true,
        ),
        EpisodeEntitlementStatus.unlockedByMembership,
      );
    });

    test('guests can watch free episodes 1-6 and never bypass locked episodes', () async {
      final streamRepo = PreviewVideoStreamRepository();

      expect(
        EntitlementEvaluator.evaluate(
          series: standardSeries,
          episode: ep1,
          unlockedEpisodeIds: <String>{ep1.id},
          purchasedSeriesIds: <String>{standardSeries.id},
          hasActiveMembership: true,
          isGuest: true,
        ),
        EpisodeEntitlementStatus.free,
      );

      expect(
        EntitlementEvaluator.evaluate(
          series: standardSeries,
          episode: ep7,
          unlockedEpisodeIds: <String>{ep7.id},
          purchasedSeriesIds: <String>{standardSeries.id},
          hasActiveMembership: true,
          isGuest: true,
        ),
        EpisodeEntitlementStatus.locked,
      );

      final freeStream = await streamRepo.resolvePlayback(
        series: standardSeries,
        episode: ep6,
        isGuest: true,
        entitlementStatus: EpisodeEntitlementStatus.free,
      );
      expect(freeStream.requiresAuthentication, isFalse);
      expect(freeStream.accessReason, 'free_episode');
      expect(freeStream.isCloudflareLive, isFalse);

      await expectLater(
        streamRepo.resolvePlayback(
          series: standardSeries,
          episode: ep7,
          isGuest: true,
          entitlementStatus: EpisodeEntitlementStatus.locked,
        ),
        throwsStateError,
      );
      await expectLater(
        streamRepo.resolvePlayback(
          series: standardSeries,
          episode: ep7,
          isGuest: true,
          entitlementStatus: EpisodeEntitlementStatus.unlockedByAd,
        ),
        throwsStateError,
      );
    });
  });
}
