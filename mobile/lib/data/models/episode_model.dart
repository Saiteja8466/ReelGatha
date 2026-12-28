import 'package:reelgatha/data/models/series_model.dart';

/// Access control rule for an individual episode.
enum EpisodeAccessRule { free, adOrPurchase, premiumOnly }

/// Represents one vertical short-drama episode inside a series.
class EpisodeModel {
  const EpisodeModel({
    required this.id,
    required this.seriesId,
    required this.episodeNumber,
    required this.title,
    required this.description,
    required this.videoAssetId,
    required this.durationSeconds,
    required this.publicationStatus,
    required this.accessRule,
    this.thumbnailUrl,
  });

  final String id;
  final String seriesId;
  final int episodeNumber;
  final String title;
  final String description;
  final String videoAssetId;
  final int durationSeconds;
  final PublicationStatus publicationStatus;
  final EpisodeAccessRule accessRule;
  final String? thumbnailUrl;

  bool get isFree => accessRule == EpisodeAccessRule.free;

  String get formattedDuration {
    final minutes = durationSeconds ~/ 60;
    final seconds = durationSeconds % 60;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    return '$mm:$ss';
  }
}
