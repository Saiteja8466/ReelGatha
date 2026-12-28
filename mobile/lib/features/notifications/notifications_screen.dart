import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/widgets/cinematic_empty_state.dart';
import 'package:reelgatha/data/models/account_models.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';
import 'package:reelgatha/features/series/series_details_screen.dart';

/// In-app notifications center with unread state and deep links to series.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key, required this.appState});

  final ReelGathaAppState appState;

  void _handleTap(BuildContext context, NotificationItemModel item) {
    appState.markNotificationRead(item.id);
    if (item.seriesId != null) {
      final series = appState.repository.findSeriesById(item.seriesId!);
      if (series != null) {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                SeriesDetailsScreen(series: series, appState: appState),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final items = appState.notifications;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Notifications'),
            actions: [
              if (appState.unreadNotificationCount > 0)
                TextButton(
                  onPressed: appState.markAllNotificationsRead,
                  child: const Text(
                    'Mark all read',
                    style: TextStyle(color: AppColors.goldBright),
                  ),
                ),
            ],
          ),
          body: items.isEmpty
              ? const CinematicEmptyState(
                  icon: Icons.notifications_none_rounded,
                  title: 'All Caught Up',
                  message:
                      'Release alerts, purchase receipts, and membership updates will appear here.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return InkWell(
                      onTap: () => _handleTap(context, item),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: item.isRead
                              ? AppColors.charcoalCard
                              : AppColors.goldSurface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: item.isRead
                                ? AppColors.borderSubtle
                                : AppColors.goldBorder,
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Icon(
                                item.isRead
                                    ? Icons.notifications_none_rounded
                                    : Icons.notifications_active_rounded,
                                size: 20,
                                color: item.isRead
                                    ? AppColors.textMuted
                                    : AppColors.goldBright,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.title,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    item.body,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodyMedium,
                                  ),
                                ],
                              ),
                            ),
                            if (!item.isRead)
                              Container(
                                width: 8,
                                height: 8,
                                margin: const EdgeInsets.only(top: 6, left: 8),
                                decoration: const BoxDecoration(
                                  color: AppColors.goldBright,
                                  shape: BoxShape.circle,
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
