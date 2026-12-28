/// Localization-ready copy container.
///
/// English (`en`) is active initially; Telugu (`te`) and Hindi (`hi`) mappings
/// are structured so full `.arb` / `AppLocalizations` translation plugs in cleanly.
class AppStrings {
  const AppStrings(this.languageCode);

  final String languageCode;

  static const Map<String, String> languageLabels = <String, String>{
    'en': 'English',
    'te': 'తెలుగు (Telugu)',
    'hi': 'हिन्दी (Hindi)',
  };

  static const Map<String, String> shortLanguageLabels = <String, String>{
    'en': 'EN',
    'te': 'TE',
    'hi': 'HI',
  };

  String get appName => 'ReelGatha';
  String get tagline => switch (languageCode) {
    'te' => 'ప్రతి రీల్‌కు ఒక కథ ఉంది.',
    'hi' => 'हर रील की एक कहानी है।',
    _ => 'Every Reel Has a Story.',
  };

  String get sampleModeBadge => 'SAMPLE CATALOG • PHASE 1 PREVIEW';
  String get homeTab => switch (languageCode) {
    'te' => 'హోమ్',
    'hi' => 'होम',
    _ => 'Home',
  };
  String get feedTab => switch (languageCode) {
    'te' => 'రీల్స్',
    'hi' => 'रील्स',
    _ => 'Reels',
  };
  String get categoriesTab => switch (languageCode) {
    'te' => 'వర్గాలు',
    'hi' => 'श्रेणियाँ',
    _ => 'Categories',
  };
  String get watchlistTab => switch (languageCode) {
    'te' => 'వాచ్‌లిస్ట్',
    'hi' => 'वॉचलिस्ट',
    _ => 'Watchlist',
  };
  String get profileTab => switch (languageCode) {
    'te' => 'ప్రొఫైల్',
    'hi' => 'प्रोफ़ाइल',
    _ => 'Profile',
  };

  String get continueWatching => 'Continue Watching';
  String get popularDramas => 'Popular Dramas';
  String get trendingSeries => 'Trending Series';
  String get recentlyAdded => 'Recently Added';
  String get recommendedDramas => 'Recommended For You';
  String get browseCategories => 'Explore Genres';
  String get sponsoredLabel => 'SPONSORED • SAMPLE PLACEMENT';

  String get watchNow => 'Watch Now';
  String get details => 'Details';
  String get allEpisodes => 'All Episodes';
  String get loadMoreEpisodes => 'Load More Episodes';
}
