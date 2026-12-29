import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_theme.dart';
import 'package:reelgatha/core/network/backend_api_client.dart';
import 'package:reelgatha/core/network/live_app_state.dart';
import 'package:reelgatha/core/storage/key_value_storage.dart';
import 'package:reelgatha/data/repositories/backend_catalog_repository.dart';
import 'package:reelgatha/domain/monetization/entitlement_evaluator.dart';
import 'package:reelgatha/features/auth/login_screen.dart';
import 'package:reelgatha/features/monetization/membership_screen.dart';
import 'package:reelgatha/features/monetization/razorpay_checkout_sheet.dart';
import 'package:reelgatha/features/wallet/wallet_rewards_screen.dart';

void main() {
  group('Flutter Live Backend Integration (API, Wallet, Razorpay, Streams)', () {
    late int mockWalletCoins;
    late bool checkedInToday;
    late bool membershipActive;
    late bool membershipCancelled;
    late bool passActive;
    late List<Map<String, dynamic>> walletTxs;

    LiveReelGathaAppState buildLiveState() {
      mockWalletCoins = 25;
      checkedInToday = false;
      membershipActive = false;
      membershipCancelled = false;
      passActive = false;
      walletTxs = <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'tx_w_1',
          'txType': 'admin_credit',
          'coinsDelta': 25,
          'balanceAfter': 25,
          'description': 'Welcome bonus coins',
          'createdAt': '2026-12-29T10:00:00.000Z',
        },
      ];

      http.Response jsonRes(Object data, int status) => http.Response.bytes(
        utf8.encode(jsonEncode(data)),
        status,
        headers: const <String, String>{
          'content-type': 'application/json; charset=utf-8',
        },
      );

      final mockHttp = MockClient((req) async {
        final path = req.url.path;
        if (path == '/api/v1/catalog/bootstrap') {
          return jsonRes(
            <String, dynamic>{
              'genres': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 'genre_thriller',
                  'slug': 'thriller',
                  'name_en': 'Thriller',
                  'name_te': 'థ్రిల్లర్',
                  'name_hi': 'थ्रिलर',
                  'color_hex': '#F97316',
                },
              ],
              'allSeries': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 'series_live_1',
                  'title': 'Guntur Live Mystery',
                  'titleTe': 'గుంటూరు మిస్టరీ',
                  'titleHi': 'गुंटूर रहस्य',
                  'description': 'Live series published from Admin Console.',
                  'genreId': 'genre_thriller',
                  'genreName': 'Thriller',
                  'languageCode': 'te',
                  'totalEpisodes': 10,
                  'freeEpisodesCount': 6,
                  'seriesPriceInr': 2,
                  'isFeatured': true,
                  'isPopular': true,
                  'isRecentlyAdded': true,
                  'isTrending': true,
                  'isRecommended': true,
                  'viewCount': 125000,
                  'rating': 4.9,
                },
              ],
              'continueWatching': <dynamic>[],
            },
            200,
          );
        }

        if (path == '/api/v1/catalog/series/series_live_1') {
          return jsonRes(
            <String, dynamic>{
              'series': <String, dynamic>{
                'id': 'series_live_1',
                'castInfo': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'name': 'Sai Kiran',
                    'role': 'Lead',
                    'characterName': 'Inspector Ravi',
                  },
                ],
              },
              'seasons': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 'series_live_1_s1',
                  'series_id': 'series_live_1',
                  'season_number': 1,
                  'title': 'Season 1',
                },
              ],
              'episodes': List<Map<String, dynamic>>.generate(10, (i) {
                final epNum = i + 1;
                return <String, dynamic>{
                  'id': 'series_live_1_ep_$epNum',
                  'seriesId': 'series_live_1',
                  'episodeNumber': epNum,
                  'title': 'Ep $epNum: Suspense',
                  'description': 'Vertical cliffhanger',
                  'durationSeconds': 95,
                  'accessRule': epNum <= 6 ? 'free' : 'standard',
                };
              }),
              'pagination': <String, dynamic>{
                'page': 1,
                'limit': 15,
                'total': 10,
                'hasMore': false,
              },
            },
            200,
          );
        }

        if (path == '/api/v1/auth/login') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          if (body['password'] != 'Correct!1234') {
            return jsonRes(
              <String, dynamic>{
                'error': <String, dynamic>{
                  'code': 'INVALID_CREDENTIALS',
                  'message': 'Invalid email or password.',
                },
              },
              401,
            );
          }
          return jsonRes(
            <String, dynamic>{
              'accessToken': 'jwt_access_test_1',
              'refreshToken': 'jwt_refresh_test_1',
              'user': <String, dynamic>{
                'id': 'usr_1',
                'email': body['email'],
                'fullName': 'Live Tester',
                'preferredLanguage': 'te',
                'avatarIndex': 1,
              },
            },
            200,
          );
        }

        if (path == '/api/v1/wallet/summary') {
          return jsonRes(
            <String, dynamic>{
              'balanceCoins': mockWalletCoins,
              'lifetimeEarnedCoins': mockWalletCoins,
              'lifetimeSpentCoins': 0,
              'coinUnlockCost': 30,
              'dailyCheckinCoins': 15,
              'checkedInToday': checkedInToday,
              'referralCode': 'RGLIVE1',
              'referralsCompleted': 1,
              'hasAppliedReferral': false,
              'transactions': walletTxs,
            },
            200,
          );
        }

        if (path == '/api/v1/wallet/checkin') {
          checkedInToday = true;
          mockWalletCoins += 15;
          walletTxs.insert(0, <String, dynamic>{
            'id': 'tx_chk_1',
            'txType': 'reward_checkin',
            'coinsDelta': 15,
            'balanceAfter': mockWalletCoins,
            'description': 'Daily IST Check-In',
            'createdAt': '2026-12-29T10:05:00.000Z',
          });
          return jsonRes(
            <String, dynamic>{
              'balanceCoins': mockWalletCoins,
              'coinsAwarded': 15,
            },
            201,
          );
        }

        if (path == '/api/v1/wallet/apply-referral') {
          mockWalletCoins += 25;
          return jsonRes(
            <String, dynamic>{
              'applied': true,
              'coinsAwarded': 25,
              'balanceCoins': mockWalletCoins,
            },
            201,
          );
        }

        if (path == '/api/v1/wallet/unlock-episode') {
          mockWalletCoins -= 30;
          return jsonRes(
            <String, dynamic>{
              'unlocked': true,
              'coinsSpent': 30,
              'balanceCoins': mockWalletCoins,
            },
            201,
          );
        }

        if (path == '/api/v1/monetization/summary') {
          return jsonRes(
            <String, dynamic>{
              'razorpayMode': 'sandbox_local',
              'activeMembership': membershipActive
                  ? <String, dynamic>{
                      'id': 'sub_live_1',
                      'planCode': 'reelgatha_premium_monthly_699',
                      'status': membershipCancelled ? 'cancelled' : 'active',
                      'currentPeriodEnd': DateTime.now()
                          .toUtc()
                          .add(const Duration(days: 30))
                          .toIso8601String(),
                      'autoRenew': !membershipCancelled,
                      'pricePaise': 69900,
                      'provider': 'razorpay',
                    }
                  : null,
              'activeSeriesPasses': passActive
                  ? (() {
                      final issued = DateTime.now().toUtc();
                      return <Map<String, dynamic>>[
                        <String, dynamic>{
                          'id': 'pass_live_1',
                          'seriesId': 'series_live_1',
                          'purchasedAt': issued.toIso8601String(),
                          'expiresAt': issued
                              .add(const Duration(hours: 24))
                              .toIso8601String(),
                        },
                      ];
                    })()
                  : <dynamic>[],
              'transactions': <dynamic>[],
            },
            200,
          );
        }

        if (path == '/api/v1/payments/razorpay/create-order') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          final isPass = body['productType'] == 'series_pass';
          return jsonRes(
            <String, dynamic>{
              'transactionId': isPass ? 'tx_pass_1' : 'tx_sub_1',
              'orderId': isPass ? 'order_pass_200' : 'order_sub_69900',
              'amountPaise': isPass ? 200 : 69900,
              'currency': 'INR',
              'keyId': 'rzp_test_sandbox_local',
              'razorpayMode': 'sandbox_local',
              'isSandbox': true,
              'productType': body['productType'],
              'productId': isPass ? 'series_pass_series_live_1' : 'reelgatha_premium_monthly_699',
              'productName': isPass ? 'Guntur Live Mystery — 24h Pass' : 'ReelGatha Gold Monthly',
              'description': 'Server verified Razorpay test order',
            },
            201,
          );
        }

        if (path == '/api/v1/payments/razorpay/sandbox-complete') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          if (body['razorpay_order_id'] == 'order_pass_200') {
            passActive = true;
          } else {
            membershipActive = true;
          }
          return jsonRes(<String, dynamic>{'status': 'verified'}, 200);
        }

        if (path == '/api/v1/subscriptions/cancel') {
          membershipCancelled = true;
          return jsonRes(
            <String, dynamic>{'status': 'cancelled', 'autoRenew': false},
            200,
          );
        }

        if (path == '/api/v1/episodes/series_live_1_ep_1/playback-session') {
          return jsonRes(
            <String, dynamic>{
              'authorized': true,
              'hasVideoMedia': true,
              'reason': 'free_episode',
              'streamUrl': 'http://localhost:4000/api/v1/streams/play/series_live_1_ep_1?token=signed',
            },
            200,
          );
        }

        if (path == '/api/v1/watchlist' || path == '/api/v1/watch/history') {
          return jsonRes(<String, dynamic>{'items': <dynamic>[]}, 200);
        }

        return jsonRes(<String, dynamic>{'ok': true}, 200);
      });

      final client = BackendApiClient(
        baseUrl: 'http://127.0.0.1:4000',
        httpClient: mockHttp,
      );
      return LiveReelGathaAppState(
        apiClient: client,
        backendCatalog: BackendCatalogRepository(apiClient: client),
        backendVideoStream: BackendVideoStreamRepository(apiClient: client),
        persistentStorage: InMemoryKeyValueStorage(),
      );
    }

    test('hydrates live series, cast/seasons, wallet coins, Razorpay pass & membership, and stream URLs', () async {
      final state = buildLiveState();
      await state.hydrate();

      expect(state.isBackendOnline, isTrue);
      expect(state.backendCatalog.getAllSeries().first.id, 'series_live_1');

      final epPage = await state.repository.fetchEpisodesPage(
        seriesId: 'series_live_1',
        page: 1,
        pageSize: 15,
      );
      expect(epPage.items.length, 10);
      expect(state.seriesExtras('series_live_1')?.castInfo.first.name, 'Sai Kiran');
      expect(state.seriesExtras('series_live_1')?.seasons.first.title, 'Season 1');

      await expectLater(
        state.signInPreview(email: 'live@reelgatha.test', password: 'wrong'),
        throwsA(isA<BackendApiException>()),
      );
      expect(state.isAuthenticated, isFalse);

      await state.signInPreview(email: 'live@reelgatha.test', password: 'Correct!1234');
      expect(state.isAuthenticated, isTrue);
      expect(state.walletSummary.balanceCoins, 25);

      final checkinCoins = await state.claimDailyCheckin();
      expect(checkinCoins, 15);
      expect(state.walletSummary.balanceCoins, 40);

      final series = state.backendCatalog.getAllSeries().first;
      final ep7 = epPage.items[6];
      expect(
        EntitlementEvaluator.isUnlocked(state.evaluateEpisodeEntitlement(series, ep7)),
        isFalse,
      );

      await state.unlockEpisodeWithCoins(ep7);
      expect(state.walletSummary.balanceCoins, 10);
      expect(
        EntitlementEvaluator.isUnlocked(state.evaluateEpisodeEntitlement(series, ep7)),
        isTrue,
      );

      final pb = await state.videoStreamRepository.resolvePlayback(
        series: series,
        episode: epPage.items.first,
        isGuest: true,
        entitlementStatus: EpisodeEntitlementStatus.free,
      );
      expect(pb.isCloudflareLive, isTrue);
      expect(pb.signedHlsUrl, contains('streams/play/series_live_1_ep_1?token=signed'));
    });

    testWidgets('WalletRewardsScreen, LoginScreen error handling & RazorpayCheckoutSheet work interactively', (tester) async {
      final state = buildLiveState();
      await state.hydrate();

      // 1. Wrong password shows clear error banner on LoginScreen
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildDarkTheme(),
          home: LoginScreen(appState: state),
        ),
      );
      await tester.enterText(find.byType(TextFormField).at(0), 'live@reelgatha.test');
      await tester.enterText(find.byType(TextFormField).at(1), 'BadPass123');
      final signInBtn = find.widgetWithText(ElevatedButton, 'Sign In');
      await tester.ensureVisible(signInBtn);
      await tester.tap(signInBtn);
      await tester.pumpAndSettle();
      expect(find.textContaining('Invalid email or password'), findsOneWidget);

      // Sign in with valid password cleanly
      await state.signInPreview(email: 'live@reelgatha.test', password: 'Correct!1234');

      // 2. Wallet & Rewards screen shows balance and daily check-in increments coins
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildDarkTheme(),
          home: WalletRewardsScreen(appState: state),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('25 Coins'), findsOneWidget);
      await tester.tap(find.textContaining('Claim Daily Check-In'));
      await tester.pumpAndSettle();
      expect(find.text('40 Coins'), findsOneWidget);

      // 3. RazorpayCheckoutSheet completes ₹2 series pass cleanly via sandbox verification
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildDarkTheme(),
          home: Builder(
            builder: (ctx) => Scaffold(
              body: ElevatedButton(
                onPressed: () => showRazorpayCheckoutSheet(
                  ctx,
                  appState: state,
                  productType: 'series_pass',
                  seriesId: 'series_live_1',
                ),
                child: const Text('Pay ₹2'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Pay ₹2'));
      await tester.pumpAndSettle();
      expect(find.textContaining('₹2 INR • Order order_pass_200'), findsOneWidget);
      await tester.tap(find.text('Complete Test Payment (₹2)'));
      await tester.pumpAndSettle();
      expect(state.hasActiveSeriesPass('series_live_1'), isTrue);
      expect(state.hasActiveMembership, isFalse);

      // 4. MembershipScreen subscribes for ₹699 via RazorpayCheckoutSheet & cancels cleanly
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildDarkTheme(),
          home: MembershipScreen(appState: state),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Subscribe with Razorpay (₹699/month)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Complete Test Payment (₹699)'));
      await tester.pumpAndSettle();
      expect(state.hasActiveMembership, isTrue);

      await state.cancelSubscriptionWithBackend();
      expect(state.membership.autoRenew, isFalse);
      expect(state.hasActiveMembership, isTrue);
    });
  });
}
