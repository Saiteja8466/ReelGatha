import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/data/models/episode_model.dart';
import 'package:reelgatha/data/models/genre_model.dart';
import 'package:reelgatha/data/models/series_model.dart';

class CastMemberModel {
  const CastMemberModel({
    required this.name,
    required this.role,
    this.characterName = '',
  });

  final String name;
  final String role;
  final String characterName;

  factory CastMemberModel.fromJson(Map<String, dynamic> json) {
    return CastMemberModel(
      name: (json['name'] ?? '').toString(),
      role: (json['role'] ?? 'Cast').toString(),
      characterName: (json['characterName'] ?? '').toString(),
    );
  }
}

class SeasonModel {
  const SeasonModel({
    required this.id,
    required this.seriesId,
    required this.seasonNumber,
    required this.title,
    this.description = '',
  });

  final String id;
  final String seriesId;
  final int seasonNumber;
  final String title;
  final String description;

  factory SeasonModel.fromJson(Map<String, dynamic> json) {
    return SeasonModel(
      id: (json['id'] ?? '').toString(),
      seriesId: (json['series_id'] ?? json['seriesId'] ?? '').toString(),
      seasonNumber: (json['season_number'] ?? json['seasonNumber'] ?? 1) as int,
      title: (json['title'] ?? 'Season 1').toString(),
      description: (json['description'] ?? '').toString(),
    );
  }
}

class WalletTransactionModel {
  const WalletTransactionModel({
    required this.id,
    required this.txType,
    required this.coinsDelta,
    required this.balanceAfter,
    required this.description,
    required this.createdAt,
  });

  final String id;
  final String txType;
  final int coinsDelta;
  final int balanceAfter;
  final String description;
  final DateTime createdAt;

  factory WalletTransactionModel.fromJson(Map<String, dynamic> json) {
    return WalletTransactionModel(
      id: (json['id'] ?? '').toString(),
      txType: (json['txType'] ?? '').toString(),
      coinsDelta: (json['coinsDelta'] as num?)?.toInt() ?? 0,
      balanceAfter: (json['balanceAfter'] as num?)?.toInt() ?? 0,
      description: (json['description'] ?? '').toString(),
      createdAt:
          DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
          DateTime.now().toUtc(),
    );
  }
}

class WalletSummaryModel {
  const WalletSummaryModel({
    required this.balanceCoins,
    required this.lifetimeEarnedCoins,
    required this.lifetimeSpentCoins,
    required this.coinUnlockCost,
    required this.dailyCheckinCoins,
    required this.checkedInToday,
    required this.referralCode,
    required this.referralsCompleted,
    required this.hasAppliedReferral,
    required this.transactions,
  });

  final int balanceCoins;
  final int lifetimeEarnedCoins;
  final int lifetimeSpentCoins;
  final int coinUnlockCost;
  final int dailyCheckinCoins;
  final bool checkedInToday;
  final String? referralCode;
  final int referralsCompleted;
  final bool hasAppliedReferral;
  final List<WalletTransactionModel> transactions;

  factory WalletSummaryModel.empty() => const WalletSummaryModel(
    balanceCoins: 0,
    lifetimeEarnedCoins: 0,
    lifetimeSpentCoins: 0,
    coinUnlockCost: 30,
    dailyCheckinCoins: 15,
    checkedInToday: false,
    referralCode: null,
    referralsCompleted: 0,
    hasAppliedReferral: false,
    transactions: <WalletTransactionModel>[],
  );

  factory WalletSummaryModel.fromJson(Map<String, dynamic> json) {
    final txList = (json['transactions'] as List<dynamic>? ?? <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .map(WalletTransactionModel.fromJson)
        .toList();
    return WalletSummaryModel(
      balanceCoins: (json['balanceCoins'] as num?)?.toInt() ?? 0,
      lifetimeEarnedCoins:
          (json['lifetimeEarnedCoins'] as num?)?.toInt() ?? 0,
      lifetimeSpentCoins: (json['lifetimeSpentCoins'] as num?)?.toInt() ?? 0,
      coinUnlockCost: (json['coinUnlockCost'] as num?)?.toInt() ?? 30,
      dailyCheckinCoins: (json['dailyCheckinCoins'] as num?)?.toInt() ?? 15,
      checkedInToday: json['checkedInToday'] == true,
      referralCode: json['referralCode']?.toString(),
      referralsCompleted: (json['referralsCompleted'] as num?)?.toInt() ?? 0,
      hasAppliedReferral: json['hasAppliedReferral'] == true,
      transactions: txList,
    );
  }
}

class RazorpayOrderModel {
  const RazorpayOrderModel({
    required this.transactionId,
    required this.orderId,
    required this.amountPaise,
    required this.currency,
    required this.keyId,
    required this.razorpayMode,
    required this.isSandbox,
    required this.productType,
    required this.productId,
    required this.productName,
    required this.description,
  });

  final String transactionId;
  final String orderId;
  final int amountPaise;
  final String currency;
  final String keyId;
  final String razorpayMode;
  final bool isSandbox;
  final String productType;
  final String productId;
  final String productName;
  final String description;

  String get displayPrice => '₹${(amountPaise / 100).toStringAsFixed(0)}';

