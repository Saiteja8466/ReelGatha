import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_theme.dart';
import 'package:reelgatha/core/constants/app_constants.dart';
import 'package:reelgatha/data/models/account_models.dart';
import 'package:reelgatha/data/models/episode_model.dart';
import 'package:reelgatha/data/models/series_model.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';
import 'package:reelgatha/domain/monetization/entitlement_evaluator.dart';
import 'package:reelgatha/features/episodes/episode_list_screen.dart';
import 'package:reelgatha/features/home/home_screen.dart';
import 'package:reelgatha/features/monetization/membership_screen.dart';
import 'package:reelgatha/features/series/series_details_screen.dart';

void main() {
  group('Final Monetization Rules & Server-Verified State', () {
    late SampleCatalogRepository repository;
    late List<SeriesModel> allSeries;
    late SeriesModel seriesA;
    late SeriesModel seriesB;
    late EpisodeModel aEp1;
    late EpisodeModel aEp6;
    late EpisodeModel aEp7;
    late EpisodeModel aEp8;
    late EpisodeModel bEp7;

    setUp(() async {
      repository = SampleCatalogRepository();
      allSeries = repository.getAllSeries();
      seriesA = allSeries[0];
      seriesB = allSeries[1];

      final pageA = await repository.fetchEpisodesPage(
        seriesId: seriesA.id,
        page: 1,
        pageSize: 15,
      );
      final pageB = await repository.fetchEpisodesPage(
        seriesId: seriesB.id,
        page: 1,
        pageSize: 15,
      );
      aEp1 = pageA.items[0];
      aEp6 = pageA.items[5];
      aEp7 = pageA.items[6];
      aEp8 = pageA.items[7];
      bEp7 = pageB.items[6];
    });

    test('guest and authenticated users both get first 6 episodes free without quota use', () async {
      final guestState = ReelGathaAppState(repository: repository)..enterGuestMode();
      expect(
        guestState.evaluateEpisodeEntitlement(seriesA, aEp1),
        EpisodeEntitlementStatus.free,
      );
      expect(
        guestState.evaluateEpisodeEntitlement(seriesA, aEp6),
        EpisodeEntitlementStatus.free,
      );
      expect(
        guestState.evaluateEpisodeEntitlement(seriesA, aEp7),
        EpisodeEntitlementStatus.locked,
      );

      final authState = ReelGathaAppState(repository: repository);
      await authState.signInPreview(
        email: 'member@reelgatha.in',
        password: 'password123',
      );
      expect(
        authState.evaluateEpisodeEntitlement(seriesA, aEp1),
        EpisodeEntitlementStatus.free,
      );
      expect(
        authState.evaluateEpisodeEntitlement(seriesA, aEp6),
        EpisodeEntitlementStatus.free,
      );
      expect(
        () => authState.applyServerVerifiedRewardedAdUnlock(
          series: seriesA,
          episode: aEp1,
          adVerificationId: 'ad_free_ep1',
        ),
        throwsStateError,
      );
      expect(authState.remainingAdUnlocksToday, AppConstants.maxRewardedAdsPerDay);
    });

    test('₹2 pass unlocks exact 24 hours, excludes membership, denies on expiry/refund, and allows re-purchase after expiry', () async {
      DateTime fakeNow = DateTime.utc(2026, 12, 29, 10, 0, 0);
      final appState = ReelGathaAppState(
        repository: repository,
        clock: () => fakeNow,
      );
      await appState.signInPreview(
        email: 'pass@reelgatha.in',
        password: 'password123',
      );

      final firstPass = SeriesPassModel.fromVerifiedPurchase(
        id: 'sp_1',
        seriesId: seriesA.id,
        transactionId: 'tx_rs2_first',
        verifiedAt: fakeNow,
      );
      appState.applyServerVerifiedSeriesPass(firstPass);

      // Must NEVER activate membership or cover another series
      expect(appState.hasActiveMembership, isFalse);
      expect(appState.isAdFreeUser, isFalse);
      expect(
        appState.evaluateEpisodeEntitlement(seriesA, aEp7),
        EpisodeEntitlementStatus.unlockedBySeriesPurchase,
      );
      expect(
        appState.evaluateEpisodeEntitlement(seriesB, bEp7),
        EpisodeEntitlementStatus.locked,
      );

      // Reject duplicate transaction reuse
      expect(
        () => appState.applyServerVerifiedSeriesPass(
          SeriesPassModel.fromVerifiedPurchase(
            id: 'sp_dup',
            seriesId: seriesB.id,
            transactionId: 'tx_rs2_first',
            verifiedAt: fakeNow,
          ),
        ),
        throwsStateError,
      );

      // Still active at 23h 59m 59s
      fakeNow = DateTime.utc(2026, 12, 30, 9, 59, 59);
      expect(appState.hasActiveSeriesPass(seriesA.id), isTrue);
      expect(
        appState.evaluateEpisodeEntitlement(seriesA, aEp7),
        EpisodeEntitlementStatus.unlockedBySeriesPurchase,
      );

      // Expired at exact 24h 00m 00s
      fakeNow = DateTime.utc(2026, 12, 30, 10, 0, 0);
      expect(appState.hasActiveSeriesPass(seriesA.id), isFalse);
      expect(
        appState.evaluateEpisodeEntitlement(seriesA, aEp7),
        EpisodeEntitlementStatus.locked,
      );

      // Repeat ₹2 purchase after expiry succeeds with a new verified transaction
      appState.applyServerVerifiedSeriesPass(
        SeriesPassModel.fromVerifiedPurchase(
          id: 'sp_2',
          seriesId: seriesA.id,
          transactionId: 'tx_rs2_second',
          verifiedAt: fakeNow,
        ),
      );
      expect(appState.hasActiveSeriesPass(seriesA.id), isTrue);
      expect(
        appState.evaluateEpisodeEntitlement(seriesA, aEp7),
        EpisodeEntitlementStatus.unlockedBySeriesPurchase,
      );

      // Refund revokes access immediately even before 24h elapses
      appState.updateServerSeriesPassStatus(
        transactionId: 'tx_rs2_second',
        status: SeriesPassStatus.refunded,
      );
      expect(appState.hasActiveSeriesPass(seriesA.id), isFalse);
      expect(
        appState.evaluateEpisodeEntitlement(seriesA, aEp7),
        EpisodeEntitlementStatus.locked,
      );
    });

    test('₹699 membership unlocks all eligible series, honors cancellation until period end, and stops on expiry/refund', () async {
      DateTime fakeNow = DateTime.utc(2026, 12, 29, 10, 0, 0);
      final appState = ReelGathaAppState(
        repository: repository,
        clock: () => fakeNow,
      );
      await appState.signInPreview(
        email: 'vip@reelgatha.in',
        password: 'password123',
      );

      final periodStart = DateTime.utc(2026, 12, 29, 10, 0, 0);
      final periodEnd = DateTime.utc(2027, 1, 29, 10, 0, 0);
      final sub = MembershipSubscriptionModel(
        id: 'sub_1',
        planCode: AppConstants.monthlyMembershipProductId,
        provider: 'google_play',
        priceInr: AppConstants.monthlyMembershipPriceInr,
        status: MembershipStatus.active,
        currentPeriodStart: periodStart,
        currentPeriodEnd: periodEnd,
        autoRenew: true,
      );
      appState.applyServerVerifiedMembership(sub);

      expect(appState.hasActiveMembership, isTrue);
      expect(appState.isAdFreeUser, isTrue);
      expect(
        appState.evaluateEpisodeEntitlement(seriesA, aEp7),
        EpisodeEntitlementStatus.unlockedByMembership,
      );
      expect(
        appState.evaluateEpisodeEntitlement(seriesB, bEp7),
        EpisodeEntitlementStatus.unlockedByMembership,
      );

      // Premium-only series is also unlocked for members
      final premiumSeries = SeriesModel(
        id: 'series_vip_test',
        title: 'VIP Exclusive Drama',
        titleTe: 'VIP',
        titleHi: 'VIP',
        description: 'Premium series',
        genreId: seriesA.genreId,
        genreName: seriesA.genreName,
        languageCode: 'en',
        totalEpisodes: 30,
        freeEpisodesCount: 6,
        seriesPriceInr: 2,
        publicationStatus: PublicationStatus.published,
        releaseDate: DateTime(2026, 12, 1),
        primaryColor: seriesA.primaryColor,
        accentColor: seriesA.accentColor,
        motifSeed: 1,
        isPremiumOnly: true,
      );
      final premiumEp = EpisodeModel(
        id: 'ep_vip_1',
        seriesId: premiumSeries.id,
        episodeNumber: 1,
        title: 'Ep 1 VIP',
        description: 'Exclusive',
        videoAssetId: 'cf_vip_1',
        durationSeconds: 90,
        publicationStatus: PublicationStatus.published,
        accessRule: EpisodeAccessRule.premiumOnly,
      );
      expect(
        appState.evaluateEpisodeEntitlement(premiumSeries, premiumEp),
        EpisodeEntitlementStatus.unlockedByMembership,
      );

      // Voluntary cancellation keeps access through currentPeriodEnd
      fakeNow = DateTime.utc(2027, 1, 15, 10, 0, 0);
      appState.applyServerVerifiedMembership(
        sub.copyWith(
          status: MembershipStatus.cancelled,
          autoRenew: false,
          cancelledAt: fakeNow,
        ),
      );
      expect(appState.hasActiveMembership, isTrue);
      expect(
        appState.evaluateEpisodeEntitlement(seriesA, aEp7),
        EpisodeEntitlementStatus.unlockedByMembership,
      );

      // Past currentPeriodEnd, access expires cleanly
      fakeNow = periodEnd;
      expect(appState.hasActiveMembership, isFalse);
      expect(
        appState.evaluateEpisodeEntitlement(seriesA, aEp7),
        EpisodeEntitlementStatus.locked,
      );

      // Refund revokes access immediately even inside period
      fakeNow = DateTime.utc(2027, 1, 5, 10, 0, 0);
      appState.applyServerVerifiedMembership(
        sub.copyWith(
          status: MembershipStatus.refunded,
          autoRenew: false,
          revokedAt: fakeNow,
        ),
      );
      expect(appState.hasActiveMembership, isFalse);
      expect(
        appState.evaluateEpisodeEntitlement(seriesA, aEp7),
        EpisodeEntitlementStatus.locked,
      );
    });

    test('rewarded ad unlocks one episode, rejects duplicates, caps at 10/day IST, and resets at midnight IST', () async {
      // 2026-12-29 18:20 UTC == 2026-12-29 23:50 IST
      DateTime fakeNow = DateTime.utc(2026, 12, 29, 18, 20, 0);
      final appState = ReelGathaAppState(
        repository: repository,
        clock: () => fakeNow,
      );
      await appState.signInPreview(
        email: 'ads@reelgatha.in',
        password: 'password123',
      );

      final page1 = await repository.fetchEpisodesPage(
        seriesId: seriesA.id,
        page: 1,
        pageSize: 15,
      );
      final page2 = await repository.fetchEpisodesPage(
        seriesId: seriesA.id,
        page: 2,
        pageSize: 15,
      );
      final allEps = <EpisodeModel>[...page1.items, ...page2.items];

      // One ad unlocks exactly Ep 7 (Ep 8 stays locked)
      appState.applyServerVerifiedRewardedAdUnlock(
        series: seriesA,
        episode: aEp7,
        adVerificationId: 'ssv_token_1',
      );
      expect(
        appState.evaluateEpisodeEntitlement(seriesA, aEp7),
        EpisodeEntitlementStatus.unlockedByAd,
      );
      expect(
        appState.evaluateEpisodeEntitlement(seriesA, aEp8),
        EpisodeEntitlementStatus.locked,
      );
      expect(appState.remainingAdUnlocksToday, 9);

      // Duplicate adVerificationId rejected without consuming quota
      expect(
        () => appState.applyServerVerifiedRewardedAdUnlock(
          series: seriesA,
          episode: aEp8,
          adVerificationId: 'ssv_token_1',
        ),
        throwsStateError,
      );
      expect(appState.remainingAdUnlocksToday, 9);

      // Consume remaining 9 unlocks on 2026-12-29 IST (Eps 8..16)
      for (var i = 0; i < 9; i++) {
        final ep = allEps[7 + i];
        appState.applyServerVerifiedRewardedAdUnlock(
          series: seriesA,
          episode: ep,
          adVerificationId: 'ssv_token_${2 + i}',
        );
      }
      expect(appState.remainingAdUnlocksToday, 0);

      // 11th unlock on same IST day fails
      expect(
        () => appState.applyServerVerifiedRewardedAdUnlock(
          series: seriesA,
          episode: allEps[16],
          adVerificationId: 'ssv_token_11',
        ),
        throwsStateError,
      );

      // Cross midnight Asia/Kolkata (18:30 UTC -> 00:00 IST next day): quota resets to 10
      fakeNow = DateTime.utc(2026, 12, 29, 18, 30, 0);
      expect(appState.remainingAdUnlocksToday, AppConstants.maxRewardedAdsPerDay);

      appState.applyServerVerifiedRewardedAdUnlock(
        series: seriesA,
        episode: allEps[16],
        adVerificationId: 'ssv_token_next_day',
      );
      expect(appState.remainingAdUnlocksToday, 9);
    });

    test('entitlement priority order: Free -> Membership -> ₹2 Pass -> Rewarded Ad -> Locked', () async {
      final now = DateTime.utc(2026, 12, 29, 10, 0, 0);
      final membership = MembershipSubscriptionModel(
        id: 'sub_prio',
        planCode: AppConstants.monthlyMembershipProductId,
        provider: 'google_play',
        priceInr: AppConstants.monthlyMembershipPriceInr,
        status: MembershipStatus.active,
        currentPeriodStart: now.subtract(const Duration(days: 1)),
        currentPeriodEnd: now.add(const Duration(days: 29)),
        autoRenew: true,
      );
      final pass = SeriesPassModel.fromVerifiedPurchase(
        id: 'pass_prio',
        seriesId: seriesA.id,
        transactionId: 'tx_prio',
        verifiedAt: now,
      );

      // 1. Free overrides Membership + Pass + Ad unlock
      expect(
        EntitlementEvaluator.evaluate(
          series: seriesA,
          episode: aEp1,
          unlockedEpisodeIds: <String>{aEp1.id},
          purchasedSeriesIds: const <String>{},
          hasActiveMembership: true,
          activeSeriesPass: pass,
          membership: membership,
          now: now,
        ),
        EpisodeEntitlementStatus.free,
      );

      // 2. Membership overrides ₹2 Pass + Ad unlock
      expect(
        EntitlementEvaluator.evaluate(
          series: seriesA,
          episode: aEp7,
          unlockedEpisodeIds: <String>{aEp7.id},
          purchasedSeriesIds: const <String>{},
          hasActiveMembership: true,
          activeSeriesPass: pass,
          membership: membership,
          now: now,
        ),
        EpisodeEntitlementStatus.unlockedByMembership,
      );

      // 3. ₹2 Pass overrides Ad unlock when no membership
      expect(
        EntitlementEvaluator.evaluate(
          series: seriesA,
          episode: aEp7,
          unlockedEpisodeIds: <String>{aEp7.id},
          purchasedSeriesIds: const <String>{},
          hasActiveMembership: false,
          activeSeriesPass: pass,
          membership: MembershipSubscriptionModel.inactive,
          now: now,
        ),
        EpisodeEntitlementStatus.unlockedBySeriesPurchase,
      );

      // 4. Rewarded Ad when no membership and no active pass
      expect(
        EntitlementEvaluator.evaluate(
          series: seriesA,
          episode: aEp7,
          unlockedEpisodeIds: <String>{aEp7.id},
          purchasedSeriesIds: const <String>{},
          hasActiveMembership: false,
          membership: MembershipSubscriptionModel.inactive,
          now: now,
        ),
        EpisodeEntitlementStatus.unlockedByAd,
      );

      // 5. Locked otherwise
      expect(
        EntitlementEvaluator.evaluate(
          series: seriesA,
          episode: aEp7,
          unlockedEpisodeIds: const <String>{},
          purchasedSeriesIds: const <String>{},
          hasActiveMembership: false,
          membership: MembershipSubscriptionModel.inactive,
          now: now,
        ),
        EpisodeEntitlementStatus.locked,
      );
    });

    test('fail-closed billing contracts reject unverified client purchase or consentless subscription', () async {
      final appState = ReelGathaAppState(repository: repository);
      await appState.signInPreview(
        email: 'billing@reelgatha.in',
        password: 'password123',
      );

      final passRes = await appState.requestSeriesPassPurchase(
        series: seriesA,
        purchaseToken: 'fake_client_token',
        providerTransactionId: 'fake_tx',
      );
      expect(passRes.isVerified, isFalse);
      expect(appState.hasActiveSeriesPass(seriesA.id), isFalse);

      final noConsentSub = await appState.requestMembershipPurchase(
        userConsentAccepted: false,
        purchaseToken: 'fake_sub_token',
        providerTransactionId: 'fake_sub_tx',
      );
      expect(noConsentSub.isVerified, isFalse);
      expect(appState.hasActiveMembership, isFalse);

      final adRes = await appState.requestRewardedAdUnlock(
        series: seriesA,
        episode: aEp7,
        adVerificationId: 'client_reported_only',
      );
      expect(adRes.isVerified, isFalse);
      expect(
        appState.evaluateEpisodeEntitlement(seriesA, aEp7),
        EpisodeEntitlementStatus.locked,
      );
    });
  });

  group('Monetization UI Screens & Disclosures', () {
    testWidgets('MembershipScreen displays ₹699/mo benefits, consent, cancellation, and live status', (
      WidgetTester tester,
    ) async {
      final now = DateTime.now().toUtc();
      final appState = ReelGathaAppState(clock: () => now);
      await appState.signInPreview(
        email: 'vipui@reelgatha.in',
        password: 'password123',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildDarkTheme(),
          home: MembershipScreen(appState: appState),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('₹699 / month'), findsOneWidget);
      expect(find.text('NOT SUBSCRIBED'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('24 Hours'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('24 Hours'), findsWidgets);

      // Tapping Subscribe without checking consent opens explicit consent notice
      final subBtn = find.text('Subscribe (Test Billing Pending Phase 5)');
      await tester.scrollUntilVisible(
        subBtn,
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(subBtn);
      await tester.pumpAndSettle();
      expect(find.text('Explicit Consent Required'), findsOneWidget);
      await tester.tap(find.text('Understood'));
      await tester.pumpAndSettle();

      // Check consent box then tap Subscribe -> opens Test Mode verification notice cleanly
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await tester.tap(subBtn);
      await tester.pumpAndSettle();
      expect(find.text('Google Play Billing Test Mode'), findsOneWidget);
      await tester.tap(find.text('Understood'));
      await tester.pumpAndSettle();

      // Apply active membership and confirm live ACTIVE badge renders + Home hides ads
      appState.applyServerVerifiedMembership(
        MembershipSubscriptionModel(
          id: 'sub_ui',
          planCode: AppConstants.monthlyMembershipProductId,
          provider: 'google_play',
          priceInr: AppConstants.monthlyMembershipPriceInr,
          status: MembershipStatus.active,
          currentPeriodStart: now.subtract(const Duration(days: 1)),
          currentPeriodEnd: now.add(const Duration(days: 29)),
          autoRenew: true,
        ),
      );
      await tester.pumpAndSettle();
      final activeFinder = find.text('ACTIVE');
      await tester.scrollUntilVisible(
        activeFinder,
        -240,
        scrollable: find.byType(Scrollable).first,
      );
      expect(activeFinder, findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: AppTheme.buildDarkTheme(),
          home: HomeScreen(appState: appState),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('SPONSORED • SAMPLE PLACEMENT'), findsNothing);
    });

    testWidgets('Authenticated locked episode sheet shows separate 24h ₹2 pass, AdMob SSV & Membership options', (
      WidgetTester tester,
    ) async {
      final now = DateTime.now().toUtc();
      final appState = ReelGathaAppState(clock: () => now);
      await appState.signInPreview(
        email: 'unlocks@reelgatha.in',
        password: 'password123',
      );
      final series = appState.repository.getAllSeries().first;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildDarkTheme(),
          home: EpisodeListScreen(series: series, appState: appState),
        ),
      );
      await tester.pumpAndSettle();

      // Ep 1 displays FREE badge
      expect(find.text('FREE'), findsWidgets);

      // Scroll to Ep 7 and tap -> opens authenticated options (NOT Guest Mode banner)
      final ep7Finder = find.textContaining('Ep 7:');
      await tester.scrollUntilVisible(
        ep7Finder,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(ep7Finder);
      await tester.pumpAndSettle();
      await tester.tap(ep7Finder);
      await tester.pumpAndSettle();

      expect(find.text('ACCOUNT REQUIRED IN GUEST MODE'), findsNothing);
      expect(find.text('Watch Ad to Unlock (Free)'), findsOneWidget);
      expect(
        find.text('₹${series.seriesPriceInr} Series Pass • 24 Hours'),
        findsOneWidget,
      );
      expect(
        find.text(
          'Optional Membership — ₹${AppConstants.monthlyMembershipPriceInr}/month',
        ),
        findsOneWidget,
      );

      // Tapping Watch Ad triggers server-side Ad verification notice (no fake unlock)
      await tester.tap(find.text('Watch Ad to Unlock (Free)'));
      await tester.pumpAndSettle();
      expect(
        find.text('Server-Side Ad Verification Required'),
        findsOneWidget,
      );
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      // Applying verified 24h ₹2 pass updates EpisodeTile badge to 24H PASS
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      appState.applyServerVerifiedSeriesPass(
        SeriesPassModel.fromVerifiedPurchase(
          id: 'sp_ui',
          seriesId: series.id,
          transactionId: 'tx_ui_24h',
          verifiedAt: now,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('24H PASS'), findsWidgets);

      // Check SeriesDetailsScreen shows 24H PASS status pill
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: AppTheme.buildDarkTheme(),
          home: SeriesDetailsScreen(series: series, appState: appState),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('24H PASS'), findsWidgets);
    });
  });
}
