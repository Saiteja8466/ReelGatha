import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/constants/app_constants.dart';
import 'package:reelgatha/core/constants/app_strings.dart';
import 'package:reelgatha/core/widgets/guest_auth_prompt.dart';
import 'package:reelgatha/core/widgets/responsive_center.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';
import 'package:reelgatha/features/onboarding/onboarding_screen.dart';
import 'package:reelgatha/features/support/help_support_screen.dart';
import 'package:reelgatha/features/support/legal_document_screen.dart';

/// Full user preferences screen: Language, Theme, Notifications, Privacy, Legal, Support, and Logout.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.appState});

  final ReelGathaAppState appState;

  void _confirmLogout(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.charcoalCard,
        title: const Text('Confirm Sign Out'),
        content: const Text(
          'Sign out of your current ReelGatha profile? Saved preferences on this device will stay intact.',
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
        final settings = appState.playbackSettings;

        return Scaffold(
          appBar: AppBar(title: const Text('Settings')),
          body: ResponsiveCenter(
            child: ListView(
              padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Language & Theme',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.charcoalCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final code in AppConstants.supportedLanguages)
                          ChoiceChip(
                            label: Text(AppStrings.languageLabels[code] ?? code),
                            selected: appState.languageCode == code,
                            onSelected: (_) => appState.setLanguage(code),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Region: India (${AppConstants.currencyCode} ${AppConstants.currencySymbol}) • Daily quota resets midnight ${AppConstants.timezone}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                tileColor: AppColors.charcoalCard,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: AppColors.borderSubtle),
                ),
                title: const Text('Pure Black AMOLED Background'),
                subtitle: const Text(
                  'Uses #000000 background instead of #09090B obsidian for OLED battery savings.',
                ),
                value: settings.amoledHighContrast,
                onChanged: (value) {
                  appState.updatePlaybackSettings(
                    settings.copyWith(amoledHighContrast: value),
                  );
                },
              ),
              const SizedBox(height: 18),
              Text(
                'Playback Preferences',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                tileColor: AppColors.charcoalCard,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: AppColors.borderSubtle),
                ),
                title: const Text('Auto-Play Next Episode'),
                subtitle: const Text(
                  'Automatically advances to the next unlocked episode with a 3s countdown.',
                ),
                value: settings.autoPlayNextEpisode,
                onChanged: (value) {
                  appState.updatePlaybackSettings(
                    settings.copyWith(autoPlayNextEpisode: value),
                  );
                },
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                tileColor: AppColors.charcoalCard,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: AppColors.borderSubtle),
                ),
                title: const Text('Stream Over Wi-Fi Only'),
                subtitle: const Text(
                  'Prevent mobile data usage when watching vertical episodes.',
                ),
                value: settings.wifiOnlyStreaming,
                onChanged: (value) {
                  appState.updatePlaybackSettings(
                    settings.copyWith(wifiOnlyStreaming: value),
                  );
                },
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.charcoalCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text('Preferred Streaming Quality'),
                    ),
                    const SizedBox(width: 12),
                    DropdownButton<String>(
                      value: settings.preferredQuality,
                      dropdownColor: AppColors.charcoalCard,
                      underline: const SizedBox.shrink(),
                      items: const [
                        DropdownMenuItem(value: 'Auto', child: Text('Auto')),
                        DropdownMenuItem(value: '1080p', child: Text('1080p')),
                        DropdownMenuItem(value: '720p', child: Text('720p')),
                        DropdownMenuItem(value: '480p', child: Text('480p')),
                        DropdownMenuItem(value: '360p', child: Text('360p')),
                      ],
                      onChanged: (quality) {
                        if (quality != null) {
                          appState.updatePlaybackSettings(
                            settings.copyWith(preferredQuality: quality),
                          );
                        }
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Notification Preferences',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                tileColor: AppColors.charcoalCard,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: AppColors.borderSubtle),
                ),
                title: const Text('New Episode Releases'),
                value: settings.notifyNewEpisodes,
                onChanged: (v) => appState.updatePlaybackSettings(
                  settings.copyWith(notifyNewEpisodes: v),
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                tileColor: AppColors.charcoalCard,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: AppColors.borderSubtle),
                ),
                title: const Text('Membership & Billing Alerts'),
                value: settings.notifyMembership,
                onChanged: (v) => appState.updatePlaybackSettings(
                  settings.copyWith(notifyMembership: v),
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                tileColor: AppColors.charcoalCard,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: AppColors.borderSubtle),
                ),
                title: const Text('Promotions & Recommendations'),
                value: settings.notifyPromotions,
                onChanged: (v) => appState.updatePlaybackSettings(
                  settings.copyWith(notifyPromotions: v),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Privacy Settings',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                tileColor: AppColors.charcoalCard,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: AppColors.borderSubtle),
                ),
                title: const Text('Save Watch History'),
                subtitle: const Text(
                  'Keep track of watched episodes for Continue Watching.',
                ),
                value: settings.saveWatchHistory,
                onChanged: (v) => appState.updatePlaybackSettings(
                  settings.copyWith(saveWatchHistory: v),
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                tileColor: AppColors.charcoalCard,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: AppColors.borderSubtle),
                ),
                title: const Text('Personalized Recommendations'),
                subtitle: const Text(
                  'Use favourite genres to order Recommended dramas on Home.',
                ),
                value: settings.personalizedRecommendations,
                onChanged: (v) => appState.updatePlaybackSettings(
                  settings.copyWith(personalizedRecommendations: v),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Legal & Support',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              ListTile(
                tileColor: AppColors.charcoalCard,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: AppColors.borderSubtle),
                ),
                leading: const Icon(Icons.description_outlined),
                title: const Text('Terms and Conditions'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const LegalDocumentScreen(
                      documentType: LegalDocumentType.termsAndConditions,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                tileColor: AppColors.charcoalCard,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: AppColors.borderSubtle),
                ),
                leading: const Icon(Icons.privacy_tip_outlined),
                title: const Text('Privacy Policy'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const LegalDocumentScreen(
                      documentType: LegalDocumentType.privacyPolicy,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                tileColor: AppColors.charcoalCard,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: AppColors.borderSubtle),
                ),
                leading: const Icon(Icons.support_agent_rounded),
                title: const Text('Help and Support'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => HelpSupportScreen(appState: appState),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                tileColor: AppColors.charcoalCard,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: AppColors.borderSubtle),
                ),
                leading: const Icon(Icons.delete_outline_rounded),
                title: const Text('Clear Watch History'),
                subtitle: Text(
                  appState.isGuest
                      ? 'Sign in required to manage account watch history'
                      : '${appState.watchHistory.length} items currently saved',
                ),
                onTap: () {
                  if (appState.isGuest) {
                    showGuestAuthPrompt(
                      context,
                      appState: appState,
                      feature: GuestRestrictedFeature.watchHistory,
                    );
                    return;
                  }
                  appState.clearWatchHistory();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Watch history cleared.')),
                  );
                },
              ),
              const SizedBox(height: 8),
              ListTile(
                tileColor: AppColors.charcoalCard,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: AppColors.borderSubtle),
                ),
                leading: const Icon(Icons.slideshow_rounded),
                title: const Text('Replay App Onboarding'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => OnboardingScreen(appState: appState),
                  ),
                ),
              ),
              if (!appState.userProfile.isGuest) ...[
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: () => _confirmLogout(context),
                  icon: const Icon(Icons.logout_rounded),
                  label: const Text('Sign Out'),
                ),
              ],
              const SizedBox(height: 20),
              Text(
                'ReelGatha v1.0.0 • Phase 2 Complete Mobile UI',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            ),
          ),
        );
      },
    );
  }
}
