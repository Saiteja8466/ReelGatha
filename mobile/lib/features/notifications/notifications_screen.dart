import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/widgets/cinematic_empty_state.dart';
import 'package:reelgatha/data/models/account_models.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';
import 'package:reelgatha/features/series/series_details_screen.dart';

/// In-app notifications center covering episodes, membership, and promos.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, required this.appState});

  final ReelGathaAppState appState;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  String _filterType = 'all';

  void _handleTap(BuildContext context, NotificationItemModel item) {
    widget.appState.markNotificationRead(item.id);
    if (item.seriesId != null) {
      final series = widget.appState.repository.findSeriesById(item.seriesId!);
      if (series != null) {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                SeriesDetailsScreen(series: series, appState: widget.appState),
          ),
        );
      }
    }
  }

  IconData _iconForType(String type, bool isRead) {
    return switch (type) {
      'new_episode' => Icons.play_circle_outline_rounded,
      'membership' => Icons.diamond_outlined,
      'promo' => Icons.local_offer_outlined,
      _ => isRead
          ? Icons.notifications_none_rounded
          : Icons.notifications_active_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, _) {
        final allItems = widget.appState.notifications;
        final items = allItems.where((n) {
          if (_filterType == 'unread') return !n.isRead;
          if (_filterType == 'all') return true;
          return n.type == _filterType;
        }).toList();

        return Scaffold(
          appBar: AppBar(
            title: const Text('Notifications'),
            actions: [
              if (widget.appState.unreadNotificationCount > 0)
                TextButton(
                  onPressed: widget.appState.markAllNotificationsRead,
                  child: const Text(
                    'Mark all read',
                    style: TextStyle(color: AppColors.goldBright),
                  ),
                ),
            ],
          ),
          body: Column(
            children: [
              SizedBox(
                height: 44,
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final entry in const <(String, String)>[
                      ('all', 'All'),
                      ('unread', 'Unread'),
                      ('new_episode', 'Episodes'),
                      ('membership', 'Membership'),
                      ('promo', 'Offers'),
                    ]) ...[
                      ChoiceChip(
                        label: Text(entry.$2),
                        selected: _filterType == entry.$1,
                        onSelected: (_) =>
                            setState(() => _filterType = entry.$1),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              Expanded(
                child: items.isEmpty
                    ? const CinematicEmptyState(
                        icon: Icons.notifications_none_rounded,
                        title: 'All Caught Up',
                        message:
                            'Release alerts, membership updates, and promotional notices appear here.',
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
                                gradient: item.isRead
                                    ? null
                                    : LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          AppColors.goldSurface,
                                          AppColors.charcoalCard,
                                        ],
                                      ),
                                color: item.isRead
                                    ? AppColors.charcoalCard
                                    : null,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: item.isRead
                                      ? AppColors.borderSubtle
                                      : AppColors.goldBorder,
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: item.isRead
                                          ? AppColors.charcoalElevated
                                          : AppColors.obsidian
                                              .withValues(alpha: 0.55),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      _iconForType(item.type, item.isRead),
                                      size: 18,
                                      color: item.isRead
                                          ? AppColors.textMuted
                                          : AppColors.goldBright,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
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
                                      margin: const EdgeInsets.only(
                                        top: 6,
                                        left: 8,
                                      ),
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
              ),
            ],
          ),
        );
      },
    );
  }
}
