/// Tracks a viewer's latest watch progress for Continue Watching rails.
class WatchProgressModel {
  const WatchProgressModel({
    required this.seriesId,
    required this.episodeNumber,
    required this.progressSeconds,
    required this.durationSeconds,
  });

  final String seriesId;
  final int episodeNumber;
  final int progressSeconds;
  final int durationSeconds;

  double get fraction {
    if (durationSeconds <= 0) return 0;
    return (progressSeconds / durationSeconds).clamp(0.0, 1.0);
  }
}
