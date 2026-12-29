import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/constants/app_constants.dart';
import 'package:reelgatha/core/network/live_app_state.dart';
import 'package:reelgatha/core/widgets/guest_auth_prompt.dart';
import 'package:reelgatha/data/models/episode_model.dart';
import 'package:reelgatha/data/models/series_model.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';
import 'package:reelgatha/features/auth/login_screen.dart';
import 'package:reelgatha/features/auth/register_screen.dart';
import 'package:reelgatha/features/monetization/membership_screen.dart';
import 'package:reelgatha/features/monetization/payment_status_screen.dart';
import 'package:reelgatha/features/monetization/razorpay_checkout_sheet.dart';

/// Shows a Phase 1 episode preview modal for free episodes before Phase 4 video player wiring.
void showEpisodePreviewModal(
  BuildContext context, {
  required SeriesModel series,
  required EpisodeModel episode,
}) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.charcoalCard,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'FREE EPISODE • PHASE 1 PREVIEW',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: AppColors.success,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                series.title,
                style: Theme.of(sheetContext).textTheme.bodyMedium,
              ),
              const SizedBox(height: 4),
              Text(
                episode.title,
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.obsidian,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.goldBorder),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.smart_display_rounded,
                      size: 44,
                      color: AppColors.goldBright,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Vertical 9:16 Player Ready for Phase 4',
                      style: Theme.of(sheetContext).textTheme.titleMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Duration: ${episode.formattedDuration} • Asset: ${episode.videoAssetId}\n'
                      'Cloudflare Stream adaptive HLS playback and resume-watching connect in Phase 4.',
                      style: Theme.of(sheetContext).textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                episode.description,
                style: Theme.of(sheetContext).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Shows unlock options for locked episodes, requiring authentication when in Guest Mode.
