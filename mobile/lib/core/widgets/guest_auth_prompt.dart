import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/constants/app_constants.dart';
import 'package:reelgatha/core/widgets/responsive_center.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';
import 'package:reelgatha/features/auth/login_screen.dart';
import 'package:reelgatha/features/auth/register_screen.dart';

/// Account-gated features that require authentication in Guest Mode.
enum GuestRestrictedFeature {
  seriesPurchase,
  membership,
  rewardedAdUnlock,
  watchlist,
  watchHistory,
  purchaseHistory,
  editProfile,
}

extension GuestRestrictedFeatureCopy on GuestRestrictedFeature {
  IconData get icon => switch (this) {
    GuestRestrictedFeature.seriesPurchase => Icons.workspace_premium_rounded,
    GuestRestrictedFeature.membership => Icons.diamond_outlined,
    GuestRestrictedFeature.rewardedAdUnlock => Icons.ondemand_video_rounded,
    GuestRestrictedFeature.watchlist => Icons.bookmark_add_outlined,
    GuestRestrictedFeature.watchHistory => Icons.history_rounded,
    GuestRestrictedFeature.purchaseHistory => Icons.receipt_long_rounded,
    GuestRestrictedFeature.editProfile => Icons.manage_accounts_outlined,
  };

  String get title => switch (this) {
    GuestRestrictedFeature.seriesPurchase =>
      'Sign In to Unlock for ₹${AppConstants.introSeriesPriceInr}',
    GuestRestrictedFeature.membership => 'Sign In for Premium Membership',
    GuestRestrictedFeature.rewardedAdUnlock =>
      'Sign In to Claim Rewarded Ad Unlocks',
    GuestRestrictedFeature.watchlist => 'Sign In to Save Your Watchlist',
    GuestRestrictedFeature.watchHistory => 'Sign In to View Watch History',
    GuestRestrictedFeature.purchaseHistory =>
      'Sign In to View Purchase History',
    GuestRestrictedFeature.editProfile => 'Sign In to Customize Your Profile',
  };

  String get explanation => switch (this) {
    GuestRestrictedFeature.seriesPurchase =>
      'Purchases must be linked to your ReelGatha account so our backend can verify your ₹${AppConstants.introSeriesPriceInr} 24-hour series pass and protect against duplicate billing.',
    GuestRestrictedFeature.membership =>
      'Optional ₹${AppConstants.monthlyMembershipPriceInr}/month memberships and billing receipts require a verified account so entitlements and cancellations sync safely.',
    GuestRestrictedFeature.rewardedAdUnlock =>
      'Rewarded ad unlocks remain permanently unlocked on your account and enforce the server-side ${AppConstants.maxRewardedAdsPerDay}/day Asia/Kolkata quota.',
    GuestRestrictedFeature.watchlist =>
      'Watchlists sync with your personal account across sessions. Continue watching free episodes as a guest, or sign in to save dramas.',
    GuestRestrictedFeature.watchHistory =>
      'Watch history and Continue Watching progress belong to your personal account and are kept separate from Guest sessions.',
    GuestRestrictedFeature.purchaseHistory =>
      'Verified receipts, refunds, and active ₹${AppConstants.introSeriesPriceInr} series passes are private to your signed-in account.',
    GuestRestrictedFeature.editProfile =>
      'You are currently browsing in Guest Mode. Create a free account or log in to manage profile details and account preferences.',
  };
}

Future<bool> _navigateToLogin(
  BuildContext context,
  ReelGathaAppState appState,
) async {
  final result = await Navigator.of(context).push<bool>(
    MaterialPageRoute<bool>(
      builder: (_) => LoginScreen(appState: appState, popOnSuccess: true),
    ),
  );
  return result == true || appState.isAuthenticated;
}

Future<bool> _navigateToRegister(
  BuildContext context,
  ReelGathaAppState appState,
) async {
  final result = await Navigator.of(context).push<bool>(
    MaterialPageRoute<bool>(
      builder: (_) => RegisterScreen(appState: appState, popOnSuccess: true),
    ),
  );
  return result == true || appState.isAuthenticated;
}

/// Presents a friendly modal prompt explaining why sign-in is required for a
/// restricted feature while allowing the guest to return to browsing.
Future<bool> showGuestAuthPrompt(
  BuildContext context, {
  required ReelGathaAppState appState,
  required GuestRestrictedFeature feature,
  String? customTitle,
  String? customMessage,
}) async {
  final title = customTitle ?? feature.title;
  final message = customMessage ?? feature.explanation;

  final signedIn = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: AppColors.charcoalCard,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.goldSurface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: AppColors.goldBorder),
                    ),
                    child: const Text(
                      'GUEST MODE • ACCOUNT REQUIRED',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                        color: AppColors.goldBright,
                      ),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(sheetContext).pop(false),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.goldSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.goldBorder),
                    ),
                    child: Icon(
                      feature.icon,
                      color: AppColors.goldBright,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: Theme.of(sheetContext).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          message,
                          style: Theme.of(sheetContext).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.obsidian,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: Text(
                  'As a Guest you can always browse series, search dramas, and watch the first ${AppConstants.defaultFreeEpisodes} episodes of every series free.',
                  style: Theme.of(sheetContext).textTheme.bodySmall,
                ),
              ),
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: () async {
                  final ok = await _navigateToLogin(sheetContext, appState);
                  if (ok && sheetContext.mounted) {
                    Navigator.of(sheetContext).pop(true);
                  }
                },
                child: const Text('Login'),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () async {
                  final ok = await _navigateToRegister(sheetContext, appState);
                  if (ok && sheetContext.mounted) {
                    Navigator.of(sheetContext).pop(true);
                  }
                },
                child: const Text('Create Account'),
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: () => Navigator.of(sheetContext).pop(false),
                child: const Text(
                  'Continue Browsing',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );

  return signedIn == true || appState.isAuthenticated;
}

/// Full-page friendly prompt displayed when a Guest opens account-only tabs or
/// screens such as Watchlist, Watch History, or Purchase History.
class GuestRestrictedPlaceholder extends StatelessWidget {
  const GuestRestrictedPlaceholder({
    super.key,
    required this.appState,
    required this.feature,
    required this.onContinueBrowsing,
  });

  final ReelGathaAppState appState;
  final GuestRestrictedFeature feature;
  final VoidCallback onContinueBrowsing;

  @override
  Widget build(BuildContext context) {
    return ResponsiveCenter(
      maxWidth: 480,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: AppColors.charcoalCard,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.goldBorder),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: AppColors.goldSurface,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.goldBorder),
                    ),
                    child: Icon(
                      feature.icon,
                      size: 32,
                      color: AppColors.goldBright,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  feature.title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 10),
                Text(
                  feature.explanation,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () => _navigateToLogin(context, appState),
                  child: const Text('Login'),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: () => _navigateToRegister(context, appState),
                  child: const Text('Create Account'),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: onContinueBrowsing,
                  child: const Text(
                    'Continue Browsing',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
