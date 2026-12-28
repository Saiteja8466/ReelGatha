/// User profile representation (synced with Supabase `profiles` in Phase 3).
class UserProfileModel {
  const UserProfileModel({
    required this.id,
    required this.fullName,
    required this.email,
    this.phoneNumber,
    this.isGuest = true,
  });

  final String id;
  final String fullName;
  final String email;
  final String? phoneNumber;
  final bool isGuest;

  static const UserProfileModel guest = UserProfileModel(
    id: 'guest_local_preview',
    fullName: 'Guest Viewer',
    email: 'Sign in to sync across devices',
    isGuest: true,
  );
}

/// In-app notification matching PostgreSQL `notifications`.
class NotificationItemModel {
  const NotificationItemModel({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.createdAt,
    this.seriesId,
    this.isRead = false,
  });

  final String id;
  final String title;
  final String body;
  final String type;
  final DateTime createdAt;
  final String? seriesId;
  final bool isRead;

  NotificationItemModel copyWith({bool? isRead}) {
    return NotificationItemModel(
      id: id,
      title: title,
      body: body,
      type: type,
      createdAt: createdAt,
      seriesId: seriesId,
      isRead: isRead ?? this.isRead,
    );
  }
}

/// Purchase / subscription transaction item matching `payment_transactions`.
class PaymentTransactionModel {
  const PaymentTransactionModel({
    required this.id,
    required this.title,
    required this.transactionType,
    required this.amountPaise,
    required this.status,
    required this.isSandbox,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String transactionType;
  final int amountPaise;
  final String status;
  final bool isSandbox;
  final DateTime createdAt;

  String get formattedInr {
    final rupees = amountPaise ~/ 100;
    return '₹$rupees';
  }
}

/// Support ticket item matching `support_tickets`.
class SupportTicketModel {
  const SupportTicketModel({
    required this.id,
    required this.category,
    required this.subject,
    required this.description,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String category;
  final String subject;
  final String description;
  final String status;
  final DateTime createdAt;
}

/// User playback & streaming preferences.
class PlaybackSettingsModel {
  const PlaybackSettingsModel({
    this.autoPlayNextEpisode = true,
    this.preferredQuality = 'Auto',
    this.wifiOnlyStreaming = false,
  });

  final bool autoPlayNextEpisode;
  final String preferredQuality;
  final bool wifiOnlyStreaming;

  PlaybackSettingsModel copyWith({
    bool? autoPlayNextEpisode,
    String? preferredQuality,
    bool? wifiOnlyStreaming,
  }) {
    return PlaybackSettingsModel(
      autoPlayNextEpisode: autoPlayNextEpisode ?? this.autoPlayNextEpisode,
      preferredQuality: preferredQuality ?? this.preferredQuality,
      wifiOnlyStreaming: wifiOnlyStreaming ?? this.wifiOnlyStreaming,
    );
  }
}
