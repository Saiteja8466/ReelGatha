import 'package:material_ui/material_ui.dart';

/// Publication workflow status matching the PostgreSQL `series` schema.
enum PublicationStatus { draft, scheduled, published, archived }

/// Represents a vertical short-drama series supporting 30-40+ episodes.
class SeriesModel {
  const SeriesModel({
    required this.id,
    required this.title,
    required this.titleTe,
    required this.titleHi,
    required this.description,
    required this.genreId,
    required this.genreName,
    required this.languageCode,
    required this.totalEpisodes,
    required this.freeEpisodesCount,
    required this.seriesPriceInr,
    required this.publicationStatus,
    required this.releaseDate,
    required this.primaryColor,
    required this.accentColor,
    required this.motifSeed,
    this.isFeatured = false,
    this.isPopular = false,
    this.isRecentlyAdded = false,
    this.isTrending = false,
    this.isRecommended = false,
    this.isPremiumOnly = false,
    this.posterUrl,
    this.bannerUrl,
    this.rating = 4.8,
    this.viewsLabel = '1.2M',
    this.creatorId = 'studio_reelgatha',
    this.creatorHandle = '@ReelGathaOriginals',
    this.likesCount = 18400,
  });

  final String id;
  final String title;
  final String titleTe;
  final String titleHi;
  final String description;
  final String genreId;
  final String genreName;
  final String languageCode;
  final int totalEpisodes;
  final int freeEpisodesCount;
  final int seriesPriceInr;
  final PublicationStatus publicationStatus;
  final DateTime releaseDate;
  final Color primaryColor;
  final Color accentColor;
  final int motifSeed;
  final bool isFeatured;
  final bool isPopular;
  final bool isRecentlyAdded;
  final bool isTrending;
  final bool isRecommended;
  final bool isPremiumOnly;
  final String? posterUrl;
  final String? bannerUrl;
  final double rating;
  final String viewsLabel;
  final String creatorId;
  final String creatorHandle;
  final int likesCount;

  String localizedTitle(String appLanguage) {
    return switch (appLanguage) {
      'te' => titleTe,
      'hi' => titleHi,
      _ => title,
    };
  }
}
