import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/constants/app_constants.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';

/// Optional ₹699/month Premium Membership disclosure & Play Billing readiness page.
class MembershipScreen extends StatelessWidget {
  const MembershipScreen({super.key, required this.appState});

  final ReelGathaAppState appState;

  void _showPendingBillingNotice(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.charcoalCard,
        title: const Text('Google Play Billing Not Active Yet'),
        content: const Text(
          'Optional ReelGatha Premium (₹699/month) connects to Google Play Billing and backend receipt verification in Phase 5.\n\n'
          'No charges are collected during preview mode, and you are never auto-enrolled.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Understood'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final readiness = appState.monetizationRepository.getReadiness();

    return Scaffold(
      appBar: AppBar(title: const Text('ReelGatha Premium')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.goldSurface, AppColors.charcoalCard],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.goldBright, width: 1.2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'OPTIONAL MEMBERSHIP',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                    color: AppColors.goldBright,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '₹${readiness.monthlyMembershipPriceInr} / month',
                  style: Theme.of(context).textTheme.displaySmall,
                ),
                const SizedBox(height: 6),
                Text(
                  'Completely optional monthly plan. Every series still includes 6 free episodes and rewarded ad unlocks without subscribing.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Configurable Member Benefits',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          const _BenefitTile(
            icon: Icons.block_rounded,
            title: 'Ad-Free Viewing',
            subtitle:
                'Removes feed, native, and episode-break advertisements while active.',
          ),
          const _BenefitTile(
            icon: Icons.workspace_premium_rounded,
            title: 'All Premium Series & Episodes',
            subtitle:
                'Instant access to every episode across participating ReelGatha originals.',
          ),
          const _BenefitTile(
            icon: Icons.auto_awesome_rounded,
            title: 'Exclusive Content',
            subtitle: 'Early premiere access to upcoming Indian short dramas.',
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.charcoalCard,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Renewal & Cancellation Disclosure',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  '• Price: ₹${AppConstants.monthlyMembershipPriceInr} INR billed monthly via Google Play Billing.\n'
                  '• Renewal date is shown explicitly before confirming purchase.\n'
                  '• Cancel anytime inside Google Play Subscriptions or Account Settings with zero penalty.\n'
                  '• Access is verified server-side; refunds revoke membership immediately.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: () => _showPendingBillingNotice(context),
            icon: const Icon(Icons.verified_user_outlined),
            label: Text(
              readiness.isPlayBillingConfigured
                  ? 'Subscribe for ₹${readiness.monthlyMembershipPriceInr}/month'
                  : 'Play Billing Activates in Phase 5',
            ),
          ),
        ],
      ),
    );
  }
}

class _BenefitTile extends StatelessWidget {
  const _BenefitTile({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.charcoalCard,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.borderSubtle),
        ),
        child: Row(
          children: [
            Icon(icon, color: AppColors.goldBright),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 2),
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
