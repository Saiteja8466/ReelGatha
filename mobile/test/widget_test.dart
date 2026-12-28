import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/app.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';
import 'package:reelgatha/features/episodes/episode_list_screen.dart';
import 'package:reelgatha/features/series/series_details_screen.dart';

void main() {
  testWidgets('Splash transitions to Home with featured sections', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const ReelGathaApp(splashDelay: Duration(milliseconds: 250)),
    );

    // Verify splash tagline appears immediately.
    expect(find.text('Every Reel Has a Story.'), findsOneWidget);

    // Advance past splash delay + route transition.
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 500));

    // Top of Home renders Continue Watching cleanly without overflow.
    expect(find.text('Continue Watching'), findsOneWidget);

    final homeScroll = find.byType(Scrollable).first;

    // Scroll down to verify Categories, Popular Dramas, and Sponsored placement.
    await tester.scrollUntilVisible(
      find.text('Explore Genres'),
      250,
      scrollable: homeScroll,
    );
    expect(find.text('Explore Genres'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Popular Dramas'),
      250,
      scrollable: homeScroll,
    );
    expect(find.text('Popular Dramas'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('SPONSORED • SAMPLE PLACEMENT'),
      250,
      scrollable: homeScroll,
    );
    expect(find.text('SPONSORED • SAMPLE PLACEMENT'), findsOneWidget);
  });

  testWidgets('Series Details navigates to paginated Episode List', (
    WidgetTester tester,
  ) async {
    final appState = ReelGathaAppState();
    final sampleSeries = appState.repository.getAllSeries().first;

    await tester.pumpWidget(
      MaterialApp(
        home: SeriesDetailsScreen(series: sampleSeries, appState: appState),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(sampleSeries.title), findsOneWidget);

    final detailsScroll = find.byType(Scrollable).first;

    await tester.scrollUntilVisible(
      find.text('Access & Pricing Guide'),
      220,
      scrollable: detailsScroll,
    );
    expect(find.text('Access & Pricing Guide'), findsOneWidget);
    expect(find.text('Episodes 1–6 Free'), findsOneWidget);

    final browseBtn = find.text('Browse All ${sampleSeries.totalEpisodes} Episodes');
    await tester.scrollUntilVisible(
      browseBtn,
      220,
      scrollable: detailsScroll,
    );
    await tester.ensureVisible(browseBtn);
    await tester.pumpAndSettle();
    await tester.tap(browseBtn);
    await tester.pumpAndSettle();

    expect(find.byType(EpisodeListScreen), findsOneWidget);
    expect(
      find.text('Loaded 15 of ${sampleSeries.totalEpisodes} episodes'),
      findsOneWidget,
    );

    // Tapping free Episode 1 shows the preview modal.
    final ep1Finder = find.textContaining('Ep 1:');
    await tester.ensureVisible(ep1Finder);
    await tester.pumpAndSettle();
    await tester.tap(ep1Finder);
    await tester.pumpAndSettle();
    expect(find.text('FREE EPISODE • PHASE 1 PREVIEW'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    // Scroll to Episode 7 (locked) and tap to verify unlock options sheet.
    final epListScroll = find.byType(Scrollable).first;
    final ep7Finder = find.textContaining('Ep 7:');
    await tester.scrollUntilVisible(
      ep7Finder,
      250,
      scrollable: epListScroll,
    );
    await tester.ensureVisible(ep7Finder);
    await tester.pumpAndSettle();
    await tester.tap(ep7Finder);
    await tester.pumpAndSettle();
    expect(find.text('Watch Ad to Unlock (Free)'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    // Scroll down to trigger lazy-loading of page 2 (15 -> 30 episodes).
    final ep16Finder = find.textContaining('Ep 16:');
    await tester.scrollUntilVisible(
      ep16Finder,
      300,
      scrollable: epListScroll,
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Loaded 30 of ${sampleSeries.totalEpisodes} episodes'),
      findsOneWidget,
    );

    // Scroll down to trigger lazy-loading of remaining pages until all episodes load.
    final allLoadedFinder = find.text(
      'All ${sampleSeries.totalEpisodes} episodes loaded.',
    );
    await tester.scrollUntilVisible(
      allLoadedFinder,
      300,
      scrollable: epListScroll,
    );
    await tester.pumpAndSettle();

    expect(allLoadedFinder, findsOneWidget);
    expect(
      find.text('Loaded ${sampleSeries.totalEpisodes} of ${sampleSeries.totalEpisodes} episodes'),
      findsOneWidget,
    );
  });
}
