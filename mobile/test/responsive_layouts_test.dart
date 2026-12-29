import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_theme.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';
import 'package:reelgatha/features/auth/login_screen.dart';
import 'package:reelgatha/features/feed/vertical_feed_screen.dart';
import 'package:reelgatha/features/history/watch_history_screen.dart';
import 'package:reelgatha/features/home/home_screen.dart';
import 'package:reelgatha/features/monetization/membership_screen.dart';
import 'package:reelgatha/features/monetization/payment_status_screen.dart';
import 'package:reelgatha/features/monetization/purchase_history_screen.dart';
import 'package:reelgatha/features/onboarding/onboarding_screen.dart';
import 'package:reelgatha/features/profile/profile_screen.dart';
import 'package:reelgatha/features/search/search_screen.dart';
import 'package:reelgatha/features/series/series_details_screen.dart';
import 'package:reelgatha/features/settings/settings_screen.dart';
import 'package:reelgatha/features/shell/main_shell_screen.dart';

/// Verifies key OTT screens render cleanly with zero RenderFlex overflows across
/// small phones (320x568), standard phones (390x844), large phones (430x932),
/// and tablet viewports (820x1180).
void main() {
  const viewports = <String, Size>{
    'Small Android (320x568)': Size(320, 568),
    'Standard Android (390x844)': Size(390, 844),
    'Large Android (430x932)': Size(430, 932),
    'Tablet (820x1180)': Size(820, 1180),
  };

  for (final vp in viewports.entries) {
    testWidgets('No layout overflow on ${vp.key}', (WidgetTester tester) async {
      tester.view.physicalSize = vp.value;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final appState = ReelGathaAppState(initialOnboardingComplete: false);

      final screens = <Widget>[
        OnboardingScreen(appState: appState),
        LoginScreen(appState: appState, popOnSuccess: true),
        HomeScreen(appState: appState),
        VerticalFeedScreen(appState: appState, isActiveTab: true),
        SearchScreen(appState: appState),
        MainShellScreen(appState: appState, initialIndex: 3),
        WatchHistoryScreen(appState: appState),
        PurchaseHistoryScreen(appState: appState),
        ProfileScreen(appState: appState),
        MembershipScreen(appState: appState),
        PaymentStatusScreen(appState: appState),
        SeriesDetailsScreen(
          series: appState.repository.getAllSeries().first,
          appState: appState,
        ),
        SettingsScreen(appState: appState),
      ];

      for (final screen in screens) {
        final List<FlutterErrorDetails> captured = <FlutterErrorDetails>[];
        final prevOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          captured.add(details);
        };
        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            theme: AppTheme.buildDarkTheme(),
            home: screen,
          ),
        );
        await tester.pumpAndSettle();
        FlutterError.onError = prevOnError;
        expect(
          captured,
          isEmpty,
          reason:
              'Unexpected exception on ${screen.runtimeType} at ${vp.key}: ${captured.map((e) => e.toString()).join("\n")}',
        );

        final scrollables = find.byType(Scrollable);
        if (scrollables.evaluate().isNotEmpty && screen is! VerticalFeedScreen) {
          await tester.drag(scrollables.first, const Offset(0, -350));
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason:
                'Unexpected scroll overflow on ${screen.runtimeType} at ${vp.key}',
          );
        }
      }
    });
  }
}
