import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/constants/app_constants.dart';
import 'package:reelgatha/core/network/live_app_state.dart';
import 'package:reelgatha/core/widgets/cinema_ui.dart';
import 'package:reelgatha/core/widgets/guest_auth_prompt.dart';
import 'package:reelgatha/core/widgets/responsive_center.dart';
import 'package:reelgatha/data/models/account_models.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';
import 'package:reelgatha/features/monetization/payment_status_screen.dart';
import 'package:reelgatha/features/monetization/razorpay_checkout_sheet.dart';

/// Optional ₹699/month Premium Membership, status, recurring disclosures, and cancellation UI.
class MembershipScreen extends StatefulWidget {
  const MembershipScreen({super.key, required this.appState});

  final ReelGathaAppState appState;

  @override
  State<MembershipScreen> createState() => _MembershipScreenState();
}

class _MembershipScreenState extends State<MembershipScreen> {
  bool _consentAccepted = false;

  String _formatDate(DateTime date) {
    const months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final local = date.toLocal();
    return '${local.day} ${months[local.month - 1]} ${local.year}';
  }

  String _statusLabel(MembershipSubscriptionModel sub, DateTime now) {
    return switch (sub.status) {
      MembershipStatus.none => 'NOT SUBSCRIBED',
      MembershipStatus.active =>
        sub.isActiveAt(now) ? 'ACTIVE' : 'EXPIRED',
      MembershipStatus.gracePeriod => 'GRACE PERIOD',
      MembershipStatus.cancelled =>
        sub.isActiveAt(now) ? 'CANCELLED • ACCESS UNTIL PERIOD END' : 'EXPIRED',
      MembershipStatus.expired => 'EXPIRED',
      MembershipStatus.refunded => 'REFUNDED / REVOKED',
      MembershipStatus.paused => 'PAUSED',
    };
  }

