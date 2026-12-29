import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/constants/app_constants.dart';
import 'package:reelgatha/core/network/live_app_state.dart';
import 'package:reelgatha/core/widgets/cinema_ui.dart';
import 'package:reelgatha/core/widgets/guest_auth_prompt.dart';
import 'package:reelgatha/core/widgets/responsive_center.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';

/// Wallet, Daily IST Check-In Rewards, Referral Program & Coin Ledger screen.
class WalletRewardsScreen extends StatefulWidget {
  const WalletRewardsScreen({super.key, required this.appState});

  final ReelGathaAppState appState;

  @override
  State<WalletRewardsScreen> createState() => _WalletRewardsScreenState();
}

class _WalletRewardsScreenState extends State<WalletRewardsScreen> {
  final _referralController = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final state = widget.appState;
    if (state is LiveReelGathaAppState && state.isAuthenticated) {
      state.refreshWallet();
    }
  }

  @override
  void dispose() {
    _referralController.dispose();
    super.dispose();
  }

  Future<void> _claimCheckin(LiveReelGathaAppState liveState) async {
    setState(() => _busy = true);
    try {
      final coins = await liveState.claimDailyCheckin();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('+$coins ReelGatha Coins added to your wallet!')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _applyReferral(LiveReelGathaAppState liveState) async {
    final code = _referralController.text.trim();
    if (code.isEmpty) return;
    setState(() => _busy = true);
    try {
      final coins = await liveState.applyReferralCode(code);
      if (!mounted) return;
      _referralController.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Referral applied! +$coins bonus coins earned.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, _) {
        final isGuest = widget.appState.isGuest;
        final liveState = widget.appState is LiveReelGathaAppState
            ? widget.appState as LiveReelGathaAppState
            : null;
        final wallet = liveState?.walletSummary;

        return Scaffold(
          appBar: AppBar(title: const Text('Wallet & Rewards')),
          body: ResponsiveCenter(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (isGuest) ...[
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppColors.charcoalCard,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.goldBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Sign in to Unlock ReelGatha Coins',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Collect daily IST check-in bonuses, earn referral rewards, and unlock premium episodes with coins.',
                        ),
                        const SizedBox(height: 14),
                        ElevatedButton(
                          onPressed: () => showGuestAuthPrompt(
                            context,
                            appState: widget.appState,
                            feature: GuestRestrictedFeature.rewardedAdUnlock,
                          ),
                          child: const Text('Login or Create Account'),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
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
                        color: AppColors.goldBright.withValues(alpha: 0.6),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.goldBright.withValues(alpha: 0.1),
                          blurRadius: 24,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            CinemaStatusBadge(
                              label: 'REELGATHA COINS BALANCE',
                              filled: true,
                            ),
                            Spacer(),
                            Icon(
                              Icons.stars_rounded,
                              color: AppColors.goldBright,
                              size: 22,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '${wallet?.balanceCoins ?? 0} Coins',
                          style: Theme.of(context)
                              .textTheme
                              .headlineMedium
                              ?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Unlock any locked episode for ${wallet?.coinUnlockCost ?? 30} coins • Ad quota today: ${widget.appState.remainingAdUnlocksToday}/${AppConstants.maxRewardedAdsPerDay} remaining',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: List<Widget>.generate(
                            AppConstants.maxRewardedAdsPerDay,
                            (idx) {
                              final remaining =
                                  widget.appState.remainingAdUnlocksToday;
                              final isAvailable = idx < remaining;
                              return Expanded(
                                child: Container(
                                  height: 5,
                                  margin: EdgeInsets.only(
                                    right: idx ==
                                            AppConstants.maxRewardedAdsPerDay - 1
                                        ? 0
                                        : 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isAvailable
                                        ? AppColors.goldBright
                                        : AppColors.charcoalElevated,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 14),
                        if (liveState != null)
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed:
                                  (_busy || (wallet?.checkedInToday ?? false))
                                      ? null
                                      : () => _claimCheckin(liveState),
                              icon: const Icon(Icons.bolt_rounded),
                              label: Text(
                                (wallet?.checkedInToday ?? false)
                                    ? 'Checked In Today (Resets Midnight IST)'
                                    : 'Claim Daily Check-In (+${wallet?.dailyCheckinCoins ?? 15} Coins)',
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (wallet?.referralCode != null)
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
                            'Invite Friends & Earn Coins',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Earn +50 coins when a friend signs up with your code (${wallet!.referralsCompleted} joined). Friends get +25 bonus coins.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.obsidian,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: AppColors.goldBorder),
                                  ),
                                  child: Text(
                                    wallet.referralCode!,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.5,
                                      color: AppColors.goldBright,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              OutlinedButton.icon(
                                onPressed: () {
                                  Clipboard.setData(
                                    ClipboardData(text: wallet.referralCode!),
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Referral code copied!'),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.copy_rounded, size: 16),
                                label: const Text('Copy'),
                              ),
                            ],
                          ),
                          if (!wallet.hasAppliedReferral && liveState != null) ...[
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _referralController,
                                    textCapitalization:
                                        TextCapitalization.characters,
                                    decoration: const InputDecoration(
                                      labelText: 'Enter Friend Referral Code',
                                      border: OutlineInputBorder(),
                                      isDense: true,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                ElevatedButton(
                                  onPressed: _busy
                                      ? null
                                      : () => _applyReferral(liveState),
                                  child: const Text('Apply'),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  const SizedBox(height: 18),
                  Text(
                    'Coin Activity Ledger',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  if ((wallet?.transactions ?? const []).isEmpty)
                    const Text(
                      'No wallet transactions yet.',
                      style: TextStyle(color: AppColors.textSecondary),
                    )
                  else
                    for (final tx in wallet!.transactions)
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        tileColor: AppColors.charcoalCard,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: const BorderSide(color: AppColors.borderSubtle),
                        ),
                        leading: Icon(
                          tx.coinsDelta > 0
                              ? Icons.add_circle_outline_rounded
                              : Icons.remove_circle_outline_rounded,
                          color: tx.coinsDelta > 0
                              ? AppColors.success
                              : AppColors.warning,
                        ),
                        title: Text(tx.description),
                        subtitle: Text('Balance: ${tx.balanceAfter} coins'),
                        trailing: Text(
                          tx.coinsDelta > 0
                              ? '+${tx.coinsDelta}'
                              : '${tx.coinsDelta}',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: tx.coinsDelta > 0
                                ? AppColors.success
                                : AppColors.warning,
                          ),
                        ),
                      ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
