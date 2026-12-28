/// Core business constants and Phase 1 configuration for ReelGatha.
class AppConstants {
  const AppConstants._();

  static const String appName = 'ReelGatha';
  static const String tagline = 'Every Reel Has a Story.';
  static const String currencySymbol = '₹';
  static const String currencyCode = 'INR';
  static const String timezone = 'Asia/Kolkata';

  // Monetization defaults (server-enforced once backend connects in Phase 5).
  static const int defaultFreeEpisodes = 6;
  static const int maxRewardedAdsPerDay = 10;
  static const int introSeriesPriceInr = 2;
  static const int monthlyMembershipPriceInr = 699;

  // Pagination size so we never load all 30-40+ episodes simultaneously.
  static const int episodePageSize = 15;

  // Supported UI / content language codes (English primary, Telugu & Hindi ready).
  static const List<String> supportedLanguages = <String>['en', 'te', 'hi'];
}
