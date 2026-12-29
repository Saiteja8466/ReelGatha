import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/app.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';
import 'package:reelgatha/features/auth/forgot_password_screen.dart';
import 'package:reelgatha/features/auth/login_screen.dart';
import 'package:reelgatha/features/auth/otp_verification_screen.dart';
import 'package:reelgatha/features/episodes/episode_list_screen.dart';
import 'package:reelgatha/features/feed/vertical_feed_screen.dart';
import 'package:reelgatha/features/history/watch_history_screen.dart';
import 'package:reelgatha/features/monetization/membership_screen.dart';
import 'package:reelgatha/features/monetization/purchase_history_screen.dart';
import 'package:reelgatha/features/notifications/notifications_screen.dart';
import 'package:reelgatha/features/onboarding/onboarding_screen.dart';
import 'package:reelgatha/features/player/video_player_screen.dart';
import 'package:reelgatha/features/profile/edit_profile_screen.dart';
import 'package:reelgatha/features/profile/profile_screen.dart';
import 'package:reelgatha/features/search/search_screen.dart';
import 'package:reelgatha/features/series/series_details_screen.dart';
import 'package:reelgatha/features/settings/settings_screen.dart';
import 'package:reelgatha/features/support/help_support_screen.dart';
import 'package:reelgatha/features/support/legal_document_screen.dart';

void main() {
  testWidgets('Splash -> Onboarding (4 slides + genres) -> Home flow works', (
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

    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.text('Binge Short Indian Dramas Anywhere'), findsOneWidget);
    expect(find.text('Watch as Guest'), findsOneWidget);

    // Step through slides 1 -> 2 -> 3 -> 4
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('First 6 Episodes Free on Every Series'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Choose Your Preferred Language'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Pick Your Favourite Genres'), findsOneWidget);

    await tester.tap(find.text('Watch as Guest'));
    await tester.pumpAndSettle();

    expect(appState.hasCompletedOnboarding, isTrue);
    expect(appState.isGuest, isTrue);
    expect(find.text('Continue Watching'), findsNothing);
    expect(find.textContaining('GUEST MODE'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Popular Dramas'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Popular Dramas'), findsOneWidget);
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

  testWidgets('Auth (Login, Forgot Password, OTP) & Feed interactions work', (
    WidgetTester tester,
  ) async {
    final appState = ReelGathaAppState();

    // Login -> Forgot Password -> OTP
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        home: LoginScreen(appState: appState, popOnSuccess: false),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Continue with Google'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(key: UniqueKey(), home: ForgotPasswordScreen(appState: appState)),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'user@reelgatha.in');
    await tester.tap(find.text('Send Recovery Link'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Preview confirmation:'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        home: OtpVerificationScreen(appState: appState),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, '6-Digit OTP Code'),
      '654321',
    );
    await tester.tap(find.text('Verify OTP'));
    await tester.pumpAndSettle();
    expect(appState.userProfile.isGuest, isFalse);

    // Vertical Feed: Follow creator + Like + Share sheet
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        home: VerticalFeedScreen(appState: appState, isActiveTab: true),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Follow'), findsOneWidget);
    await tester.tap(find.text('Follow'));
    await tester.pumpAndSettle();
    expect(find.text('Following'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.favorite_border_rounded));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
  });

  testWidgets('Search, History, Notifications, Profile, Membership, Settings & Legal work', (
    WidgetTester tester,
  ) async {
    final appState = ReelGathaAppState();
    await appState.signInPreview(
      email: 'viewer@reelgatha.in',
      password: 'password123',
    );

    // Search suggestions & live query
    await tester.pumpWidget(
      MaterialApp(key: UniqueKey(), home: SearchScreen(appState: appState)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Trending Now'), findsOneWidget);
    await tester.tap(find.text('Charminar'));
    await tester.pumpAndSettle();
    expect(find.text('The Charminar Cipher'), findsOneWidget);

    // Watch History single removal
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        home: WatchHistoryScreen(appState: appState),
      ),
    );
    await tester.pumpAndSettle();
    final beforeCount = appState.watchHistory.length;
    await tester.tap(find.byTooltip('Remove from history').first);
    await tester.pumpAndSettle();
    expect(appState.watchHistory.length, beforeCount - 1);

    // Notifications category filter & mark all read
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        home: NotificationsScreen(appState: appState),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Membership'));
    await tester.pumpAndSettle();
    expect(find.text('Optional ₹699/mo Premium Plan Info'), findsOneWidget);
    await tester.tap(find.text('Mark all read'));
    await tester.pumpAndSettle();
    expect(appState.unreadNotificationCount, 0);

    // Edit Profile
    await tester.pumpWidget(
      MaterialApp(key: UniqueKey(), home: EditProfileScreen(appState: appState)),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Display Name'),
      'Aarav Sharma',
    );
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();
    expect(appState.userProfile.fullName, 'Aarav Sharma');

    // Profile Hub
    await tester.pumpWidget(
      MaterialApp(key: UniqueKey(), home: ProfileScreen(appState: appState)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Favourite Genres'), findsOneWidget);

    // Membership compare plans
    await tester.pumpWidget(
      MaterialApp(key: UniqueKey(), home: MembershipScreen(appState: appState)),
    );
    await tester.pumpAndSettle();
    expect(find.text('₹699 / month'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Manage / Cancel Subscription'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Manage / Cancel Subscription'), findsOneWidget);

    // Purchase History
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        home: PurchaseHistoryScreen(appState: appState),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No Verified Purchases Yet'), findsOneWidget);

    // Settings & Legal Documents & Support
    await tester.pumpWidget(
      MaterialApp(key: UniqueKey(), home: SettingsScreen(appState: appState)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Pure Black AMOLED Background'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        home: const LegalDocumentScreen(
          documentType: LegalDocumentType.privacyPolicy,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Privacy Policy'), findsOneWidget);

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
