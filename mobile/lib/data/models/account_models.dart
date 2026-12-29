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


/// Lifecycle states for a 24-hour ₹2 series unlock pass (`series_purchases`).
enum SeriesPassStatus { active, expired, refunded, revoked }

/// Time-limited 24-hour one-time ₹2 series pass model.
class SeriesPassModel {
  const SeriesPassModel({
    required this.id,
    required this.seriesId,
    required this.transactionId,
    required this.purchasedAt,
    required this.expiresAt,
    this.status = SeriesPassStatus.active,
    this.revokedAt,
  });

  factory SeriesPassModel.fromVerifiedPurchase({
    required String id,
    required String seriesId,
    required String transactionId,
    required DateTime verifiedAt,
  }) {
    final purchasedUtc = verifiedAt.toUtc();
    return SeriesPassModel(
      id: id,
      seriesId: seriesId,
      transactionId: transactionId,
      purchasedAt: purchasedUtc,
      expiresAt: purchasedUtc.add(const Duration(hours: 24)),
      status: SeriesPassStatus.active,
    );
  }

  final String id;
  final String seriesId;
  final String transactionId;
  final DateTime purchasedAt;
  final DateTime expiresAt;
  final SeriesPassStatus status;
  final DateTime? revokedAt;

  bool isActiveAt(DateTime now) {
    if (status != SeriesPassStatus.active || revokedAt != null) {
      return false;
    }
    final utcNow = now.toUtc();
    return !purchasedAt.toUtc().isAfter(utcNow) &&
        expiresAt.toUtc().isAfter(utcNow);
  }

  Duration remainingAt(DateTime now) {
    if (!isActiveAt(now)) return Duration.zero;
    return expiresAt.toUtc().difference(now.toUtc());
  }

  SeriesPassModel copyWith({
    SeriesPassStatus? status,
    DateTime? revokedAt,
  }) {
    return SeriesPassModel(
      id: id,
      seriesId: seriesId,
      transactionId: transactionId,
      purchasedAt: purchasedAt,
      expiresAt: expiresAt,
      status: status ?? this.status,
      revokedAt: revokedAt ?? this.revokedAt,
    );
  }
}

/// Lifecycle states for the optional ₹699/month membership (`subscriptions`).
enum MembershipStatus {
  none,
  active,
  gracePeriod,
  cancelled,
  expired,
  refunded,
  paused,
}

/// Configurable membership benefit flags (`subscriptions.benefits_json`).
class MembershipBenefitsModel {
  const MembershipBenefitsModel({
    this.adFree = true,
    this.premiumSeries = true,
    this.premiumEpisodes = true,
    this.exclusiveContent = true,
  });

  final bool adFree;
  final bool premiumSeries;
  final bool premiumEpisodes;
  final bool exclusiveContent;
}

/// Server-verified monthly membership entitlement state.
class MembershipSubscriptionModel {
  const MembershipSubscriptionModel({
    required this.id,
    required this.planCode,
    required this.provider,
    required this.priceInr,
    required this.status,
    required this.currentPeriodStart,
    required this.currentPeriodEnd,
    required this.autoRenew,
    this.benefits = const MembershipBenefitsModel(),
    this.cancelledAt,
    this.revokedAt,
  });

  static final MembershipSubscriptionModel inactive = MembershipSubscriptionModel(
    id: 'none',
    planCode: 'reelgatha_premium_monthly_699',
    provider: 'google_play',
    priceInr: 699,
    status: MembershipStatus.none,
    currentPeriodStart: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    currentPeriodEnd: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    autoRenew: false,
  );

  final String id;
  final String planCode;
  final String provider;
  final int priceInr;
  final MembershipStatus status;
  final DateTime currentPeriodStart;
  final DateTime currentPeriodEnd;
  final bool autoRenew;
  final MembershipBenefitsModel benefits;
  final DateTime? cancelledAt;
  final DateTime? revokedAt;

  bool isActiveAt(DateTime now) {
    if (revokedAt != null) return false;
    final eligibleStatus =
        status == MembershipStatus.active ||
        status == MembershipStatus.gracePeriod ||
        status == MembershipStatus.cancelled;
    if (!eligibleStatus) return false;

    final utcNow = now.toUtc();
    return !currentPeriodStart.toUtc().isAfter(utcNow) &&
        currentPeriodEnd.toUtc().isAfter(utcNow);
  }

  MembershipSubscriptionModel copyWith({
    MembershipStatus? status,
    DateTime? currentPeriodStart,
    DateTime? currentPeriodEnd,
    bool? autoRenew,
    MembershipBenefitsModel? benefits,
    DateTime? cancelledAt,
    DateTime? revokedAt,
  }) {
    return MembershipSubscriptionModel(
      id: id,
      planCode: planCode,
      provider: provider,
      priceInr: priceInr,
      status: status ?? this.status,
      currentPeriodStart: currentPeriodStart ?? this.currentPeriodStart,
      currentPeriodEnd: currentPeriodEnd ?? this.currentPeriodEnd,
      autoRenew: autoRenew ?? this.autoRenew,
      benefits: benefits ?? this.benefits,
      cancelledAt: cancelledAt ?? this.cancelledAt,
      revokedAt: revokedAt ?? this.revokedAt,
    );
  }
}

/// Daily rewarded-ad quota tracker scoped to `Asia/Kolkata`.
class DailyAdQuotaState {
  const DailyAdQuotaState({
    this.lastQuotaDateIst,
    this.unlocksUsed = 0,
    this.maxDailyQuota = 10,
  });

  final String? lastQuotaDateIst;
  final int unlocksUsed;
  final int maxDailyQuota;
}
