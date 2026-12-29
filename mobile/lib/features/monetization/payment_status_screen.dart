import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';

/// Displays transparent billing, AdMob SSV, and verification readiness status.
class PaymentStatusScreen extends StatelessWidget {
  const PaymentStatusScreen({super.key, required this.appState});

  final ReelGathaAppState appState;

  @override
  Widget build(BuildContext context) {
    final readiness = appState.monetizationRepository.getReadiness();

    return Scaffold(
      appBar: AppBar(title: const Text('Payment & Verification Status')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _StatusRowCard(
            title: 'Google Play Billing Verification (₹2 Pass & ₹699 Membership)',
            statusLabel: readiness.isPlayBillingConfigured
                ? (readiness.isTestBillingOnly ? 'Test Billing' : 'Live')
                : 'Test Contract Ready',
            isReady: readiness.isPlayBillingConfigured,
            description:
                'One-time ₹${readiness.seriesUnlockPriceInr} (${readiness.seriesPassDurationHours}-hour) series passes and optional ₹${readiness.monthlyMembershipPriceInr}/month subscriptions require Supabase Edge Function receipt verification before granting entitlements.',
          ),
          const SizedBox(height: 12),
          _StatusRowCard(
            title: 'Rewarded Ad Server Verification (AdMob SSV)',
            statusLabel: readiness.isAdMobSsvConfigured
                ? 'Configured'
                : 'Pending Phase 5',
            isReady: readiness.isAdMobSsvConfigured,
            description:
                'Rewards unlock 1 eligible episode only after SSV verification completes, enforcing ${readiness.maxDailyRewardedAds} unlocks/day resetting at midnight Asia/Kolkata. Free episodes never consume quota.',
          ),
          const SizedBox(height: 12),
          _StatusRowCard(
            title: 'Edge Function Entitlement & Subscription Sync',
            statusLabel: readiness.edgeFunctionsConfigured
                ? 'Connected'
                : 'Schema & RPC Ready',
            isReady: true,
            description:
                'PostgreSQL triggers, 24h expiry checks, unique transaction_id & ad_verification_id guards, and renewal/cancellation/refund cascades are defined in Supabase migrations. Zero secret keys are stored in Flutter.',
          ),
        ],
      ),
    );
  }
}

class _StatusRowCard extends StatelessWidget {
  const _StatusRowCard({
    required this.title,
    required this.statusLabel,
    required this.isReady,
    required this.description,
  });

  final String title;
  final String statusLabel;
  final bool isReady;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            isReady
                ? AppColors.goldSurface.withValues(alpha: 0.35)
                : AppColors.charcoalElevated,
            AppColors.charcoalCard,
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isReady ? AppColors.goldBorder : AppColors.borderSubtle,
        ),
      ),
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
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isReady
                      ? AppColors.success.withValues(alpha: 0.14)
                      : AppColors.goldSurface,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: isReady ? AppColors.success : AppColors.goldBright,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(description, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}
