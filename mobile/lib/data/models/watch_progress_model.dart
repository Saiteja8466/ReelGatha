/// Tracks a viewer's watch progress for Continue Watching and Watch History.
class WatchProgressModel {
  const WatchProgressModel({
    required this.seriesId,
    required this.episodeNumber,
    required this.progressSeconds,
    required this.durationSeconds,
    this.watchedAt,
  });

  final String seriesId;
  final int episodeNumber;
  final int progressSeconds;
  final int durationSeconds;
  final DateTime? watchedAt;

  double get fraction {
    if (durationSeconds <= 0) return 0;
    return (progressSeconds / durationSeconds).clamp(0.0, 1.0);
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'seriesId': seriesId,
      'episodeNumber': episodeNumber,
      'progressSeconds': progressSeconds,
      'durationSeconds': durationSeconds,
      'watchedAt': watchedAt?.toIso8601String(),
    };
  }

  factory WatchProgressModel.fromJson(Map<String, dynamic> json) {
    final watchedRaw = json['watchedAt'] as String?;
    return WatchProgressModel(
      seriesId: json['seriesId'] as String,
      episodeNumber: (json['episodeNumber'] as num).toInt(),
      progressSeconds: (json['progressSeconds'] as num).toInt(),
      durationSeconds: (json['durationSeconds'] as num).toInt(),
      watchedAt: watchedRaw != null ? DateTime.tryParse(watchedRaw) : null,
    );
  }
}
