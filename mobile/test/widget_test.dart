import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/app.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';
import 'package:reelgatha/features/auth/login_screen.dart';
import 'package:reelgatha/features/episodes/episode_list_screen.dart';
import 'package:reelgatha/features/feed/vertical_feed_screen.dart';
import 'package:reelgatha/features/history/watch_history_screen.dart';
import 'package:reelgatha/features/monetization/membership_screen.dart';
import 'package:reelgatha/features/monetization/purchase_history_screen.dart';
import 'package:reelgatha/features/notifications/notifications_screen.dart';
import 'package:reelgatha/features/onboarding/onboarding_screen.dart';
import 'package:reelgatha/features/player/video_player_screen.dart';
import 'package:reelgatha/features/profile/profile_screen.dart';
import 'package:reelgatha/features/search/search_screen.dart';
import 'package:reelgatha/features/series/series_details_screen.dart';
import 'package:reelgatha/features/settings/settings_screen.dart';
import 'package:reelgatha/features/support/help_support_screen.dart';

void main() {
  testWidgets('Splash -> Onboarding -> Home flow works cleanly', (
    WidgetTester tester,
  ) async {
    final appState = ReelGathaAppState(initialOnboardingComplete: false);

    await tester.pumpWidget(
      ReelGathaApp(
        appState: appState,
        splashDelay: const Duration(milliseconds: 250),
      ),
    );

    expect(find.text('Every Reel Has a Story.'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 500));

    // Onboarding appears for first-time user
    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.text('Binge Short Indian Dramas Anywhere'), findsOneWidget);

    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    expect(appState.hasCompletedOnboarding, isTrue);
    expect(find.text('Continue Watching'), findsOneWidget);

    final homeScroll = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Explore Genres'),
      250,
      scrollable: homeScroll,
    );
    expect(find.text('Explore Genres'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Popular Dramas'),
      250,
      scrollable: homeScroll,
    );
    expect(find.text('Popular Dramas'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('SPONSORED • SAMPLE PLACEMENT'),
      250,
      scrollable: homeScroll,
    );
    expect(find.text('SPONSORED • SAMPLE PLACEMENT'), findsOneWidget);
  });

  testWidgets('Series Details -> Episode List -> Video Player & Locked Gate', (
    WidgetTester tester,
  ) async {
    final appState = ReelGathaAppState();
    final sampleSeries = appState.repository.getAllSeries().first;

    await tester.pumpWidget(
      MaterialApp(
        home: SeriesDetailsScreen(series: sampleSeries, appState: appState),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(sampleSeries.title), findsOneWidget);

    final detailsScroll = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Access & Pricing Guide'),
      220,
      scrollable: detailsScroll,
    );
    expect(find.text('Access & Pricing Guide'), findsOneWidget);
    expect(find.text('Episodes 1–6 Free'), findsOneWidget);

    final browseBtn = find.text('Browse All ${sampleSeries.totalEpisodes} Episodes');
    await tester.scrollUntilVisible(
      browseBtn,
      220,
      scrollable: detailsScroll,
    );
    await tester.ensureVisible(browseBtn);
    await tester.pumpAndSettle();
    await tester.tap(browseBtn);
    await tester.pumpAndSettle();

    expect(find.byType(EpisodeListScreen), findsOneWidget);
    expect(
      find.text('Loaded 15 of ${sampleSeries.totalEpisodes} episodes'),
      findsOneWidget,
    );

    // Tapping free Episode 1 opens VideoPlayerScreen
    final ep1Finder = find.textContaining('Ep 1:');
    await tester.ensureVisible(ep1Finder);
    await tester.pumpAndSettle();
    await tester.tap(ep1Finder);
    await tester.pumpAndSettle();

    expect(find.byType(VideoPlayerScreen), findsOneWidget);
    expect(
      find.text('PREVIEW STAGE • STREAMING READY FOR PHASE 4'),
      findsOneWidget,
    );

    // Return back to EpisodeListScreen
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(EpisodeListScreen), findsOneWidget);

    // Scroll to locked Episode 7 and verify UnlockOptionsSheet
    final epListScroll = find.byType(Scrollable).first;
    final ep7Finder = find.textContaining('Ep 7:');
    await tester.scrollUntilVisible(
      ep7Finder,
      250,
      scrollable: epListScroll,
    );
    await tester.ensureVisible(ep7Finder);
    await tester.pumpAndSettle();
    await tester.tap(ep7Finder);
    await tester.pumpAndSettle();
    expect(find.text('Watch Ad to Unlock (Free)'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    // Scroll to bottom to verify full lazy pagination completes cleanly
    final allLoadedFinder = find.text(
      'All ${sampleSeries.totalEpisodes} episodes loaded.',
    );
    await tester.scrollUntilVisible(
      allLoadedFinder,
      300,
      scrollable: epListScroll,
    );
    await tester.pumpAndSettle();
    expect(allLoadedFinder, findsOneWidget);
  });

  testWidgets('Search, Login, Profile, Membership, Settings & Support flows work', (
    WidgetTester tester,
  ) async {
    final appState = ReelGathaAppState();

    // 1. Search Screen
    await tester.pumpWidget(
      MaterialApp(key: UniqueKey(), home: SearchScreen(appState: appState)),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Charminar');
    await tester.pumpAndSettle();
    expect(find.text('The Charminar Cipher'), findsOneWidget);

    // 2. Login Validation & Sign-In
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        home: LoginScreen(appState: appState, popOnSuccess: false),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email Address'),
      'founder@reelgatha.in',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'secret123',
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign In'));
    await tester.pumpAndSettle();
    expect(appState.userProfile.isGuest, isFalse);
    expect(appState.userProfile.email, 'founder@reelgatha.in');

    // 3. Profile -> Watch History & Notifications -> Mark All Read
    await tester.pumpWidget(
      MaterialApp(key: UniqueKey(), home: ProfileScreen(appState: appState)),
    );
    await tester.pumpAndSettle();
    final profileScroll = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Notifications'),
      200,
      scrollable: profileScroll,
    );
    expect(find.text('Notifications'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        home: WatchHistoryScreen(appState: appState),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Watch History'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        home: VerticalFeedScreen(appState: appState, isActiveTab: true),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('REELS FEED • SWIPE UP'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        home: NotificationsScreen(appState: appState),
      ),
    );
    await tester.pumpAndSettle();
    expect(appState.unreadNotificationCount, greaterThan(0));
    await tester.tap(find.text('Mark all read'));
    await tester.pumpAndSettle();
    expect(appState.unreadNotificationCount, 0);

    // 4. Membership & Purchase History
    await tester.pumpWidget(
      MaterialApp(key: UniqueKey(), home: MembershipScreen(appState: appState)),
    );
    await tester.pumpAndSettle();
    expect(find.text('₹699 / month'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        home: PurchaseHistoryScreen(appState: appState),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No Verified Purchases Yet'), findsOneWidget);

    // 5. Settings & Help Support
    await tester.pumpWidget(
      MaterialApp(key: UniqueKey(), home: SettingsScreen(appState: appState)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Auto-Play Next Episode'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        home: HelpSupportScreen(appState: appState),
      ),
    );
    await tester.pumpAndSettle();
    final supportScroll = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Submit Support Ticket'),
      250,
      scrollable: supportScroll,
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Subject'),
      'Audio sync check',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Describe the issue'),
      'Testing support ticket form validation and persistence.',
    );
    await tester.ensureVisible(find.text('Submit Support Ticket'));
    await tester.tap(find.text('Submit Support Ticket'));
    await tester.pumpAndSettle();
    expect(appState.supportTickets.length, 1);
  });
}
