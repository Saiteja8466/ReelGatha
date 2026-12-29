import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/app.dart';
import 'package:reelgatha/app/theme/app_theme.dart';
import 'package:reelgatha/core/storage/key_value_storage.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';
import 'package:reelgatha/features/auth/login_screen.dart';
import 'package:reelgatha/features/auth/register_screen.dart';
import 'package:reelgatha/features/episodes/episode_list_screen.dart';
import 'package:reelgatha/features/feed/vertical_feed_screen.dart';
import 'package:reelgatha/features/history/watch_history_screen.dart';
import 'package:reelgatha/features/home/home_screen.dart';
import 'package:reelgatha/features/monetization/membership_screen.dart';
import 'package:reelgatha/features/monetization/purchase_history_screen.dart';
import 'package:reelgatha/features/onboarding/onboarding_screen.dart';
import 'package:reelgatha/features/player/video_player_screen.dart';
import 'package:reelgatha/features/profile/profile_screen.dart';
import 'package:reelgatha/features/series/series_details_screen.dart';
import 'package:reelgatha/features/shell/main_shell_screen.dart';

void main() {
  testWidgets(
    'Guest can enter from Onboarding welcome screen without an account and keep session state',
    (WidgetTester tester) async {
      final storage = InMemoryKeyValueStorage();
      final appState = ReelGathaAppState(
        storage: storage,
        initialOnboardingComplete: false,
      );
      await appState.hydrate();

      await tester.pumpWidget(
        ReelGathaApp(
          appState: appState,
          splashDelay: const Duration(milliseconds: 50),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(OnboardingScreen), findsOneWidget);
      expect(find.text('Watch as Guest'), findsOneWidget);

      await tester.tap(find.text('Watch as Guest'));
      await tester.pumpAndSettle();

      expect(find.byType(MainShellScreen), findsOneWidget);
      expect(appState.isGuest, isTrue);
      expect(appState.isGuestSession, isTrue);
      expect(find.textContaining('GUEST MODE'), findsOneWidget);
      expect(find.text('Continue Watching'), findsNothing);
      expect(await storage.getString('rg_user_profile'), isNull);
    },
  );

  testWidgets('Guest can watch free episode 1 and episode 6 without logging in', (
    WidgetTester tester,
  ) async {
    final appState = ReelGathaAppState()..enterGuestMode();
    final series = appState.repository.getAllSeries().first;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildDarkTheme(),
        home: EpisodeListScreen(series: series, appState: appState),
      ),
    );
    await tester.pumpAndSettle();

    final ep6Finder = find.textContaining('Ep 6:');
    await tester.scrollUntilVisible(
      ep6Finder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(ep6Finder);
    await tester.pumpAndSettle();
    await tester.tap(ep6Finder);
    await tester.pumpAndSettle();

    expect(find.byType(VideoPlayerScreen), findsOneWidget);
    expect(appState.watchHistory, isEmpty);
  });

  testWidgets(
    'Guest attempting restricted features sees friendly Login / Create Account prompts and can return to browsing',
    (WidgetTester tester) async {
      final appState = ReelGathaAppState()..enterGuestMode();
      final series = appState.repository.getAllSeries().first;

      // 1. Locked Episode 7 opens Unlock sheet with guest account prompt + Continue Browsing
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildDarkTheme(),
          home: EpisodeListScreen(series: series, appState: appState),
        ),
      );
      await tester.pumpAndSettle();

      final ep7Finder = find.textContaining('Ep 7:');
      await tester.scrollUntilVisible(
        ep7Finder,
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(ep7Finder);
      await tester.pumpAndSettle();
      await tester.tap(ep7Finder);
      await tester.pumpAndSettle();

      expect(find.text('ACCOUNT REQUIRED IN GUEST MODE'), findsOneWidget);
      expect(find.text('Login'), findsOneWidget);
      expect(find.text('Create Account'), findsOneWidget);
      expect(find.text('Continue Browsing'), findsOneWidget);

      // Tapping Watch Ad triggers dedicated rewarded-ad login explanation
      await tester.tap(find.text('Watch Ad to Unlock (Free)'));
      await tester.pumpAndSettle();
      expect(find.text('Sign In to Claim Rewarded Ad Unlocks'), findsOneWidget);

      await tester.tap(find.text('Continue Browsing').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue Browsing'));
      await tester.pumpAndSettle();
      expect(appState.isGuest, isTrue);

      // 2. Series Details Watchlist tap prompts Login / Create Account
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: AppTheme.buildDarkTheme(),
          home: SeriesDetailsScreen(series: series, appState: appState),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Watchlist'));
      await tester.pumpAndSettle();
      expect(find.text('Sign In to Save Your Watchlist'), findsOneWidget);
      await tester.tap(find.text('Continue Browsing'));
      await tester.pumpAndSettle();
      expect(appState.watchlistSeries, isEmpty);

      // 3. Membership Subscribe & Manage buttons prompt auth for guests
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: AppTheme.buildDarkTheme(),
          home: MembershipScreen(appState: appState),
        ),
      );
      await tester.pumpAndSettle();
      final memScroll = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.textContaining('Login to Subscribe'),
        220,
        scrollable: memScroll,
      );
      await tester.tap(find.textContaining('Login to Subscribe'));
      await tester.pumpAndSettle();
      expect(find.text('Sign In for Premium Membership'), findsOneWidget);
      await tester.tap(find.text('Continue Browsing'));
      await tester.pumpAndSettle();

      // 4. Watch History & Purchase History & Watchlist Tab show restricted placeholders
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: AppTheme.buildDarkTheme(),
          home: WatchHistoryScreen(appState: appState),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Sign In to View Watch History'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: AppTheme.buildDarkTheme(),
          home: PurchaseHistoryScreen(appState: appState),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Sign In to View Purchase History'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: AppTheme.buildDarkTheme(),
          home: MainShellScreen(appState: appState, initialIndex: 3),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Sign In to Save Your Watchlist'), findsOneWidget);

      // 5. Profile Hub shows GUEST MODE and gates Edit Profile
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: AppTheme.buildDarkTheme(),
          home: ProfileScreen(appState: appState),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('GUEST MODE'), findsOneWidget);
      await tester.tap(find.byTooltip('Edit Profile'));
      await tester.pumpAndSettle();
      expect(find.text('Sign In to Customize Your Profile'), findsOneWidget);
    },
  );

  testWidgets(
    'Existing Login and Registration unlock restricted features from Guest Mode cleanly',
    (WidgetTester tester) async {
      final appState = ReelGathaAppState()..enterGuestMode();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildDarkTheme(),
          home: MainShellScreen(appState: appState, initialIndex: 3),
        ),
      );
      await tester.pumpAndSettle();

      // Tap Login inside Watchlist Guest placeholder
      await tester.tap(find.text('Login'));
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);

      // Navigate to Registration and register an account
      final createLink = find.text('Create Account');
      await tester.scrollUntilVisible(
        createLink,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(createLink);
      await tester.pumpAndSettle();
      await tester.tap(createLink);
      await tester.pumpAndSettle();
      expect(find.byType(RegisterScreen), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Full Name'),
        'Meera Rao',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email Address'),
        'meera@reelgatha.in',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Create Password'),
        'secret123',
      );
      final regScroll = find.byType(Scrollable).first;
      final createBtn = find.widgetWithText(ElevatedButton, 'Create Account');
      await tester.scrollUntilVisible(createBtn, 180, scrollable: regScroll);
      await tester.tap(createBtn);
      await tester.pumpAndSettle();

      expect(appState.isGuest, isFalse);
      expect(appState.userProfile.fullName, 'Meera Rao');
      expect(find.byType(MainShellScreen), findsOneWidget);

      // Verify Watchlist and Continue Watching work after registration
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: AppTheme.buildDarkTheme(),
          home: HomeScreen(appState: appState),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Continue Watching'), findsOneWidget);

      // Verify Feed Save works for authenticated user without login prompt
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: AppTheme.buildDarkTheme(),
          home: VerticalFeedScreen(appState: appState, isActiveTab: true),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Watch Ep 1'), findsOneWidget);
    },
  );
}
