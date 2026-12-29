import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/network/live_app_state.dart';
import 'package:reelgatha/core/widgets/guest_auth_prompt.dart';
import 'package:reelgatha/core/widgets/responsive_center.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';
import 'package:reelgatha/features/auth/login_screen.dart';
import 'package:reelgatha/features/auth/register_screen.dart';
import 'package:reelgatha/features/history/watch_history_screen.dart';
import 'package:reelgatha/features/monetization/membership_screen.dart';
import 'package:reelgatha/features/monetization/payment_status_screen.dart';
import 'package:reelgatha/features/monetization/purchase_history_screen.dart';
import 'package:reelgatha/features/notifications/notifications_screen.dart';
import 'package:reelgatha/features/profile/edit_profile_screen.dart';
import 'package:reelgatha/features/settings/settings_screen.dart';
import 'package:reelgatha/features/support/help_support_screen.dart';
import 'package:reelgatha/features/wallet/wallet_rewards_screen.dart';

/// Complete User Profile hub linking account edit, favourite genres, history,
/// membership, purchases, settings, and support.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    required this.appState,
    this.onOpenWatchlistTab,
  });

  final ReelGathaAppState appState;
  final VoidCallback? onOpenWatchlistTab;

  void _push(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  void _confirmSignOut(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.charcoalCard,
        title: const Text('Sign Out of ReelGatha?'),
        content: const Text(
          'Your saved local watchlist and settings remain on this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              appState.signOut();
            },
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final user = appState.userProfile;
        final unreadCount = appState.unreadNotificationCount;
        final genres = appState.repository.getGenres();
        final avatarAccent = EditProfileScreen.avatarAccents[user.avatarIndex
            .clamp(0, EditProfileScreen.avatarAccents.length - 1)];

        return Scaffold(
          appBar: AppBar(
            title: const Text('My Profile'),
            actions: [
              IconButton(
                tooltip: 'Edit Profile',
                onPressed: () {
                  if (user.isGuest) {
                    showGuestAuthPrompt(
                      context,
                      appState: appState,
                      feature: GuestRestrictedFeature.editProfile,
                    );
                  } else {
                    _push(context, EditProfileScreen(appState: appState));
                  }
                },
                icon: const Icon(Icons.edit_outlined),
              ),
            ],
          ),
          body: ResponsiveCenter(
            child: ListView(
              padding: const EdgeInsets.all(16),
            children: [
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
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 28,
                          backgroundColor: avatarAccent.withValues(alpha: 0.18),
                          child: Text(
                            user.fullName.isNotEmpty
                                ? user.fullName[0].toUpperCase()
                                : 'R',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: avatarAccent,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      user.fullName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleLarge,
                                    ),
                                  ),
                                  if (user.isGuest) ...[
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.goldSurface,
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                        border: Border.all(
                                          color: AppColors.goldBorder,
                                        ),
                                      ),
                                      child: const Text(
                                        'GUEST MODE',
                                        style: TextStyle(
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.goldBright,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                user.email,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        if (user.isGuest) ...[
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () => _push(
                                context,
                                LoginScreen(
                                  appState: appState,
                                  popOnSuccess: true,
                                ),
                              ),
                              child: const Text('Login'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _push(
                                context,
                                RegisterScreen(
                                  appState: appState,
                                  popOnSuccess: true,
                                ),
                              ),
                              child: const Text('Create Account'),
                            ),
                          ),
                        ] else ...[
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _push(
                                context,
                                EditProfileScreen(appState: appState),
                              ),
                              child: const Text('Edit Profile'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _confirmSignOut(context),
                              child: const Text('Sign Out'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Favourite Genres personalization row
              Text(
                'Favourite Genres',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final genre in genres)
                    FilterChip(
                      label: Text(genre.localizedName(appState.languageCode)),
                      selected: appState.isFavouriteGenre(genre.id),
                      showCheckmark: false,
                      onSelected: (_) => appState.toggleFavouriteGenre(genre.id),
                    ),
                ],
              ),
              const SizedBox(height: 18),

              _ProfileMenuTile(
                icon: Icons.history_rounded,
                title: 'Watch History',
                subtitle: user.isGuest
                    ? 'Sign in required for personal watch history'
                    : '${appState.watchHistory.length} dramas watched',
                onTap: () =>
                    _push(context, WatchHistoryScreen(appState: appState)),
              ),
              if (onOpenWatchlistTab != null)
                _ProfileMenuTile(
                  icon: Icons.bookmark_rounded,
                  title: 'My Watchlist',
                  subtitle: user.isGuest
                      ? 'Sign in required to save and sync series'
                      : '${appState.watchlistSeries.length} saved series',
                  onTap: onOpenWatchlistTab!,
                ),
              _ProfileMenuTile(
                icon: Icons.notifications_outlined,
                title: 'Notifications',
                subtitle: unreadCount > 0
                    ? '$unreadCount unread alerts'
                    : 'All caught up',
                trailing: unreadCount > 0
                    ? CircleAvatar(
                        radius: 11,
                        backgroundColor: AppColors.goldBright,
                        child: Text(
                          '$unreadCount',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppColors.obsidian,
                          ),
                        ),
                      )
                    : null,
                onTap: () =>
                    _push(context, NotificationsScreen(appState: appState)),
              ),
              const SizedBox(height: 8),
              _ProfileMenuTile(
                icon: Icons.account_balance_wallet_outlined,
                title: 'Wallet, Coins & Referrals',
                subtitle: user.isGuest
                    ? 'Sign in for daily check-in coins & referral bonuses'
                    : appState is LiveReelGathaAppState
                    ? '${(appState as LiveReelGathaAppState).walletSummary.balanceCoins} Coins • Daily IST check-in & referrals'
                    : 'View coins balance & referral rewards',
                onTap: () =>
                    _push(context, WalletRewardsScreen(appState: appState)),
              ),
              _ProfileMenuTile(
                icon: Icons.diamond_outlined,
                title: 'Premium Membership (₹699/mo)',
                subtitle: 'Optional ad-free & exclusive content plan',
                onTap: () =>
                    _push(context, MembershipScreen(appState: appState)),
              ),
              _ProfileMenuTile(
                icon: Icons.receipt_long_rounded,
                title: 'Purchase History',
                subtitle: user.isGuest
                    ? 'Sign in required to view verified purchases'
                    : 'View ₹2 series unlocks & subscription receipts',
                onTap: () =>
                    _push(context, PurchaseHistoryScreen(appState: appState)),
              ),
              _ProfileMenuTile(
                icon: Icons.verified_user_outlined,
                title: 'Payment & Verification Status',
                subtitle: 'Play Billing & Rewarded Ad SSV readiness',
                onTap: () =>
                    _push(context, PaymentStatusScreen(appState: appState)),
              ),
              const SizedBox(height: 8),
              _ProfileMenuTile(
                icon: Icons.settings_outlined,
                title: 'Settings',
                subtitle: 'Language, theme, notifications, privacy & playback',
                onTap: () => _push(context, SettingsScreen(appState: appState)),
              ),
              _ProfileMenuTile(
                icon: Icons.help_outline_rounded,
                title: 'Help & Support',
                subtitle: 'FAQs, contact info, and support tickets',
                onTap: () =>
                    _push(context, HelpSupportScreen(appState: appState)),
              ),
            ],
            ),
          ),
        );
      },
    );
  }
}

class _ProfileMenuTile extends StatelessWidget {
  const _ProfileMenuTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        onTap: onTap,
        tileColor: AppColors.charcoalCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.borderSubtle),
        ),
        leading: Icon(icon, color: AppColors.goldBright),
        title: Text(title, style: Theme.of(context).textTheme.titleMedium),
        subtitle: Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
        trailing: trailing ?? const Icon(Icons.chevron_right_rounded),
      ),
    );
  }
}
