/// Core business constants and Phase 1 configuration for ReelGatha.
class AppConstants {
  const AppConstants._();

  static const String appName = 'ReelGatha';
  static const String tagline = 'Every Reel Has a Story.';
  static const String currencySymbol = '₹';
  static const String currencyCode = 'INR';
  static const String timezone = 'Asia/Kolkata';

  // Monetization defaults (server-enforced via Supabase & Play Billing).
  static const int defaultFreeEpisodes = 6;
  static const int maxRewardedAdsPerDay = 10;
  static const int introSeriesPriceInr = 2;
  static const int introSeriesPricePaise = 200;
  static const Duration seriesPassDuration = Duration(hours: 24);
  static const int monthlyMembershipPriceInr = 699;
  static const int monthlyMembershipPricePaise = 69900;

  // Public Google Play product identifiers (non-secret store SKUs).
  static const String seriesPassProductId = 'reelgatha_series_pass_24h_2';
  static const String monthlyMembershipProductId =
      'reelgatha_premium_monthly_699';

  // Pagination size so we never load all 30-40+ episodes simultaneously.
  static const int episodePageSize = 15;

  // Supported UI / content language codes (English primary, Telugu & Hindi ready).
  static const List<String> supportedLanguages = <String>['en', 'te', 'hi'];
}
