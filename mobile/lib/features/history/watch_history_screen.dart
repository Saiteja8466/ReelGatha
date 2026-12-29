import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/widgets/cinematic_empty_state.dart';
import 'package:reelgatha/core/widgets/drama_poster_art.dart';
import 'package:reelgatha/core/widgets/guest_auth_prompt.dart';
import 'package:reelgatha/data/models/episode_model.dart';
import 'package:reelgatha/data/models/series_model.dart';
import 'package:reelgatha/data/models/watch_progress_model.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';
import 'package:reelgatha/features/player/video_player_screen.dart';

/// Displays viewer's persisted watch history with one-tap resume playback.
class WatchHistoryScreen extends StatelessWidget {
  const WatchHistoryScreen({super.key, required this.appState});

  final ReelGathaAppState appState;

  Future<void> _resumeEpisode(
    BuildContext context,
    SeriesModel series,
    WatchProgressModel progress,
  ) async {
    final pageIndex = ((progress.episodeNumber - 1) ~/ 15) + 1;
    final page = await appState.repository.fetchEpisodesPage(
      seriesId: series.id,
      page: pageIndex,
      pageSize: 15,
    );
    if (!context.mounted) return;

    EpisodeModel? target;
    for (final ep in page.items) {
      if (ep.episodeNumber == progress.episodeNumber) {
        target = ep;
        break;
      }
    }
    if (target == null) return;

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VideoPlayerScreen(
          series: series,
          initialEpisode: target!,
          appState: appState,
          initialPositionSeconds: progress.progressSeconds,
        ),
      ),
    );
  }

  void _confirmClear(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.charcoalCard,
        title: const Text('Clear Watch History?'),
        content: const Text(
          'This removes your Continue Watching and Watch History items from this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              appState.clearWatchHistory();
              Navigator.of(dialogContext).pop();
            },
            child: const Text('Clear'),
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
        final history = appState.watchHistory;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Watch History'),
            actions: [
              if (!appState.isGuest && history.isNotEmpty)
                TextButton(
                  onPressed: () => _confirmClear(context),
                  child: const Text(
                    'Clear All',
                    style: TextStyle(color: AppColors.goldBright),
                  ),
                ),
            ],
          ),
          body: appState.isGuest
              ? GuestRestrictedPlaceholder(
                  appState: appState,
                  feature: GuestRestrictedFeature.watchHistory,
                  onContinueBrowsing: () => Navigator.of(context).pop(),
                )
              : history.isEmpty
              ? const CinematicEmptyState(
                  icon: Icons.history_rounded,
                  title: 'No Watch History Yet',
                  message:
                      'Episodes you start watching will appear here so you can resume right where you paused.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: history.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final item = history[index];
                    final series = appState.repository.findSeriesById(
                      item.seriesId,
                    );
                    if (series == null) return const SizedBox.shrink();
                    final title = series.localizedTitle(appState.languageCode);

                    return InkWell(
                      onTap: () => _resumeEpisode(context, series, item),
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              AppColors.charcoalElevated,
                              AppColors.charcoalCard,
                            ],
                          ),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: AppColors.goldBright.withValues(alpha: 0.2),
                          ),
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 72,
                              height: 102,
                              child: DramaPosterArtwork(
                                title: title,
                                genre: series.genreName,
                                languageCode: series.languageCode,
                                primaryColor: series.primaryColor,
                                accentColor: series.accentColor,
                                motifSeed: series.motifSeed,
                                imageUrl: series.posterUrl,
                                showTitleOverlay: false,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'EPISODE ${item.episodeNumber}',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.labelMedium,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    title,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 8),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(999),
                                    child: LinearProgressIndicator(
                                      value: item.fraction,
                                      minHeight: 5,
                                      backgroundColor:
                                          AppColors.charcoalElevated,
                                      color: AppColors.goldBright,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    '${(item.fraction * 100).round()}% watched • Tap to resume',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Resume episode',
                              onPressed: () =>
                                  _resumeEpisode(context, series, item),
                              icon: const Icon(
                                Icons.play_circle_outline_rounded,
                                color: AppColors.goldBright,
                                size: 28,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Remove from history',
                              onPressed: () => appState
                                  .removeWatchHistoryItem(item.seriesId),
                              icon: const Icon(
                                Icons.close_rounded,
                                color: AppColors.textMuted,
                                size: 20,
                              ),
                            ),
                          ],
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
