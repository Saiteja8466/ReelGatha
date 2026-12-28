/// User profile representation (synced with Supabase `profiles` in Phase 3).
class UserProfileModel {
  const UserProfileModel({
    required this.id,
    required this.fullName,
    required this.email,
    this.phoneNumber,
    this.avatarIndex = 0,
    this.isGuest = true,
  });

  final String id;
  final String fullName;
  final String email;
  final String? phoneNumber;
  final int avatarIndex;
  final bool isGuest;

  static const UserProfileModel guest = UserProfileModel(
    id: 'guest_local_preview',
    fullName: 'Guest Viewer',
    email: 'Sign in to sync across devices',
    avatarIndex: 0,
    isGuest: true,
  );

  UserProfileModel copyWith({
    String? fullName,
    String? email,
    String? phoneNumber,
    int? avatarIndex,
    bool? isGuest,
  }) {
    return UserProfileModel(
      id: id,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      avatarIndex: avatarIndex ?? this.avatarIndex,
      isGuest: isGuest ?? this.isGuest,
    );
  }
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

/// User playback, theme, notification, and privacy preferences.
class PlaybackSettingsModel {
  const PlaybackSettingsModel({
    this.autoPlayNextEpisode = true,
    this.preferredQuality = 'Auto',
    this.wifiOnlyStreaming = false,
    this.amoledHighContrast = false,
    this.notifyNewEpisodes = true,
    this.notifyMembership = true,
    this.notifyPromotions = true,
    this.saveWatchHistory = true,
    this.personalizedRecommendations = true,
  });

  final bool autoPlayNextEpisode;
  final String preferredQuality;
  final bool wifiOnlyStreaming;
  final bool amoledHighContrast;
  final bool notifyNewEpisodes;
  final bool notifyMembership;
  final bool notifyPromotions;
  final bool saveWatchHistory;
  final bool personalizedRecommendations;

  PlaybackSettingsModel copyWith({
    bool? autoPlayNextEpisode,
    String? preferredQuality,
    bool? wifiOnlyStreaming,
    bool? amoledHighContrast,
    bool? notifyNewEpisodes,
    bool? notifyMembership,
    bool? notifyPromotions,
    bool? saveWatchHistory,
    bool? personalizedRecommendations,
  }) {
    return PlaybackSettingsModel(
      autoPlayNextEpisode: autoPlayNextEpisode ?? this.autoPlayNextEpisode,
      preferredQuality: preferredQuality ?? this.preferredQuality,
      wifiOnlyStreaming: wifiOnlyStreaming ?? this.wifiOnlyStreaming,
      amoledHighContrast: amoledHighContrast ?? this.amoledHighContrast,
      notifyNewEpisodes: notifyNewEpisodes ?? this.notifyNewEpisodes,
      notifyMembership: notifyMembership ?? this.notifyMembership,
      notifyPromotions: notifyPromotions ?? this.notifyPromotions,
      saveWatchHistory: saveWatchHistory ?? this.saveWatchHistory,
      personalizedRecommendations:
          personalizedRecommendations ?? this.personalizedRecommendations,
    );
  }
}