void showUnlockOptionsSheet(
  BuildContext context, {
  required SeriesModel series,
  required EpisodeModel episode,
  required ReelGathaAppState appState,
}) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.charcoalCard,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) {
      Future<void> promptGuestForFeature(
        GuestRestrictedFeature feature,
      ) async {
        await showGuestAuthPrompt(
          sheetContext,
          appState: appState,
          feature: feature,
        );
        if (appState.isAuthenticated && sheetContext.mounted) {
          Navigator.of(sheetContext).pop();
        }
      }

      void showServerVerificationRequiredDialog(
        String title,
        String body,
      ) {
        showDialog<void>(
          context: sheetContext,
          builder: (dialogContext) => AlertDialog(
            backgroundColor: AppColors.charcoalCard,
            title: Text(title),
            content: Text(body),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                  Navigator.of(sheetContext).push(
                    MaterialPageRoute<void>(
                      builder: (_) => PaymentStatusScreen(appState: appState),
                    ),
                  );
                },
                child: const Text('Verification Status'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }

      return ListenableBuilder(
        listenable: appState,
        builder: (context, _) {
          final isGuest = appState.isGuest;
          final readiness = appState.monetizationRepository.getReadiness();
          final remainingAds = appState.remainingAdUnlocksToday;

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: AppColors.borderSubtle,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      const Icon(
                        Icons.lock_outline_rounded,
                        color: AppColors.goldBright,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Unlock ${episode.title}',
                          style: Theme.of(sheetContext).textTheme.titleLarge,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: () => Navigator.of(sheetContext).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Episodes 1–${series.freeEpisodesCount} are free for everyone. Episode ${episode.episodeNumber} requires one of the verified unlock options below:',
                    style: Theme.of(sheetContext).textTheme.bodyMedium,
                  ),
                  if (isGuest) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.goldSurface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.goldBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'ACCOUNT REQUIRED IN GUEST MODE',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.7,
                              color: AppColors.goldBright,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Sign in or create a free account to claim rewarded-ad unlocks, purchase a ₹${series.seriesPriceInr} 24-hour series pass, or subscribe to Premium.',
                            style: Theme.of(sheetContext).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: () async {
                                    final ok = await Navigator.of(sheetContext)
                                        .push<bool>(
                                          MaterialPageRoute<bool>(
                                            builder: (_) => LoginScreen(
                                              appState: appState,
                                              popOnSuccess: true,
                                            ),
                                          ),
                                        );
                                    if ((ok == true ||
                                            appState.isAuthenticated) &&
                                        sheetContext.mounted) {
                                      Navigator.of(sheetContext).pop();
                                    }
                                  },
                                  child: const Text('Login'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () async {
                                    final ok = await Navigator.of(sheetContext)
                                        .push<bool>(
                                          MaterialPageRoute<bool>(
                                            builder: (_) => RegisterScreen(
                                              appState: appState,
                                              popOnSuccess: true,
                                            ),
                                          ),
                                        );
                                    if ((ok == true ||
                                            appState.isAuthenticated) &&
                                        sheetContext.mounted) {
                                      Navigator.of(sheetContext).pop();
                                    }
                                  },
                                  child: const Text('Create Account'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          TextButton(
                            onPressed: () => Navigator.of(sheetContext).pop(),
                            child: const Text(
                              'Continue Browsing',
                              style: TextStyle(color: AppColors.textSecondary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  _OptionCard(
                    icon: Icons.ondemand_video_rounded,
                    title: 'Watch Ad to Unlock (Free)',
                    subtitle: isGuest
                        ? '1 verified rewarded ad = 1 episode unlocked. Up to ${AppConstants.maxRewardedAdsPerDay}/day (resets midnight IST).'
                        : '1 verified rewarded ad unlocks this episode ($remainingAds/${AppConstants.maxRewardedAdsPerDay} remaining today • resets midnight IST).',
                    badge: isGuest ? 'SIGN IN' : 'ADMOB SSV',
                    onTap: () async {
                      if (isGuest) {
                        await promptGuestForFeature(
                          GuestRestrictedFeature.rewardedAdUnlock,
                        );
                        return;
                      }
                      final res = await appState.requestRewardedAdUnlock(
                        series: series,
                        episode: episode,
                        adVerificationId: appState is LiveReelGathaAppState
                            ? 'ad_${episode.id}_${DateTime.now().millisecondsSinceEpoch}'
                            : 'pending_ssv_${episode.id}',
                      );
                      if (!sheetContext.mounted) return;
                      if (res.isVerified) {
                        Navigator.of(sheetContext).pop();
                        ScaffoldMessenger.of(sheetContext).showSnackBar(
                          SnackBar(content: Text(res.message)),
                        );
                        return;
                      }
                      showServerVerificationRequiredDialog(
                        'Server-Side Ad Verification Required',
                        res.message,
                      );
                    },
                  ),
                  if (appState is LiveReelGathaAppState && !isGuest) ...[
                    const SizedBox(height: 10),
                    _OptionCard(
                      icon: Icons.monetization_on_outlined,
                      title: 'Unlock with ${appState.walletSummary.coinUnlockCost} Wallet Coins',
                      subtitle:
                          'Available balance: ${appState.walletSummary.balanceCoins} coins • Instant permanent episode unlock.',
                      badge: '${appState.walletSummary.balanceCoins} COINS',
                      onTap: () async {
                        try {
                          await appState.unlockEpisodeWithCoins(episode);
                          if (!sheetContext.mounted) return;
                          Navigator.of(sheetContext).pop();
                          ScaffoldMessenger.of(sheetContext).showSnackBar(
                            const SnackBar(
                              content: Text('Episode unlocked using ReelGatha Coins!'),
                            ),
                          );
                        } catch (e) {
                          if (!sheetContext.mounted) return;
                          showServerVerificationRequiredDialog(
                            'Coin Unlock Unavailable',
                            e.toString(),
                          );
                        }
                      },
                    ),
                  ],
                  const SizedBox(height: 10),
                  _OptionCard(
                    icon: Icons.workspace_premium_rounded,
                    title:
                        '₹${series.seriesPriceInr} Series Pass • 24 Hours',
                    subtitle:
                        'One-time ₹${series.seriesPriceInr} unlocks all ${series.totalEpisodes} episodes in this series for 24 hours. No recurring billing; renew after expiry.',
                    badge: isGuest ? 'SIGN IN' : '24H PASS',
                    onTap: () async {
                      if (isGuest) {
                        await promptGuestForFeature(
                          GuestRestrictedFeature.seriesPurchase,
                        );
                        return;
                      }
                      if (appState is LiveReelGathaAppState) {
                        final paid = await showRazorpayCheckoutSheet(
                          sheetContext,
                          appState: appState,
                          productType: 'series_pass',
                          seriesId: series.id,
                          titleOverride: '₹${series.seriesPriceInr} 24h Series Pass',
                        );
                        if (paid && sheetContext.mounted) {
                          Navigator.of(sheetContext).pop();
                          ScaffoldMessenger.of(sheetContext).showSnackBar(
                            const SnackBar(
                              content: Text('24-Hour Series Pass activated via Razorpay!'),
                            ),
                          );
                        }
                        return;
                      }
                      final res = await appState.requestSeriesPassPurchase(
                        series: series,
                        purchaseToken: 'pending_play_token',
                        providerTransactionId: 'pending_tx_${series.id}',
                      );
                      if (!sheetContext.mounted) return;
                      showServerVerificationRequiredDialog(
                        'Play Billing & Edge Function Required',
                        res.message,
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  _OptionCard(
                    icon: Icons.diamond_outlined,
                    title:
                        'Optional Membership — ₹${readiness.monthlyMembershipPriceInr}/month',
                    subtitle:
                        'Ad-free viewing & all eligible premium episodes across all series. Separate plan; cancel anytime.',
                    badge: isGuest ? 'SIGN IN' : 'MEMBERSHIP',
                    onTap: () {
                      if (isGuest) {
                        promptGuestForFeature(
                          GuestRestrictedFeature.membership,
                        );
                        return;
                      }
                      Navigator.of(sheetContext).pop();
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => MembershipScreen(appState: appState),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.obsidian,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.borderSubtle),
                    ),
                    child: Text(
                      isGuest
                          ? 'Guest viewers can watch episodes 1–${series.freeEpisodesCount} free without creating an account.'
                          : 'Test billing mode: Purchases and rewarded ad unlocks are verified strictly on Supabase Edge Functions; client callbacks never grant unlocks alone.',
                      style: Theme.of(sheetContext).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

class _OptionCard extends StatelessWidget {
  const _OptionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.badge,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String badge;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.charcoalElevated,
              AppColors.charcoalCard,
            ],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.goldBorder),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.goldSurface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.goldBorder),
              ),
              child: Icon(icon, color: AppColors.goldBright, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.goldSurface,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppColors.goldBorder),
                        ),
                        child: Text(
                          badge,
                          style: const TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.goldBright,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
