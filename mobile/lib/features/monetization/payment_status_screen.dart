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
            title: 'Google Play Billing Verification',
            statusLabel: readiness.isPlayBillingConfigured
                ? 'Configured'
                : 'Pending Phase 5',
            isReady: readiness.isPlayBillingConfigured,
            description:
                'Purchases (₹${readiness.seriesUnlockPriceInr} series unlock and optional ₹${readiness.monthlyMembershipPriceInr}/mo membership) are verified server-side against Google Play Developer API before unlocking content.',
          ),
          const SizedBox(height: 12),
          _StatusRowCard(
            title: 'Rewarded Ad Server Verification (AdMob SSV)',
            statusLabel: readiness.isAdMobSsvConfigured
                ? 'Configured'
                : 'Pending Phase 5',
            isReady: readiness.isAdMobSsvConfigured,
            description:
                'Rewards grant 1 permanent episode unlock only after ad completion is verified server-side, enforcing ${readiness.maxDailyRewardedAds} unlocks/day resetting at midnight Asia/Kolkata.',
          ),
          const SizedBox(height: 12),
          const _StatusRowCard(
            title: 'Duplicate Transaction & Refund Guard',
            statusLabel: 'Schema Ready',
            isReady: true,
            description:
                'PostgreSQL unique constraints on (provider, provider_transaction_id) and ad_verification_id prevent duplicate credits, and refund webhooks revoke access cleanly.',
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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.charcoalCard,
        borderRadius: BorderRadius.circular(16),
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