  void _showPendingBillingNotice(
    BuildContext context,
    String title,
    String message,
  ) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.charcoalCard,
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      PaymentStatusScreen(appState: widget.appState),
                ),
              );
            },
            child: const Text('Verification Status'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Understood'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleSubscribeTap(BuildContext context) async {
    if (widget.appState.isGuest) {
      await showGuestAuthPrompt(
        context,
        appState: widget.appState,
        feature: GuestRestrictedFeature.membership,
      );
      return;
    }

    if (!_consentAccepted) {
      _showPendingBillingNotice(
        context,
        'Explicit Consent Required',
        'Please review and check the recurring billing disclosure (₹${AppConstants.monthlyMembershipPriceInr}/month until cancelled) before initiating a subscription.',
      );
      return;
    }

    final state = widget.appState;
    if (state is LiveReelGathaAppState) {
      final activated = await showRazorpayCheckoutSheet(
        context,
        appState: state,
        productType: 'membership',
        planCode: 'reelgatha_premium_monthly_699',
        titleOverride: 'ReelGatha Gold Membership (₹699/mo)',
      );
      if (activated && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('ReelGatha Gold Membership activated! Enjoy ad-free streaming.'),
          ),
        );
      }
      return;
    }

    final result = await widget.appState.requestMembershipPurchase(
      userConsentAccepted: _consentAccepted,
      purchaseToken: 'pending_play_billing_token',
      providerTransactionId: 'pending_sub_tx',
    );
    if (!context.mounted) return;
    _showPendingBillingNotice(
      context,
      'Google Play Billing Test Mode',
      result.message,
    );
  }

  @override
  Widget build(BuildContext context) {
    final readiness = widget.appState.monetizationRepository.getReadiness();

    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, _) {
        final isGuest = widget.appState.isGuest;
        final now = widget.appState.currentTime;
        final sub = widget.appState.membership;
        final isMember = widget.appState.hasActiveMembership;
        final activePasses = widget.appState.seriesPasses
            .where((p) => p.isActiveAt(now))
            .toList();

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
                          'You can compare all plans as a guest. Sign in or create a free account before buying a ₹${readiness.seriesUnlockPriceInr} 24-hour pass or ₹${readiness.monthlyMembershipPriceInr}/month membership.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        AppColors.goldSurface.withValues(alpha: 0.9),
                        AppColors.charcoalCard,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: AppColors.goldBright,
                      width: 1.3,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.goldBright.withValues(alpha: 0.12),
                        blurRadius: 28,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Flexible(
                            child: CinemaStatusBadge(
                              label: 'OPTIONAL PREMIUM MEMBERSHIP',
                              filled: true,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            Icons.workspace_premium_rounded,
                            color: AppColors.goldBright.withValues(alpha: 0.9),
                            size: 24,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '₹${readiness.monthlyMembershipPriceInr} / month',
                        style: Theme.of(context).textTheme.displaySmall,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Completely optional monthly plan. Unlocks all eligible premium episodes across all published series with zero advertisements and no ₹2 pass needed.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 14),
                      const _BenefitLine(text: 'Ad-free viewing across Home & episodes'),
                      const _BenefitLine(text: 'All eligible premium episodes & exclusive series'),
                      const _BenefitLine(text: 'No ₹2 series passes or rewarded ads needed'),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Subscription Status & Renewal Card
                if (!isGuest) ...[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.charcoalCard,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isMember
                            ? AppColors.goldBright
                            : AppColors.borderSubtle,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Subscription Status',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: isMember
                                    ? AppColors.success.withValues(alpha: 0.14)
                                    : AppColors.goldSurface,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                _statusLabel(sub, now),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: isMember
                                      ? AppColors.success
                                      : AppColors.goldBright,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (sub.status == MembershipStatus.none)
                          Text(
                            'No active membership. Every series still gives you the first 6 episodes free plus rewarded ads and optional ₹${readiness.seriesUnlockPriceInr} 24-hour passes.',
                            style: Theme.of(context).textTheme.bodySmall,
                          )
                        else ...[
                          Text(
                            'Plan: ₹${sub.priceInr}/month • Auto-renew: ${sub.autoRenew ? "On" : "Off"}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            sub.status == MembershipStatus.cancelled
                                ? 'Access remains valid until ${_formatDate(sub.currentPeriodEnd)} (no further charges).'
                                : sub.status == MembershipStatus.refunded
                                ? 'Membership access revoked immediately upon refund/chargeback.'
                                : 'Current billing period: ${_formatDate(sub.currentPeriodStart)} – ${_formatDate(sub.currentPeriodEnd)}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                if (!isGuest && activePasses.isNotEmpty) ...[
                  Text(
                    'Active 24-Hour Series Passes',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  for (final pass in activePasses) ...[
                    Builder(
                      builder: (context) {
                        final series = widget.appState.repository
                            .findSeriesById(pass.seriesId);
                        final remaining = pass.remainingAt(now);
                        return _PlanCompareTile(
                          title: series?.title ?? pass.seriesId,
                          price:
                              '${remaining.inHours}h ${remaining.inMinutes % 60}m left',
                          detail:
                              'One-time ₹${readiness.seriesUnlockPriceInr} 24-hour pass. Does not auto-renew or start a subscription.',
                        );
                      },
                    ),
                  ],
                  const SizedBox(height: 8),
                ],

                Text(
                  'Compare Unlock Options',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 10),
                const _PlanCompareTile(
                  title: 'Free Episodes (1–6) + Rewarded Ads',
                  price: '₹0',
                  detail:
                      'First 6 episodes of every published series are free without payment or login. Verified rewarded ads unlock 1 episode each (max 10/day IST reset).',
                ),
                _PlanCompareTile(
                  title: '₹${readiness.seriesUnlockPriceInr} Series Pass (24 Hours)',
                  price: '₹${readiness.seriesUnlockPriceInr} / 24h',
                  detail:
                      'One-time payment unlocks all episodes of one selected series for 24 hours. No recurring billing; buy again after expiry.',
                ),
                _PlanCompareTile(
                  title: 'ReelGatha Premium Membership',
                  price: '₹${readiness.monthlyMembershipPriceInr}/mo',
                  detail:
                      'Optional monthly subscription unlocking all eligible premium episodes ad-free across all published series.',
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
                        'Recurring Billing Disclosure & Cancellation',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '• Billing Frequency: ₹${AppConstants.monthlyMembershipPriceInr} INR per month, billed via Google Play Billing only after your explicit consent and server verification.\n'
                        '• Never Auto-Enrolled: Watching free episodes, claiming rewarded ads, or buying a ₹${readiness.seriesUnlockPriceInr} series pass never starts a subscription.\n'
                        '• Cancellation Guidance: Open Google Play Store -> Payments & subscriptions -> Subscriptions -> ReelGatha -> Cancel subscription anytime. Access remains until the billing period ends.\n'
                        '• Refunds & Chargebacks: Server webhooks revoke refunded or charged-back entitlements cleanly.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      if (!isGuest && !isMember) ...[
                        const SizedBox(height: 10),
                        Material(
                          type: MaterialType.transparency,
                          child: CheckboxListTile(
                            value: _consentAccepted,
                            contentPadding: EdgeInsets.zero,
                            controlAffinity: ListTileControlAffinity.leading,
                            activeColor: AppColors.goldBright,
                            checkColor: AppColors.obsidian,
                            onChanged: (val) =>
                                setState(() => _consentAccepted = val ?? false),
                            title: const Text(
                              'I understand membership is optional and renews at ₹699/month until cancelled.',
                              style: TextStyle(fontSize: 12.5),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            if (isGuest) {
                              showGuestAuthPrompt(
                                context,
                                appState: widget.appState,
                                feature: GuestRestrictedFeature.membership,
                              );
                            } else if (widget.appState is LiveReelGathaAppState &&
                                widget.appState.hasActiveMembership &&
                                widget.appState.membership.autoRenew) {
                              final liveState =
                                  widget.appState as LiveReelGathaAppState;
                              await liveState.cancelSubscriptionWithBackend();
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Subscription auto-renew cancelled. Access stays active until period end.',
                                  ),
                                ),
                              );
                            } else {
                              _showPendingBillingNotice(
                                context,
                                'Subscription Cancellation & Management',
                                'Cancel anytime via Google Play Store -> Payments & subscriptions -> Subscriptions -> ReelGatha. '
                                'Live Play Billing synchronization connects in Phase 5 after merchant verification.',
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
                  onPressed: () => _handleSubscribeTap(context),
                  icon: const Icon(Icons.verified_user_outlined),
                  label: Text(
                    isGuest
                        ? 'Login to Subscribe (₹${readiness.monthlyMembershipPriceInr}/mo)'
                        : widget.appState is LiveReelGathaAppState
                        ? 'Subscribe with Razorpay (₹${readiness.monthlyMembershipPriceInr}/month)'
                        : readiness.isPlayBillingConfigured
                        ? 'Subscribe for ₹${readiness.monthlyMembershipPriceInr}/month'
                        : 'Subscribe (Test Billing Pending Phase 5)',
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

class _BenefitLine extends StatelessWidget {
  const _BenefitLine({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.check_circle_rounded,
            size: 15,
            color: AppColors.goldBright,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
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
