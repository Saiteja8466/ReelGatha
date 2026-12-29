import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/widgets/cinematic_empty_state.dart';
import 'package:reelgatha/core/widgets/guest_auth_prompt.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';
import 'package:reelgatha/features/monetization/payment_status_screen.dart';

/// Displays verified Play Billing / RevenueCat receipts (empty until Phase 5).
class PurchaseHistoryScreen extends StatelessWidget {
  const PurchaseHistoryScreen({super.key, required this.appState});

  final ReelGathaAppState appState;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final transactions = appState.transactions;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Purchase History'),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => PaymentStatusScreen(appState: appState),
                    ),
                  );
                },
                child: const Text(
                  'Status',
                  style: TextStyle(color: AppColors.goldBright),
                ),
              ),
            ],
          ),
          body: appState.isGuest
              ? GuestRestrictedPlaceholder(
                  appState: appState,
                  feature: GuestRestrictedFeature.purchaseHistory,
                  onContinueBrowsing: () => Navigator.of(context).pop(),
                )
              : transactions.isEmpty
              ? CinematicEmptyState(
                  icon: Icons.receipt_long_rounded,
                  title: 'No Verified Purchases Yet',
                  message:
                      'One-time ₹2 series unlocks and optional ₹699/month membership receipts verified by Google Play Billing will appear here.',
                  actionLabel: 'View Billing Readiness',
                  onAction: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => PaymentStatusScreen(appState: appState),
                      ),
                    );
                  },
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: transactions.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final tx = transactions[index];
                    return ListTile(
                      tileColor: AppColors.charcoalCard,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(color: AppColors.borderSubtle),
                      ),
                      title: Text(tx.title),
                      subtitle: Text('${tx.transactionType} • ${tx.status}'),
                      trailing: Text(
                        tx.formattedInr,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppColors.goldBright,
                        ),
                      ),
                    );
                  },
                ),
        );
      },
    );
  }
}