  factory RazorpayOrderModel.fromJson(Map<String, dynamic> json) {
    return RazorpayOrderModel(
      transactionId: (json['transactionId'] ?? '').toString(),
      orderId: (json['orderId'] ?? '').toString(),
      amountPaise: (json['amountPaise'] as num?)?.toInt() ?? 0,
      currency: (json['currency'] ?? 'INR').toString(),
      keyId: (json['keyId'] ?? '').toString(),
      razorpayMode: (json['razorpayMode'] ?? 'sandbox_local').toString(),
      isSandbox: json['isSandbox'] != false,
      productType: (json['productType'] ?? 'series_pass').toString(),
      productId: (json['productId'] ?? '').toString(),
      productName: (json['productName'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
    );
  }
}

class BackendSeriesExtras {
  const BackendSeriesExtras({
    required this.seasons,
    required this.castInfo,
  });

  final List<SeasonModel> seasons;
  final List<CastMemberModel> castInfo;
}

class BackendDtoMapper {
  static Color _hexColor(String? hex, Color fallback) {
    if (hex == null || hex.isEmpty) return fallback;
    final clean = hex.replaceFirst('#', '');
    final parsed = int.tryParse(
      clean.length == 6 ? 'FF$clean' : clean,
      radix: 16,
    );
    return parsed != null ? Color(parsed) : fallback;
  }

  static GenreModel genreFromJson(Map<String, dynamic> json) {
    final slug = (json['slug'] ?? 'drama').toString();
    final iconMap = <String, IconData>{
      'romance': Icons.favorite_rounded,
      'mafia': Icons.local_police_outlined,
      'thriller': Icons.bolt_rounded,
      'fantasy': Icons.auto_awesome_rounded,
      'horror': Icons.nights_stay_rounded,
      'comedy': Icons.theater_comedy_rounded,
      'family': Icons.family_restroom_rounded,
      'mystery': Icons.search_rounded,
      'action': Icons.local_fire_department_rounded,
      'drama': Icons.movie_creation_outlined,
    };
    return GenreModel(
      id: (json['id'] ?? '').toString(),
      slug: slug,
      nameEn: (json['name_en'] ?? json['nameEn'] ?? slug).toString(),
      nameTe: (json['name_te'] ?? json['nameTe'] ?? '').toString(),
      nameHi: (json['name_hi'] ?? json['nameHi'] ?? '').toString(),
      icon: iconMap[slug] ?? Icons.movie_outlined,
      accentColor: _hexColor(
        json['color_hex']?.toString(),
        const Color(0xFFF5C451),
      ),
    );
  }

  static SeriesModel seriesFromJson(Map<String, dynamic> json) {
    final id = (json['id'] ?? '').toString();
    final motifSeed = id.codeUnits.fold<int>(0, (acc, c) => (acc + c) % 100) + 1;
    final viewCount = (json['viewCount'] as num?)?.toInt() ?? 0;
    final viewsLabel = viewCount >= 1000000
        ? '${(viewCount / 1000000).toStringAsFixed(1)}M'
        : viewCount >= 1000
        ? '${(viewCount / 1000).toStringAsFixed(0)}K'
        : '$viewCount';

    return SeriesModel(
      id: id,
      title: (json['title'] ?? '').toString(),
      titleTe: (json['titleTe'] ?? json['title'] ?? '').toString(),
      titleHi: (json['titleHi'] ?? json['title'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      genreId: (json['genreId'] ?? 'genre_drama').toString(),
      genreName: (json['genreName'] ?? 'Drama').toString(),
      languageCode: (json['languageCode'] ?? 'en').toString(),
      totalEpisodes: (json['totalEpisodes'] as num?)?.toInt() ?? 0,
      freeEpisodesCount: (json['freeEpisodesCount'] as num?)?.toInt() ?? 6,
      seriesPriceInr: ((json['seriesPriceInr'] as num?)?.round()) ?? 2,
      publicationStatus: PublicationStatus.published,
      releaseDate:
          DateTime.tryParse((json['releaseDate'] ?? '').toString()) ??
          DateTime(2026, 12, 1),
      primaryColor: const Color(0xFF18181F),
      accentColor: const Color(0xFFF5C451),
      motifSeed: motifSeed,
      isFeatured: json['isFeatured'] == true,
      isPopular: json['isPopular'] == true,
      isRecentlyAdded: json['isRecentlyAdded'] == true,
      isTrending: json['isTrending'] == true,
      isRecommended: json['isRecommended'] == true,
      isPremiumOnly: json['isPremiumOnly'] == true,
      posterUrl: json['posterUrl']?.toString(),
      bannerUrl: json['bannerUrl']?.toString(),
      rating: (json['rating'] as num?)?.toDouble() ?? 4.8,
      viewsLabel: viewsLabel,
      creatorId: (json['creatorId'] ?? 'studio_reelgatha').toString(),
      creatorHandle: (json['creatorHandle'] ?? '@ReelGathaOriginals').toString(),
      likesCount: (json['likesCount'] as num?)?.toInt() ?? 1000,
    );
  }

  static EpisodeModel episodeFromJson(Map<String, dynamic> json) {
    final ruleStr = (json['accessRule'] ?? 'standard').toString();
    final accessRule = switch (ruleStr) {
      'free' => EpisodeAccessRule.free,
      'premium_only' => EpisodeAccessRule.premiumOnly,
      _ => EpisodeAccessRule.adOrPurchase,
    };
    return EpisodeModel(
      id: (json['id'] ?? '').toString(),
      seriesId: (json['seriesId'] ?? '').toString(),
      episodeNumber: (json['episodeNumber'] as num?)?.toInt() ?? 1,
      title: (json['title'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      videoAssetId: (json['videoAssetId'] ?? '').toString(),
      durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 90,
      publicationStatus: PublicationStatus.published,
      accessRule: accessRule,
      thumbnailUrl: json['thumbnailUrl']?.toString(),
    );
  }
}
