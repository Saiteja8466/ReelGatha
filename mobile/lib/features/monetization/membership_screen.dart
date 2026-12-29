import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/constants/app_constants.dart';
import 'package:reelgatha/core/widgets/guest_auth_prompt.dart';
import 'package:reelgatha/core/widgets/responsive_center.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';

/// Optional ₹699/month Premium Membership, episode unlock comparison, and cancellation UI.
class MembershipScreen extends StatelessWidget {
  const MembershipScreen({super.key, required this.appState});

  final ReelGathaAppState appState;

  void _showPendingBillingNotice(BuildContext context, String title) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.charcoalCard,
        title: Text(title),
        content: const Text(
          'Google Play Billing and backend receipt verification activate in Phase 5.\n\n'
          'No charges are collected in preview mode, and you are never automatically enrolled into any subscription.',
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

    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final isGuest = appState.isGuest;

        return Scaffold(
          appBar: AppBar(title: const Text('ReelGatha Premium & Plans')),
          body: ResponsiveCenter(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (isGuest) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.goldSurface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.goldBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'GUEST MODE • SIGN IN REQUIRED TO SUBSCRIBE',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                            color: AppColors.goldBright,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'You can compare all unlock options as a guest. Sign in or create a free account before purchasing a ₹${readiness.seriesUnlockPriceInr} pass or ₹${readiness.monthlyMembershipPriceInr}/month membership.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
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
                const SizedBox(height: 18),
                Text(
                  'Compare Unlock Options',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 10),
                const _PlanCompareTile(
                  title: 'Free + Rewarded Ads',
                  price: '₹0',
                  detail:
                      'First 6 episodes free on every series + 10 rewarded ad unlocks per day (midnight IST reset).',
                ),
                _PlanCompareTile(
                  title: 'Single Series Unlock (Introductory)',
                  price: '₹${readiness.seriesUnlockPriceInr} (24h Pass)',
                  detail:
                      '24-hour pass unlocking all episodes of one selected series. Never auto-renews.',
                ),
                _PlanCompareTile(
                  title: 'ReelGatha Premium Membership',
                  price: '₹${readiness.monthlyMembershipPriceInr}/mo',
                  detail:
                      'Ad-free viewing, premium series, premium episodes & early exclusive access.',
                ),
                const SizedBox(height: 14),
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
                        'Renewal & Cancellation UI',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '• Price: ₹${AppConstants.monthlyMembershipPriceInr} INR billed monthly via Google Play Billing.\n'
                        '• Renewal date is shown explicitly before confirming purchase.\n'
                        '• Cancel anytime inside Google Play Subscriptions or Account Settings with zero penalty.\n'
                        '• Refunds and chargebacks sync directly with backend entitlement checks.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () {
                            if (isGuest) {
                              showGuestAuthPrompt(
                                context,
                                appState: appState,
                                feature: GuestRestrictedFeature.membership,
                              );
                            } else {
                              _showPendingBillingNotice(
                                context,
                                'Subscription Cancellation & Management',
                              );
                            }
                          },
                          icon: const Icon(
                            Icons.manage_accounts_outlined,
                            size: 18,
                          ),
                          label: const Text('Manage / Cancel Subscription'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                ElevatedButton.icon(
                  onPressed: () {
                    if (isGuest) {
                      showGuestAuthPrompt(
                        context,
                        appState: appState,
                        feature: GuestRestrictedFeature.membership,
                      );
                    } else {
                      _showPendingBillingNotice(
                        context,
                        'Google Play Billing Not Active Yet',
                      );
                    }
                  },
                  icon: const Icon(Icons.verified_user_outlined),
                  label: Text(
                    isGuest
                        ? 'Login to Subscribe (₹${readiness.monthlyMembershipPriceInr}/mo)'
                        : readiness.isPlayBillingConfigured
                        ? 'Subscribe for ₹${readiness.monthlyMembershipPriceInr}/month'
                        : 'Play Billing Activates in Phase 5',
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PlanCompareTile extends StatelessWidget {
  const _PlanCompareTile({
    required this.title,
    required this.price,
    required this.detail,
  });

  final String title;
  final String price;
  final String detail;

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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Text(
                  price,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.goldBright,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(detail, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
