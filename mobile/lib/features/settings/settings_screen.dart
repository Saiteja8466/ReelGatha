import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/constants/app_constants.dart';
import 'package:reelgatha/core/constants/app_strings.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';
import 'package:reelgatha/features/onboarding/onboarding_screen.dart';

/// User preferences screen with persistent language, quality, and playback controls.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.appState});

  final ReelGathaAppState appState;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final settings = appState.playbackSettings;

        return Scaffold(
          appBar: AppBar(title: const Text('Settings')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Language & Region',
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
                  'Prevent mobile data consumption when watching episodes.',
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
                    const Text('Preferred Streaming Quality'),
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
                'Device Data & Walkthrough',
                style: Theme.of(context).textTheme.titleMedium,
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
                  '${appState.watchHistory.length} items currently saved',
                ),
                onTap: () {
                  appState.clearWatchHistory();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Watch history cleared.')),
                  );
                },
              ),
              const SizedBox(height: 10),
              ListTile(
                tileColor: AppColors.charcoalCard,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: AppColors.borderSubtle),
                ),
                leading: const Icon(Icons.slideshow_rounded),
                title: const Text('Replay App Onboarding'),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => OnboardingScreen(appState: appState),
                    ),
                  );
                },
              ),
              const SizedBox(height: 22),
              Text(
                'ReelGatha v1.0.0 • Build Phase 2 OTT Client',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        );
      },
    );
  }
}
