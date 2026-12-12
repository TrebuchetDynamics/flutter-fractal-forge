import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/core/theme/app_theme.dart';
import 'package:flutter_fractals/features/catalog/data/catalog_filter.dart';
import 'package:flutter_fractals/features/catalog/data/catalog_repository.dart';
import 'package:flutter_fractals/features/catalog/fractal_catalog_screen.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

import '../a11y/accent_contrast_test.dart' show contrastRatio;

class _RecordingPreferences extends InMemorySharedPreferencesStore {
  _RecordingPreferences(Map<String, Object> data, {this.ready})
      : super.withData(data);

  final Completer<void>? ready;
  Completer<void>? queryWrite;
  Completer<void>? dimensionWrite;
  final writes = <String>[];

  @override
  Future<Map<String, Object>> getAll() async {
    await ready?.future;
    return super.getAll();
  }

  @override
  Future<bool> setValue(String valueType, String key, Object value) async {
    writes.add(key);
    if (key == 'flutter.catalog_browse_dimension') await dimensionWrite?.future;
    final result = await super.setValue(valueType, key, value);
    if (key == 'flutter.catalog_browse_query') await queryWrite?.future;
    return result;
  }

  @override
  Future<bool> remove(String key) {
    writes.add(key);
    return super.remove(key);
  }
}

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> pumpCatalog(WidgetTester tester,
      {bool openViewer = true, Locale locale = const Locale('en')}) async {
    final registry = ModuleRegistry();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ModuleRegistry>.value(value: registry),
          ChangeNotifierProvider<FractalController>(
            create: (_) => FractalController(registry),
          ),
        ],
        child: MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: FractalCatalogScreen(
              onOpenViewer: openViewer ? null : (duration, family) {},
            ),
          ),
        ),
      ),
    );

    // Bounded pumps instead of pumpAndSettle: catalog shimmer animations repeat.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> showSearch(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('catalogSearchToggleButton')));
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const Key('catalogSearchField')), findsOneWidget);
  }

  void expectDimensionLabel(WidgetTester tester, String label) {
    final menu = find.byKey(const Key('catalogDimensionMenu'));
    final tooltip = find.descendant(of: menu, matching: find.byType(Tooltip));
    expect(tester.widget<Tooltip>(tooltip).message, 'Dimension filter: $label');
  }

  group('catalog search announcements', () {
    final announcements = <String>[];

    setUp(() {
      announcements.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler(SystemChannels.accessibility,
              (message) async {
        if (message is Map && message['type'] == 'announce') {
          announcements.add((message['data'] as Map)['message'] as String);
        }
        return null;
      });
    });

    testWidgets('announces the filtered count once after three quick edits',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        'catalog_browse_collection': '@favorites',
        'catalog_favorite_ids': [
          'core.mandelbrot',
          'core.mandelbulb',
          'core.barnsley_fern',
        ],
      });
      await pumpCatalog(tester);
      await showSearch(tester);

      final field = find.byKey(const Key('catalogSearchField'));
      await tester.enterText(field, 'M');
      await tester.pump(const Duration(milliseconds: 50));
      await tester.enterText(field, 'Ma');
      await tester.pump(const Duration(milliseconds: 50));
      await tester.enterText(field, 'Man');
      await tester.pump(const Duration(milliseconds: 299));
      expect(announcements, isEmpty);

      await tester.pump(const Duration(milliseconds: 1));
      expect(announcements, ['2 results']);
      expect(find.text('2 results'), findsNothing);
      expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);

      // Moving the cursor notifies the controller without changing the query.
      tester.testTextInput.updateEditingValue(const TextEditingValue(
        text: 'Man',
        selection: TextSelection.collapsed(offset: 1),
      ));
      await tester.pump(const Duration(milliseconds: 300));
      expect(announcements, ['2 results']);

      await tester.enterText(field, 'man ');
      await tester.pump(const Duration(milliseconds: 300));
      expect(announcements, ['2 results']);

      await tester.tap(find.byTooltip('Clear search'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.widget<TextField>(field).controller!.text, isEmpty);
      expect(announcements, ['2 results']);
    });

    testWidgets('announces the empty state once and stays silent on deletion',
        (tester) async {
      await pumpCatalog(tester);
      await showSearch(tester);

      final field = find.byKey(const Key('catalogSearchField'));
      await tester.enterText(field, 'zzzz-no-such-fractal');
      await tester.pump(const Duration(milliseconds: 300));
      const emptyMessage = 'No fractals match your search.';
      expect(find.text(emptyMessage), findsOneWidget);
      expect(announcements, [emptyMessage]);

      await tester.enterText(field, '');
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(emptyMessage), findsNothing);
      expect(announcements, [emptyMessage]);
    });
  });

  testWidgets('Catalog search hint has at least 7:1 contrast', (tester) async {
    await pumpCatalog(tester);
    await showSearch(tester);

    final field =
        tester.widget<TextField>(find.byKey(const Key('catalogSearchField')));
    final hintColor = field.decoration!.hintStyle!.color!;
    final contrast = (hintColor.computeLuminance() + 0.05) /
        (AppColors.surfaceVariant.computeLuminance() + 0.05);
    expect(contrast, greaterThanOrEqualTo(7.0));
  });

  testWidgets('Catalog search filters fractal modules', (tester) async {
    await pumpCatalog(tester);
    await showSearch(tester);

    await tester.enterText(
      find.byKey(const Key('catalogSearchField')),
      'Julia',
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Julia'), findsWidgets);
    expect(find.text('Mandelbrot'), findsNothing);

    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('Catalog jumps to the first result after the query changes',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(411, 914));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpCatalog(tester);
    await showSearch(tester);

    final field = find.byKey(const Key('catalogSearchField'));
    final results = find.byType(CustomScrollView);
    final scroll = tester.widget<CustomScrollView>(results).controller!;
    await tester.enterText(field, 'mandel');
    await tester.pump(const Duration(milliseconds: 300));
    final firstCard = find.byWidgetPredicate((widget) {
      final key = widget.key;
      return key is ValueKey<String> &&
          key.value.startsWith('catalogModuleCard_');
    }).first;
    expect(tester.widget(firstCard).key,
        const Key('catalogModuleCard_core.mandelbrot'));

    await tester.drag(results, const Offset(0, -1500));
    await tester.pump();
    final scrolledOffset = scroll.offset;
    expect(scrolledOffset, greaterThan(0));

    await tester.enterText(field, 'Mandelbrot');
    await tester.pump(const Duration(milliseconds: 299));
    expect(scroll.offset, scrolledOffset);
    await tester.pump(const Duration(milliseconds: 1));

    expect(scroll.offset, 0);
    expect(
      find.byKey(const Key('catalogModuleCard_core.mandelbrot')).hitTestable(),
      findsOneWidget,
    );
  });

  testWidgets('typing five characters filters once, after the debounce',
      (tester) async {
    await pumpCatalog(tester);
    await showSearch(tester);
    await tester.pump(const Duration(seconds: 1));
    var passes = 0;
    CatalogFilter.onApplyForTesting = () => passes++;
    addTearDown(() => CatalogFilter.onApplyForTesting = null);

    final field = find.byKey(const Key('catalogSearchField'));
    for (final text in ['J', 'Ju', 'Jul', 'Juli', 'Julia']) {
      await tester.enterText(field, text);
      await tester.pump(const Duration(milliseconds: 50));
      expect(passes, 0,
          reason: 'typing $text must not filter before the debounce');
      expect(find.byKey(const ValueKey('clear')), findsOneWidget);
    }

    // Text scaling rebuilds the catalog while the debounced query is pending.
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.platformDispatcher.textScaleFactorTestValue = 1.1;
    await tester.pump(const Duration(milliseconds: 249));
    expect(passes, 0);

    await tester.pump(const Duration(milliseconds: 1));
    expect(passes, 1);
    expect(find.byKey(const Key('catalogModuleCard_core.julia')), findsOneWidget);
    expect(find.text('Mandelbrot'), findsNothing);

    tester.platformDispatcher.clearTextScaleFactorTestValue();
    await tester.pump(const Duration(seconds: 3));
    expect(passes, 1,
        reason: 'rebuilding with the applied query must reuse the result');
  });

  testWidgets('Catalog restores persisted search, filter and scroll state',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'catalog_browse_query': 'Mandelbrot',
      'catalog_browse_category': 'Escape-Time',
      'catalog_browse_scroll_offset': 120.0,
    });

    await pumpCatalog(tester);
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('catalogSearchField')), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('catalogSearchField')))
          .controller!
          .text,
      'Mandelbrot',
    );
    expect(find.text('Mandelbrot'), findsWidgets);
    expect(find.text('Barnsley Fern'), findsNothing);
    final results = tester.widget<CustomScrollView>(find.byType(CustomScrollView));
    expect(results.controller!.offset, 120.0);
  });

  group('category chips with no matches', () {
    // Category rail chip keys (All included, collection chips excluded),
    // in on-screen order.
    List<String> railChips(WidgetTester tester) {
      final elements = find
          .byWidgetPredicate((widget) =>
              widget.key is ValueKey<String> &&
              (widget.key! as ValueKey<String>)
                  .value
                  .startsWith('catalogCategoryChip_') &&
              widget.key != const Key('catalogCategoryChip_favorites') &&
              widget.key != const Key('catalogCategoryChip_recent'))
          .evaluate()
          .toList()
        ..sort((a, b) => tester
            .getRect(find.byWidget(a.widget))
            .left
            .compareTo(tester.getRect(find.byWidget(b.widget)).left));
      return [
        for (final element in elements)
          (element.widget.key! as ValueKey<String>).value.substring(20),
      ];
    }

    bool isSelected(WidgetTester tester, String chip) =>
        tester
            .getSemantics(find.byKey(Key('catalogCategoryChip_$chip')))
            .flagsCollection
            .isSelected ==
        Tristate.isTrue;

    String semanticsLabel(WidgetTester tester, String chip) =>
        tester.getSemantics(find.byKey(Key('catalogCategoryChip_$chip'))).label;

    Future<void> search(WidgetTester tester, String query) async {
      await tester.enterText(find.byKey(const Key('catalogSearchField')), query);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
    }

    // 'sierpinski' matches entries in exactly these two categories.
    const sierpinskiChips = [
      'all',
      'complex_dynamics',
      'ifs_and_geometric_constructions',
    ];

    testWidgets('a search hides the categories it does not match',
        (tester) async {
      await pumpCatalog(tester);
      await showSearch(tester);
      await search(tester, 'sierpinski');

      expect(railChips(tester), sierpinskiChips);
      expect(find.byKey(const Key('catalogCategoryChip_root_finding')),
          findsNothing);
      // Collection chips stay.
      expect(find.byKey(const Key('catalogCategoryChip_favorites')),
          findsOneWidget);
      expect(find.byKey(const Key('catalogCategoryChip_recent')),
          findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('the selected category stays when the search misses it',
        (tester) async {
      await pumpCatalog(tester);
      final rootFinding = find.byKey(const Key('catalogCategoryChip_root_finding'));
      await tester.ensureVisible(rootFinding);
      await tester.pump();
      await tester.tap(rootFinding);
      await tester.pump(const Duration(milliseconds: 300));
      await showSearch(tester);
      await search(tester, 'sierpinski');

      expect(railChips(tester), [...sierpinskiChips, 'root_finding']);
      expect(isSelected(tester, 'root_finding'), isTrue);
      expect(semanticsLabel(tester, 'root_finding'), contains('0 fractals'));
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('the category swipe visits only categories with matches',
        (tester) async {
      await pumpCatalog(tester);
      await showSearch(tester);
      await search(tester, 'sierpinski');
      // Swipes are ignored while the search field has focus.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();

      final visited = <String>[];
      for (var i = 0; i < 4; i++) {
        visited.add(railChips(tester).singleWhere(
            (chip) => isSelected(tester, chip)));
        await tester.fling(
          find.byKey(const Key('catalogCategorySwipeArea')),
          const Offset(-500, 0),
          1000,
        );
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump();
      }
      // The swipe stops at the last visible category.
      expect(visited, [...sierpinskiChips, sierpinskiChips.last]);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('clearing the search brings every chip back in place',
        (tester) async {
      await pumpCatalog(tester);
      await showSearch(tester);
      final before = railChips(tester);
      expect(before.length, greaterThan(sierpinskiChips.length));

      await search(tester, 'sierpinski');
      expect(railChips(tester), sierpinskiChips);
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();

      expect(railChips(tester), before);
      await tester.pump(const Duration(seconds: 3));
    });

    Future<void> chooseDimension(WidgetTester tester, String key) async {
      await tester.tap(find.byKey(const Key('catalogDimensionMenu')));
      await tester.pumpAndSettle();
      final item = find.byKey(Key('catalogDimensionChip_$key'));
      await tester.ensureVisible(item);
      await tester.tap(item);
      await tester.pumpAndSettle();
    }

    testWidgets('the 3D filter hides categories without 3D entries',
        (tester) async {
      await pumpCatalog(tester);
      final before = railChips(tester);
      await chooseDimension(tester, '3d');

      final after = railChips(tester);
      expect(after.length, lessThan(before.length));
      expect(after.first, 'all');
      // Same relative order, nothing added.
      expect(before.where(after.contains).toList(), after);
      for (final chip in after.skip(1)) {
        expect(semanticsLabel(tester, chip), isNot(contains(' 0 fractals')),
            reason: '$chip has no 3D entries');
      }

      // A selected category without 3D entries stays, at its own place.
      final hidden = before.firstWhere((chip) => !after.contains(chip));
      await chooseDimension(tester, 'all');
      final hiddenChip = find.byKey(Key('catalogCategoryChip_$hidden'));
      await tester.ensureVisible(hiddenChip);
      await tester.pumpAndSettle();
      await tester.tap(hiddenChip);
      await tester.pumpAndSettle();

      // The menu no longer allows choosing 3D in this category. Restore the
      // combination through saved browsing state to exercise the empty chip.
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(const SizedBox.shrink());
      await prefs.setInt(
          'catalog_browse_dimension', CatalogDimensionFilter.threeD.index);
      await pumpCatalog(tester);
      expectDimensionLabel(tester, '3D');
      expect(railChips(tester),
          before.where((chip) => after.contains(chip) || chip == hidden));
      expect(isSelected(tester, hidden), isTrue);
      await tester.pump(const Duration(seconds: 3));
    });
  });

  testWidgets('Catalog searches dimension and name together', (tester) async {
    await pumpCatalog(tester);
    await showSearch(tester);
    await tester.enterText(
      find.byKey(const Key('catalogSearchField')),
      '3d mandelbulb',
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Mandelbulb'), findsWidgets);
    expect(find.text('Mandelbrot'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('Changing category preserves the catalog scroll position',
      (tester) async {
    await pumpCatalog(tester);

    final results = find.byType(CustomScrollView);
    final scroll = tester.widget<CustomScrollView>(results).controller!;
    scroll.jumpTo(600);
    await tester.pump();
    expect(scroll.offset, 600);

    await tester
        .tap(find.byKey(const Key('catalogCategoryChip_complex_dynamics')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(scroll.offset, 600);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('catalog_browse_category'), 'Complex dynamics');
    expect(prefs.getDouble('catalog_browse_scroll_offset'), closeTo(600, 0.1));
  });

  testWidgets('Catalog browse persistence writes only the offset on scroll',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = _RecordingPreferences({});
    SharedPreferencesStorePlatform.instance = store;
    await pumpCatalog(tester);
    await tester.pump(const Duration(milliseconds: 300));
    store.writes.clear();

    final scrollable = find.byWidgetPredicate(
      (widget) =>
          widget is Scrollable && widget.axisDirection == AxisDirection.down,
    );
    tester.state<ScrollableState>(scrollable).position.jumpTo(600);
    await tester.pump(const Duration(milliseconds: 300));

    expect(store.writes, ['flutter.catalog_browse_scroll_offset']);
  });

  testWidgets('Catalog scroll offset survives an earlier pending browse save',
      (tester) async {
    final store = _RecordingPreferences({});
    SharedPreferencesStorePlatform.instance = store;
    await pumpCatalog(tester);
    await tester.pump(const Duration(milliseconds: 300));

    final queryWrite = store.queryWrite = Completer<void>();
    await tester
        .tap(find.byKey(const Key('catalogCategoryChip_complex_dynamics')));
    await tester.pump();
    expect(store.writes, contains('flutter.catalog_browse_query'));

    final scrollable = find.byWidgetPredicate(
      (widget) =>
          widget is Scrollable && widget.axisDirection == AxisDirection.down,
    );
    tester.state<ScrollableState>(scrollable).position.jumpTo(600);
    await tester.pump(const Duration(milliseconds: 300));
    queryWrite.complete();
    await tester.pump();

    final saved = await store.getAll();
    expect(saved['flutter.catalog_browse_scroll_offset'], closeTo(600, 0.1));
  });

  testWidgets(
      'Catalog browse persistence merges favorites after a delayed load',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final ready = Completer<void>();
    final store = _RecordingPreferences({
      'flutter.catalog_browse_query': 'Barnsley Fern',
      'flutter.catalog_favorite_ids': <String>['core.barnsley_fern'],
      'flutter.catalog_recent_ids': <String>['core.julia', 'core.mandelbrot'],
    }, ready: ready);
    SharedPreferencesStorePlatform.instance = store;
    await pumpCatalog(tester, openViewer: false);
    await showSearch(tester);
    await tester.enterText(
      find.byKey(const Key('catalogSearchField')),
      'Mandelbrot',
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const Key('catalogFavorite_core.mandelbrot')));
    await tester
        .tap(find.byKey(const Key('catalogModuleCard_core.mandelbrot')));
    expect(store.writes, isEmpty);

    ready.complete();
    await tester.pump();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('catalog_favorite_ids'),
        unorderedEquals(['core.barnsley_fern', 'core.mandelbrot']));
    expect(prefs.getStringList('catalog_recent_ids'),
        ['core.mandelbrot', 'core.julia']);
    expect(prefs.getString('catalog_browse_query'), 'Mandelbrot');
    expect(store.writes.where((key) => key == 'flutter.catalog_favorite_ids'),
        hasLength(1));
  });

  testWidgets('Catalog favorites persist and filter the grid', (tester) async {
    await pumpCatalog(tester);
    await showSearch(tester);
    await tester.enterText(
      find.byKey(const Key('catalogSearchField')),
      'Mandelbrot',
    );
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(
      find.byKey(const Key('catalogFavorite_core.mandelbrot')),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('catalogSearchToggleButton')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('catalogCategoryChip_favorites')));
    await tester.pump();

    expect(find.text('Mandelbrot'), findsWidgets);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('catalog_favorite_ids'), ['core.mandelbrot']);

    await tester.tap(find.byKey(const Key('catalogFavorite_core.mandelbrot')));
    await tester.pump();
    expect(find.byKey(const Key('catalogModuleCard_core.mandelbrot')),
        findsNothing);
    expect(prefs.getStringList('catalog_favorite_ids'), isEmpty);
  });

  testWidgets('Opening a module records it in the recent filter',
      (tester) async {
    await pumpCatalog(tester);
    await showSearch(tester);
    await tester.enterText(
      find.byKey(const Key('catalogSearchField')),
      'Mandelbrot',
    );
    await tester.pump(const Duration(milliseconds: 300));

    await tester
        .tap(find.byKey(const Key('catalogModuleCard_core.mandelbrot')));
    await tester.runAsync(() async {
      await Future<void>.delayed(Duration.zero);
    });
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('catalog_recent_ids'), ['core.mandelbrot']);
  });

  testWidgets('Opening a module unfocuses search without clearing the query',
      (tester) async {
    await pumpCatalog(tester);
    final field = find.byKey(const Key('catalogSearchField'));
    await tester.enterText(field, 'Mandelbrot');
    await tester.pump(const Duration(milliseconds: 300));
    final search = tester.widget<TextField>(field);
    expect(search.focusNode!.hasFocus, isTrue);

    await tester.tap(find.byKey(const Key('catalogModuleCard_core.mandelbrot')));
    await tester.runAsync(() async {
      await Future<void>.delayed(Duration.zero);
    });
    expect(search.focusNode!.hasFocus, isFalse);
    expect(search.controller!.text, 'Mandelbrot');
  });

  testWidgets('Catalog renders category chips in a separate rail',
      (tester) async {
    await pumpCatalog(tester);

    expect(find.byKey(const Key('catalogCategoryChip_all')), findsOneWidget);
    expect(find.byKey(const Key('catalogCategoryScroll')), findsOneWidget);
    await tester.tap(find.byKey(const Key('catalogDimensionMenu')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('catalogDimensionChip_all')), findsOneWidget);
    expect(find.byKey(const Key('catalogDimensionChip_2d')), findsOneWidget);
    expect(find.byKey(const Key('catalogDimensionChip_3d')), findsOneWidget);
    expect(find.byKey(const Key('catalogDimensionChip_kaleidoscope')),
        findsNothing);
    expect(find.text('All categories'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  });

  testWidgets('a saved legacy Kaleidoscope dimension loads and saves as All',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'catalog_browse_dimension': CatalogDimensionFilter.kaleidoscope.index,
    });
    await pumpCatalog(tester);
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    expect(prefs.getInt('catalog_browse_dimension'),
        CatalogDimensionFilter.all.index);
    expectDimensionLabel(tester, 'All dimensions');

    // Count the available cards without scrolling the lazy grids. Start Here
    // repeats cards from the Explore sections and is not part of this count.
    final startHere = find.descendant(
      of: find.byKey(const Key('catalogSectionGrid_start_here')),
      matching: find.byType(SliverGrid),
    );
    final featuredGrid = tester.widget<SliverGrid>(startHere);
    final listedCount = tester
        .widgetList<SliverGrid>(find.byType(SliverGrid, skipOffstage: false))
        .where((grid) => grid != featuredGrid)
        .fold(0, (count, grid) => count + grid.delegate.estimatedChildCount!);
    final registry =
        tester.element(find.byType(FractalCatalogScreen)).read<ModuleRegistry>();
    expect(listedCount,
        CatalogRepository.fromRegistry(registry).exploreEntries.length);

    await tester.tap(find.byKey(const Key('catalogDimensionMenu')));
    await tester.pumpAndSettle();
    final allChoice = find.byKey(const Key('catalogDimensionChip_all'));
    expect(
      tester.widget<CheckedPopupMenuItem<CatalogDimensionFilter>>(allChoice)
          .checked,
      isTrue,
    );
    expect(find.byKey(const Key('catalogDimensionChip_kaleidoscope')),
        findsNothing);

    await tester.tap(find.byKey(const Key('catalogDimensionChip_3d')));
    await tester.pumpAndSettle();
    await prefs.reload();
    expect(prefs.getInt('catalog_browse_dimension'),
        CatalogDimensionFilter.threeD.index);
  });

  testWidgets('a failed legacy dimension write does not block browse restore',
      (tester) async {
    final store = _RecordingPreferences({
      'flutter.catalog_browse_dimension':
          CatalogDimensionFilter.kaleidoscope.index,
      'flutter.catalog_browse_query': 'Mandelbrot',
    });
    final dimensionWrite = store.dimensionWrite = Completer<void>();
    SharedPreferencesStorePlatform.instance = store;
    await pumpCatalog(tester);

    expect(store.writes, ['flutter.catalog_browse_dimension']);
    final searchField = find.byKey(const Key('catalogSearchField'));
    expect(tester.widget<TextField>(searchField).controller!.text, 'Mandelbrot');
    expectDimensionLabel(tester, 'All dimensions');

    store.dimensionWrite = null;
    dimensionWrite.completeError(PlatformException(code: 'write-failed'));
    await tester.pump();
    expect(tester.takeException(), isNull);

    await tester.enterText(searchField, 'Barnsley Fern');
    await tester.pump(const Duration(milliseconds: 300));
    final saved = await store.getAll();
    expect(saved['flutter.catalog_browse_query'], 'Barnsley Fern');
    expect(saved['flutter.catalog_browse_dimension'],
        CatalogDimensionFilter.all.index);
  });

  for (final index in [-1, CatalogDimensionFilter.values.length]) {
    testWidgets('out-of-range saved dimension $index loads and saves as All',
        (tester) async {
      SharedPreferences.setMockInitialValues({'catalog_browse_dimension': index});
      await pumpCatalog(tester);
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      expect(prefs.getInt('catalog_browse_dimension'),
          CatalogDimensionFilter.all.index);
      expectDimensionLabel(tester, 'All dimensions');
    });
  }

  for (final saved in [
    CatalogDimensionFilter.all,
    CatalogDimensionFilter.twoD,
    CatalogDimensionFilter.threeD,
  ]) {
    testWidgets('a saved ${saved.name} dimension loads unchanged',
        (tester) async {
      SharedPreferences.setMockInitialValues(
          {'catalog_browse_dimension': saved.index});
      await pumpCatalog(tester);
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      expect(prefs.getInt('catalog_browse_dimension'), saved.index);
      final label = switch (saved) {
        CatalogDimensionFilter.twoD => '2D',
        CatalogDimensionFilter.threeD => '3D',
        _ => 'All dimensions',
      };
      expectDimensionLabel(tester, label);
    });
  }

  testWidgets('search field shows a Search key without autocorrect',
      (tester) async {
    await pumpCatalog(tester);
    final field = tester.widget<TextField>(
        find.byKey(const Key('catalogSearchField')));
    expect(field.textInputAction, TextInputAction.search);
    expect(field.autocorrect, isFalse);
    expect(field.enableSuggestions, isFalse);
  });

  testWidgets('the Search key applies the query at once and closes the keyboard',
      (tester) async {
    await pumpCatalog(tester);
    await showSearch(tester);
    final field = find.byKey(const Key('catalogSearchField'));
    expect(find.byKey(const Key('catalogStartHereCard_core.julia')),
        findsOneWidget);

    await tester.enterText(field, 'mandelbulb');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    // No debounce wait: one frame after the key press.
    await tester.pump();

    expect(find.byKey(const Key('catalogStartHereCard_core.julia')),
        findsNothing);
    expect(find.byKey(const Key('catalogModuleCard_core.mandelbulb')),
        findsOneWidget);
    expect(tester.widget<TextField>(field).focusNode!.hasFocus, isFalse);
    await tester.pumpAndSettle();
  });

  const searchSuggestion = 'Try a family name such as Julia or Lyapunov.';

  testWidgets('a search with no matches suggests what to try', (tester) async {
    await pumpCatalog(tester);
    await showSearch(tester);
    final field = find.byKey(const Key('catalogSearchField'));
    await tester.enterText(field, 'zzzz-no-such-fractal');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(find.text('No fractals match your search.'), findsOneWidget);
    expect(find.text(searchSuggestion), findsOneWidget);

    // The suggestion leads somewhere: the named family has matches.
    await tester.enterText(field, 'Lyapunov');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(find.text('No fractals match your search.'), findsNothing);
  });

  group('catalog empty states', () {
    const favoritesMessage =
        'No favorites yet. Tap the star on a fractal to keep it here.';
    const searchMessage = 'No fractals match your search.';
    const clearButton = Key('catalogClearSearchButton');

    for (final (collection, message, icon) in const [
      ('favorites', favoritesMessage, Icons.star_border_rounded),
      (
        'recent',
        'Nothing opened yet. Fractals you open appear here.',
        Icons.history_rounded
      ),
    ]) {
      testWidgets('empty $collection explains the collection and opens Explore',
          (tester) async {
        await pumpCatalog(tester);
        await tester.tap(find.byKey(Key('catalogCategoryChip_$collection')));
        await tester.pumpAndSettle();

        expect(find.text(message), findsOneWidget);
        expect(find.bySemanticsLabel(message), findsOneWidget);
        expect(find.byIcon(icon), findsOneWidget);
        expect(find.text(searchMessage), findsNothing);
        expect(find.text('Clear all'), findsNothing);
        expect(find.byKey(clearButton), findsNothing);

        await tester.tap(find.widgetWithText(TextButton, 'Go to Explore'));
        await tester.pumpAndSettle();
        expect(find.text(message), findsNothing);
        final explore = find.byKey(const Key('catalogCollectionChip_explore'));
        expect(tester.getSemantics(explore).flagsCollection.isSelected,
            Tristate.isTrue);
        expect(find.byKey(const Key('catalogStartHereCard_core.mandelbrot')),
            findsOneWidget);
      });
    }

    testWidgets('a query in Favorites keeps the search empty state',
        (tester) async {
      await pumpCatalog(tester);
      await tester.tap(find.byKey(const Key('catalogCategoryChip_favorites')));
      await tester.pump();
      await tester.enterText(
          find.byKey(const Key('catalogSearchField')), 'zzzz-no-such-fractal');
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text(favoritesMessage), findsNothing);
      expect(find.text(searchMessage), findsOneWidget);
      expect(find.text(searchSuggestion), findsOneWidget);
      expect(find.byKey(clearButton), findsOneWidget);
      expect(find.text('Go to Explore'), findsNothing);
    });

    for (final (filter, value) in [
      ('category', 'Root finding'),
      ('dimension', CatalogDimensionFilter.threeD.index),
    ]) {
      testWidgets('a $filter filter hiding favorites keeps the search state',
          (tester) async {
        SharedPreferences.setMockInitialValues({
          'catalog_browse_collection': '@favorites',
          'catalog_favorite_ids': ['core.mandelbrot'],
          'catalog_browse_$filter': value,
        });
        await pumpCatalog(tester);
        expect(find.text(favoritesMessage), findsNothing);
        expect(find.text(searchMessage), findsOneWidget);
        expect(find.text(searchSuggestion), findsNothing);
        expect(find.widgetWithText(TextButton, 'Clear all'), findsOneWidget);
      });
    }
  });

  testWidgets('the search suggestion is translated', (tester) async {
    await pumpCatalog(tester, locale: const Locale('es'));
    await showSearch(tester);
    await tester.enterText(
        find.byKey(const Key('catalogSearchField')), 'zzzz-no-such-fractal');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(
        find.text('Prueba con un nombre de familia, como Julia o Lyapunov.'),
        findsOneWidget);
  });

  testWidgets('search remains visible and toolbar close preserves the query',
      (tester) async {
    await pumpCatalog(tester);
    final field = find.byKey(const Key('catalogSearchField'));
    expect(field, findsOneWidget);
    await showSearch(tester);
    await tester.enterText(field, 'Mandelbrot');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const Key('catalogSearchToggleButton')));
    await tester.pump();
    expect(tester.widget<TextField>(field).controller!.text, 'Mandelbrot');
    expect(tester.widget<TextField>(field).focusNode!.hasFocus, isFalse);
    expect(find.byKey(const Key('catalogCategoryScroll')), findsOneWidget);
    // Categories that match the query stay in the rail (#479 hides the rest).
    expect(find.byKey(const Key('catalogCategoryChip_complex_dynamics')),
        findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('catalog_browse_query'), 'Mandelbrot');
  });

  testWidgets('family, favorites and search are independent refinements',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'catalog_browse_query': 'Mandelbrot',
      'catalog_favorite_ids': ['core.mandelbrot', 'core.barnsley_fern'],
    });
    await pumpCatalog(tester);
    await tester
        .tap(find.byKey(const Key('catalogCategoryChip_complex_dynamics')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('catalogCategoryChip_favorites')));
    await tester.pump();
    expect(find.byKey(const Key('catalogModuleCard_core.mandelbrot')),
        findsOneWidget);
    expect(find.byKey(const Key('catalogModuleCard_core.barnsley_fern')),
        findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('catalog_browse_category'), 'Complex dynamics');
    expect(prefs.getString('catalog_browse_collection'), '@favorites');
    expect(prefs.getString('catalog_browse_query'), 'Mandelbrot');
    await tester.tap(find.byKey(const Key('catalogCollectionChip_explore')));
    await tester.pump();
    expect(prefs.getString('catalog_browse_category'), 'Complex dynamics');
    expect(prefs.getString('catalog_browse_collection'), isNull);
  });

  group('dimension menu choices with no matches', () {
    CheckedPopupMenuItem<CatalogDimensionFilter> item(
            WidgetTester tester, String key) =>
        tester.widget<CheckedPopupMenuItem<CatalogDimensionFilter>>(
            find.byKey(Key('catalogDimensionChip_$key')));

    Future<void> searchAndOpenMenu(WidgetTester tester) async {
      // 'barnsley' matches only 2D entries.
      await tester.enterText(
        find.byKey(const Key('catalogSearchField')),
        'barnsley',
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const Key('catalogDimensionMenu')));
      await tester.pumpAndSettle();
    }

    testWidgets('a dimension with no matches is disabled', (tester) async {
      await pumpCatalog(tester);
      await searchAndOpenMenu(tester);

      expect(find.text('3D · 0'), findsOneWidget);
      expect(item(tester, '3d').enabled, isFalse);
      expect(item(tester, 'all').enabled, isTrue);
      expect(item(tester, '2d').enabled, isTrue);

      await tester.tap(find.byKey(const Key('catalogDimensionChip_3d')),
          warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(item(tester, 'all').checked, isTrue);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('catalogModuleCard_core.barnsley_fern')),
          findsOneWidget);
    });

    testWidgets('the current dimension stays enabled with no matches',
        (tester) async {
      SharedPreferences.setMockInitialValues({'catalog_browse_dimension': 2});
      await pumpCatalog(tester);
      await searchAndOpenMenu(tester);

      expect(find.text('3D · 0'), findsOneWidget);
      expect(item(tester, '3d').enabled, isTrue);
      expect(item(tester, '3d').checked, isTrue);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    });
  });

  testWidgets('dimension filter intersects the collection and family',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'catalog_browse_category': 'IFS and geometric constructions',
      'catalog_browse_collection': '@favorites',
      'catalog_favorite_ids': [
        'core.apollonian_gasket',
        'core.apollonian_sphere_packing_3d'
      ],
    });
    await pumpCatalog(tester);
    await tester.tap(find.byKey(const Key('catalogDimensionMenu')));
    await tester.pumpAndSettle();
    final dimension = find.byKey(const Key('catalogDimensionChip_3d'));
    await tester.ensureVisible(dimension);
    await tester.tap(dimension);
    await tester.pump();
    expect(
        find.byKey(
            const Key('catalogModuleCard_core.apollonian_sphere_packing_3d')),
        findsOneWidget);
    expect(find.byKey(const Key('catalogModuleCard_core.apollonian_gasket')),
        findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('catalog_browse_dimension'), 2);
    expect(prefs.getString('catalog_browse_collection'), '@favorites');
    expect(prefs.getString('catalog_browse_category'),
        'IFS and geometric constructions');
  });

  for (final collection in ['@favorites', '@recent']) {
    testWidgets('legacy $collection category migrates without losing IDs',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        'catalog_browse_category': collection,
        'catalog_favorite_ids': ['core.mandelbrot', 'missing.saved.id'],
        'catalog_recent_ids': ['core.barnsley_fern', 'missing.recent.id'],
      });
      await pumpCatalog(tester);
      final expected =
          collection == '@favorites' ? 'mandelbrot' : 'barnsley_fern';
      expect(
          find.byKey(Key('catalogModuleCard_core.$expected')), findsOneWidget);
      // A category with entries in this collection (#479 hides the others).
      final category = collection == '@favorites'
          ? 'complex_dynamics'
          : 'ifs_and_geometric_constructions';
      await tester.tap(find.byKey(Key('catalogCategoryChip_$category')));
      await tester.pump();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('catalog_browse_collection'), collection);
      expect(prefs.getStringList('catalog_favorite_ids'),
          ['core.mandelbrot', 'missing.saved.id']);
      expect(prefs.getStringList('catalog_recent_ids'),
          ['core.barnsley_fern', 'missing.recent.id']);
    });
  }

  testWidgets('stale category clears only the obsolete refinement',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'catalog_browse_category': 'Obsolete category',
      'catalog_browse_query': 'Mandelbrot',
      'catalog_favorite_ids': ['core.mandelbrot'],
      'catalog_recent_ids': ['core.julia'],
    });
    await pumpCatalog(tester);
    expect(find.byKey(const Key('catalogModuleCard_core.mandelbrot')),
        findsOneWidget);
    await tester.tap(find.byKey(const Key('catalogCategoryChip_favorites')));
    await tester.pump();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('catalog_browse_category'), isNull);
    expect(prefs.getString('catalog_browse_query'), 'Mandelbrot');
    expect(prefs.getStringList('catalog_favorite_ids'), ['core.mandelbrot']);
    expect(prefs.getStringList('catalog_recent_ids'), ['core.julia']);
  });

  for (final mode in CatalogViewMode.values) {
    testWidgets('Recent stays newest first across families in ${mode.name}',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const recent = ['core.julia', 'core.barnsley_fern', 'core.mandelbrot'];
      SharedPreferences.setMockInitialValues({
        'catalog_browse_collection': '@recent',
        'catalog_view_mode': mode.index,
        'catalog_recent_ids': recent,
      });
      await pumpCatalog(tester);
      final cards = find.byWidgetPredicate((widget) =>
          widget.key is ValueKey<String> &&
          (widget.key as ValueKey<String>)
              .value
              .startsWith('catalogModuleCard_'));
      expect(
          tester
              .widgetList(cards)
              .map((widget) => (widget.key as ValueKey<String>)
                  .value
                  .replaceFirst('catalogModuleCard_', ''))
              .toList(),
          recent);
    });
  }

  test('runtime thumbnail previews keep ready state for scroll reuse', () {
    CatalogRuntimeThumbnailCache.clearForTesting();
    expect(CatalogRuntimeThumbnailCache.isReady('core.mandelbrot'), isFalse);

    CatalogRuntimeThumbnailCache.markReady('core.mandelbrot');

    expect(CatalogRuntimeThumbnailCache.isReady('core.mandelbrot'), isTrue);
    expect(CatalogRuntimeThumbnailCache.isReady('core.julia'), isFalse);
  });

  testWidgets('recycled thumbnails reuse the loaded manifest immediately',
      (tester) async {
    await pumpCatalog(tester);
    CatalogRuntimeThumbnailCache.setManifestForTesting(const <String>{});

    final scrollable = find.byWidgetPredicate(
      (widget) =>
          widget is Scrollable && widget.axisDirection == AxisDirection.down,
    );
    tester.state<ScrollableState>(scrollable).position.jumpTo(2000);
    await tester.pump();

    // The only mask is the category rail's scroll affordance; no thumbnail
    // gains a shader layer during recycling.
    expect(find.byType(ShaderMask), findsOneWidget);
    expect(
        find.descendant(
            of: find.byType(ShaderMask),
            matching: find.byKey(const Key('catalogCategoryScroll'))),
        findsOneWidget);
  });

  testWidgets(
    'runtime thumbnails stay ready after scroll recycling',
    (tester) async {
      CatalogRuntimeThumbnailCache.clearForTesting();
      await pumpCatalog(tester);
      await tester.pump(const Duration(seconds: 3));

      final readyBeforeScroll =
          CatalogRuntimeThumbnailCache.readyCountForTesting;
      expect(readyBeforeScroll, greaterThan(0));

      await tester.fling(
          find.byType(Scrollable).first, const Offset(0, -1200), 1000);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.fling(
          find.byType(Scrollable).first, const Offset(0, 1200), 1000);
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        CatalogRuntimeThumbnailCache.readyCountForTesting,
        greaterThanOrEqualTo(readyBeforeScroll),
      );
    },
    skip: !const bool.fromEnvironment('FORCE_RUNTIME_CATALOG_THUMBNAILS'),
  );

  testWidgets('Catalog search field uses the focused visual state',
      (tester) async {
    await pumpCatalog(tester);
    await showSearch(tester);

    final searchField = tester.widget<TextField>(
      find.byKey(const Key('catalogSearchField')),
    );
    expect(searchField.focusNode?.hasFocus, isTrue);

    final decoration = searchField.decoration!;
    final focused =
        (decoration.focusedBorder! as OutlineInputBorder).borderSide;
    final enabled =
        (decoration.enabledBorder! as OutlineInputBorder).borderSide;
    const background = AppColors.background;
    final focusedColor = Color.alphaBlend(focused.color, background);
    final enabledColor = Color.alphaBlend(enabled.color, background);
    final fill = decoration.fillColor!;

    expect(contrastRatio(focusedColor, background), greaterThanOrEqualTo(3));
    expect(contrastRatio(Color.alphaBlend(focused.color, fill), fill),
        greaterThanOrEqualTo(3));
    expect(contrastRatio(focusedColor, enabledColor), greaterThanOrEqualTo(3));
    expect(focused.color, AppColors.primary);
    expect(focused.width, greaterThanOrEqualTo(2));
    expect(contrastRatio(enabledColor, background), greaterThanOrEqualTo(3));
    expect(decoration.border!.borderSide, enabled);

    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('Catalog search debounce waits for the latest edit',
      (tester) async {
    await pumpCatalog(tester);
    await showSearch(tester);

    final searchField = find.byKey(const Key('catalogSearchField'));
    await tester.enterText(searchField, 'J');
    await tester.pump(const Duration(milliseconds: 150));
    await tester.enterText(searchField, 'Julia');

    // More than 300ms after the first edit, but less than 300ms after the
    // latest edit. The filtered result should wait for the latest edit.
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const Key('catalogActiveSearchChip')), findsNothing);

    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Julia'), findsWidgets);
    expect(find.byKey(const Key('catalogActiveSearchChip')), findsNothing);

    await tester.pump(const Duration(seconds: 3));
  });

  for (final (language, clearTooltip, deleteTooltip) in [
    ('en', 'Clear search', 'Delete'),
    ('es', 'Borrar búsqueda', 'Eliminar'),
  ]) {
    testWidgets('Catalog search clear tooltip is localized in $language',
        (tester) async {
      await pumpCatalog(tester, locale: Locale(language));
      await showSearch(tester);

      await tester.enterText(
        find.byKey(const Key('catalogSearchField')),
        'Julia',
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byTooltip(clearTooltip), findsOneWidget);
      expect(find.byTooltip(deleteTooltip), findsNothing);
    });
  }

  testWidgets('Catalog search clear icon resets query and scroll immediately',
      (tester) async {
    await pumpCatalog(tester);
    await showSearch(tester);

    final searchField = find.byKey(const Key('catalogSearchField'));
    final results = find.byType(CustomScrollView);
    final scroll = tester.widget<CustomScrollView>(results).controller!;
    final allCategories = find.byKey(const Key('catalogCategoryChip_all'));
    final unfiltered = tester.getSemantics(allCategories);
    expect(unfiltered.label, matches(r'^All categories filter, \d+ fractals'));
    expect(unfiltered.flagsCollection.isSelected, Tristate.isTrue);
    final unfilteredLabel = unfiltered.label;
    await tester.enterText(searchField, 'mandel');
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.getSemantics(allCategories).label, isNot(unfilteredLabel));
    expect(find.byKey(const Key('catalogActiveSearchChip')), findsNothing);
    await tester.drag(results, const Offset(0, -1500));
    await tester.pump();
    expect(scroll.offset, greaterThan(0));

    await tester.tap(find.byKey(const ValueKey('clear')));
    await tester.pump();

    expect(scroll.offset, 0);
    final restored = tester.getSemantics(allCategories);
    expect(restored.label, unfilteredLabel);
    expect(restored.flagsCollection.isSelected, Tristate.isTrue);
    expect(find.byKey(const Key('catalogActiveSearchChip')), findsNothing);
    expect(
      tester.widget<TextField>(searchField).controller?.text,
      isEmpty,
    );

    await tester.pump(const Duration(seconds: 3));
  });
}
