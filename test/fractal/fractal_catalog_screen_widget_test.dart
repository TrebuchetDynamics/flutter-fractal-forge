import 'dart:async';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_fractals/core/models/fractal_view_state.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/core/services/storage/preset_store.dart';
import 'package:flutter_fractals/core/services/platform/accessibility_service.dart';
import 'package:flutter_fractals/core/theme/app_theme.dart';
import 'package:flutter_fractals/features/catalog/data/catalog_family.dart';
import 'package:flutter_fractals/core/services/storage/renderer_settings_service.dart';
import 'package:flutter_fractals/features/catalog/fractal_catalog_screen.dart';
import 'package:flutter_fractals/features/viewer/fractal_viewer_screen.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/helpers/ui_test_helpers.dart';
import '../a11y/accent_contrast_test.dart' show contrastRatio;
import '../helpers/viewer_test_app.dart';

class _ThumbnailAssetBundle extends CachingAssetBundle {
  static const thumbnailPath = 'assets/catalog_thumbs/mandelbrot.png';

  @override
  Future<ByteData> load(String key) => rootBundle.load(key == thumbnailPath
      ? 'migration/baseline/reference-renders/mandelbrot.png'
      : key);
}

void main() {
  group('FractalCatalogScreen', () {
    late ModuleRegistry registry;
    late FractalController controller;
    late PresetStore presetStore;
    late RendererSettingsService rendererSettings;

    setUp(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      registry = ModuleRegistry();
      controller = FractalController(registry);
      presetStore = await PresetStore.create();
      rendererSettings =
          RendererSettingsService(await SharedPreferences.getInstance());
    });

    Finder visibleModuleCards() => find.byWidgetPredicate((widget) {
          final key = widget.key;
          return key is ValueKey<String> &&
              (key.value.startsWith('catalogModuleCard_') ||
                  key.value.startsWith('catalogStartHereCard_'));
        });

    Finder moduleCard(String moduleId) =>
        find.byKey(Key('catalogModuleCard_core.$moduleId'));

    Future<void> showSearch(WidgetTester tester) async {
      await tester.tap(find.byKey(const Key('catalogSearchToggleButton')));
      await tester.pumpAndSettle();
    }

    Future<Widget> buildTestWidget({
      Future<CatalogViewMode> Function()? viewModeLoader,
      AccessibilityService? accessibility,
      Locale locale = const Locale('en'),
      ThemeData? theme,
      double? textScale,
    }) {
      return viewerTestApp(
        controller: controller,
        accessibility: accessibility,
        rendererSettings: rendererSettings,
        locale: locale,
        theme: theme,
        textScale: textScale,
        extraProviders: [Provider.value(value: presetStore)],
        home: Scaffold(
          body: FractalCatalogScreen(viewModeLoader: viewModeLoader),
        ),
      );
    }

    Finder startHereCard(String id) =>
        find.byKey(Key('catalogStartHereCard_core.$id'));

    for (final (label, scrollKey, leadingChipKeys, pairCount) in [
      (
        'Category rail',
        'catalogCategoryScroll',
        ['catalogCategoryChip_all'],
        4,
      ),
      (
        'Collection rail',
        'catalogCollectionAndDimensionScroll',
        [
          'catalogCollectionChip_explore',
          'catalogCategoryChip_favorites',
          'catalogCategoryChip_recent',
        ],
        2,
      ),
    ]) {
      testWidgets('$label has 8 dp gaps between adjacent chips',
          (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(await buildTestWidget());
        await tester.pumpAndSettle();

        // Use the keyed tap targets, not the labels inside their padding.
        final chips = find.descendant(
          of: find.byKey(Key(scrollKey)),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is FocusableActionDetector &&
                widget.key is ValueKey<String>,
          ),
        );
        expect(chips, findsAtLeastNWidgets(pairCount + 1));
        expect(
          chips
              .evaluate()
              .take(leadingChipKeys.length)
              .map((e) => e.widget.key),
          leadingChipKeys.map(Key.new),
        );
        final gaps = [
          for (var i = 0; i < pairCount; i++)
            tester.getRect(chips.at(i + 1)).left -
                tester.getRect(chips.at(i)).right,
        ];
        expect(gaps, everyElement(closeTo(8, 0.5)));
      });
    }

    for (final (language, title) in [
      ('en', 'Start here'),
      ('es', 'Empieza aquí')
    ]) {
      testWidgets('Start here comes first in $language reading order',
          (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 780));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester
            .pumpWidget(await buildTestWidget(locale: Locale(language)));
        await tester.pumpAndSettle();

        final header = find.byWidgetPredicate((widget) =>
            widget is Semantics &&
            widget.properties.header == true &&
            (widget.properties.label ?? '').contains(title));
        expect(header.hitTestable(), findsOneWidget);
        expect(find.text(title), findsOneWidget);
        final sectionHeaders = find.byWidgetPredicate((widget) =>
            widget.key is ValueKey<String> &&
            (widget.key! as ValueKey<String>)
                .value
                .startsWith('catalogSectionHeader_'));
        expect(
            find.descendant(
                of: sectionHeaders.first, matching: find.text(title)),
            findsOneWidget);
        final positions = [
          for (final id in [
            'mandelbrot',
            'julia',
            'burning_ship',
            'mandelbulb',
            'mandelbox',
            'sierpinski_triangle',
          ])
            tester.getTopLeft(startHereCard(id)),
        ];
        expect(positions.first.dy, greaterThan(tester.getTopLeft(header).dy));
        for (var row = 0; row < 3; row++) {
          final left = positions[2 * row];
          final right = positions[2 * row + 1];
          expect(left.dy, right.dy);
          expect(left.dx, lessThan(right.dx));
          if (row > 0) expect(left.dy, greaterThan(positions[2 * row - 1].dy));
        }
      });
    }

    for (final mode in [CatalogViewMode.list, CatalogViewMode.miniatures]) {
      testWidgets('Start here is visible in ${mode.name}', (tester) async {
        await tester.pumpWidget(
          await buildTestWidget(viewModeLoader: () async => mode),
        );
        await tester.pumpAndSettle();
        expect(find.text('Start here').hitTestable(), findsOneWidget);
        expect(startHereCard('mandelbrot').hitTestable(), findsOneWidget);
      });
    }

    testWidgets('Start here only appears on unfiltered Explore',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        'catalog_favorite_ids': ['core.mandelbrot'],
        'catalog_recent_ids': ['core.mandelbrot'],
      });
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();
      final header = find.text('Start here');
      expect(header, findsOneWidget);

      await showSearch(tester);
      await tester.enterText(
          find.byKey(const Key('catalogSearchField')), 'Julia');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(header, findsNothing);
      await tester.tap(find.byKey(const Key('clear')));
      await tester.pumpAndSettle();
      expect(header, findsOneWidget);

      Future<void> tapKey(String key) async {
        await tester.tap(find.byKey(Key(key)));
        await tester.pumpAndSettle();
      }

      await tapKey('catalogCategoryChip_complex_dynamics');
      expect(header, findsNothing);
      await tapKey('catalogCategoryChip_all');
      expect(header, findsOneWidget);

      await tapKey('catalogDimensionMenu');
      await tapKey('catalogDimensionChip_3d');
      expect(header, findsNothing);
      await tapKey('catalogDimensionMenu');
      await tapKey('catalogDimensionChip_all');
      expect(header, findsOneWidget);

      for (final collection in ['favorites', 'recent']) {
        await tapKey('catalogCategoryChip_$collection');
        expect(header, findsNothing);
        expect(moduleCard('mandelbrot'), findsOneWidget);
        await tapKey('catalogCollectionChip_explore');
        expect(header, findsOneWidget);
      }
    });

    for (final fromStartHere in [true, false]) {
      final section = fromStartHere ? 'Start here' : 'family';
      testWidgets('Mandelbrot opens with the whole set from $section',
          (tester) async {
        const viewport = Size(360, 780);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = viewport;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        await tester.pumpWidget(await buildTestWidget());
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpAndSettle();
        });
        await tester.pumpAndSettle();
        if (!fromStartHere) {
          await showSearch(tester);
          await tester.enterText(
              find.byKey(const Key('catalogSearchField')), 'core.mandelbrot');
          await tester.pump(const Duration(milliseconds: 350));
          await tester.pumpAndSettle();
        }
        final card = fromStartHere
            ? startHereCard('mandelbrot')
            : moduleCard('mandelbrot');
        expect(card.hitTestable(), findsOneWidget);
        await tester.tap(card);
        await tester.pumpAndSettle();

        expect(find.byType(FractalViewerScreen), findsOneWidget);
        expect(controller.module.id, 'mandelbrot');
        final expected = fitPlaneBounds(
          const Rect.fromLTRB(-2.5, -1.25, 1, 1.25),
          viewport,
        );
        expect(controller.view.zoom, closeTo(expected.zoom, 1e-9));
        expect(controller.view.pan.x, closeTo(expected.pan.x, 1e-9));
        expect(controller.view.pan.y, closeTo(expected.pan.y, 1e-9));
        final preset = registry.byId('mandelbrot').defaultPreset;
        expect(controller.params['colorScheme'], preset.params['colorScheme']);
        expect(preset.view.zoom, 8.0);
      });
    }

    testWidgets('Julia in Start here opens its default preset view',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 780));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();
      expect(moduleCard('mandelbrot').evaluate().length, lessThanOrEqualTo(1));
      await tester.tap(startHereCard('julia'));
      await tester.pumpAndSettle();
      expect(find.byType(FractalViewerScreen), findsOneWidget);
      expect(controller.module.id, 'julia');
      final defaultView = registry.byId('julia').defaultPreset.view;
      expect(controller.view.zoom, defaultView.zoom);
      expect(controller.view.pan, defaultView.pan);
      expect(controller.view.rotation, defaultView.rotation);
    });

    testWidgets('displays catalog modules in default grid view',
        (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      // Verify registry has all expected modules by ID.
      final ids = registry.modules.map((m) => m.id).toList();
      expect(
          ids,
          containsAll([
            'mandelbrot',
            'julia',
            'burning_ship',
            'phoenix',
            'mandelbulb'
          ]));

      // Verify the lazy catalog renders module cards without forcing a scroll
      // through thousands of generated entries to a specific module.
      expect(visibleModuleCards(), findsWidgets);
      expect(find.byKey(const Key('catalogViewToggleButton')), findsOneWidget);
      expect(find.byKey(const Key('catalogPinnedFilterBar')), findsOneWidget);
    });

    for (final portrait in [true, false]) {
      testWidgets(
          'Apollonian catalog open and reset in '
          '${portrait ? 'portrait' : 'landscape'}', (tester) async {
        tester.view.devicePixelRatio = 2.625;
        tester.view.physicalSize =
            portrait ? const Size(1080, 2400) : const Size(2400, 1080);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        await tester.pumpWidget(await buildTestWidget());
        await tester.pumpAndSettle();
        await showSearch(tester);
        await tester.enterText(
            find.byKey(const Key('catalogSearchField')), 'Apollonian Sphere');
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pumpAndSettle();
        final card = moduleCard('apollonian_sphere_packing_3d');
        expect(card.hitTestable(), findsOneWidget);
        await tester.tap(card);
        await tester.pumpAndSettle();
        expect(find.byType(FractalViewerScreen), findsOneWidget);
        expect(controller.module.id, 'apollonian_sphere_packing_3d');

        final defaultView = controller.module.defaultPreset.view;
        final expectedZoom = portrait ? 0.55 * 1080 / 2400 : 0.55;
        expect(controller.view.zoom, closeTo(expectedZoom, 1e-6));
        expect(controller.view.pan, defaultView.pan);
        expect(controller.view.rotation, defaultView.rotation);

        controller.updateZoom(1.5);
        controller.updateRotation(defaultView.rotation * 2);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
        await tester.pumpAndSettle();
        expect(controller.view.zoom, closeTo(expectedZoom, 1e-6));
        expect(controller.view.pan, defaultView.pan);
        expect(controller.view.rotation, defaultView.rotation);
      });
    }

    final allCategories = find.byKey(const Key('catalogCategoryChip_all'));

    for (final mode in CatalogViewMode.values) {
      testWidgets(
          'Start here copy is named for screen readers (${mode.name} view)',
          (tester) async {
        await tester.pumpWidget(
            await buildTestWidget(viewModeLoader: () async => mode));
        await tester.pumpAndSettle();

        final startHere = startHereCard('mandelbrot');
        expect(startHere, findsOneWidget);
        expect(tester.getSemantics(startHere).label, contains('Start here'));

        final familyCopy =
            find.byKey(const Key('catalogModuleCard_core.mandelbrot'));
        final controller = tester
            .widget<CustomScrollView>(find.byType(CustomScrollView))
            .controller!;
        for (var i = 0;
            i < 200 &&
                familyCopy.evaluate().isEmpty &&
                controller.offset < controller.position.maxScrollExtent;
            i++) {
          controller.jumpTo(controller.offset + 400);
          await tester.pump();
        }
        expect(familyCopy, findsOneWidget);
        final familyLabel = tester.getSemantics(familyCopy).label;
        expect(familyLabel, contains('Mandelbrot'));
        expect(familyLabel, isNot(contains('Start here')));
      });
    }

    testWidgets('Start here copy is named in Spanish', (tester) async {
      await tester
          .pumpWidget(await buildTestWidget(locale: const Locale('es')));
      await tester.pumpAndSettle();
      expect(tester.getSemantics(startHereCard('mandelbrot')).label,
          contains('Empieza aquí'));
    });

    testWidgets('section header count badge is at least 12 px and 7:1',
        (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      final header = find.byKey(const Key('catalogSectionHeader_start_here'));
      final badgeText = find.descendant(of: header, matching: find.text('6'));
      expect(badgeText, findsOneWidget);
      final style = tester.widget<Text>(badgeText).style!;
      expect(style.fontSize, greaterThanOrEqualTo(12));

      final badge = tester.widget<Container>(
          find.ancestor(of: badgeText, matching: find.byType(Container)).first);
      final tint = (badge.decoration! as BoxDecoration).color!;
      final background = Color.alphaBlend(tint, AppColors.background);
      expect(contrastRatio(style.color!, background), greaterThanOrEqualTo(7));
    });

    for (final mode in CatalogViewMode.values) {
      testWidgets(
          'section header badges fit at 2x text and 320 dp in ${mode.name}',
          (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(await buildTestWidget(
          viewModeLoader: () async => mode,
          textScale: 2,
        ));
        await tester.pumpAndSettle();

        final startHere = find
            .byKey(const Key('catalogSectionHeader_start_here'))
            .hitTestable();
        expect(startHere, findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(startHere);
        await tester.pumpAndSettle();
        final category = find
            .byKey(const Key('catalogSectionHeader_complex_dynamics'))
            .hitTestable();
        expect(
          find.descendant(
              of: category, matching: find.textContaining(RegExp(r'^\d{3,}$'))),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets(
        'section header shows the catalog focus ring and toggles by key',
        (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      final header = find.byKey(const Key('catalogSectionHeader_start_here'));
      expect(header, findsOneWidget);
      bool hasFocusWithin(Finder target) {
        final focused = FocusManager.instance.primaryFocus?.context;
        if (focused == null) return false;
        final targetElement = tester.element(target);
        var found = false;
        focused.visitAncestorElements((ancestor) {
          if (ancestor == targetElement) found = true;
          return !found;
        });
        return found || focused == targetElement;
      }

      // Tab until keyboard focus reaches the Start here header.
      for (var i = 0; i < 80 && !hasFocusWithin(header); i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect(hasFocusWithin(header), isTrue,
          reason: 'Tab never reached the header');
      await tester.pumpAndSettle();

      final ring = find.descendant(
        of: header,
        matching: find.byWidgetPredicate((widget) {
          if (widget is! AnimatedContainer) return false;
          final decoration = widget.foregroundDecoration;
          if (decoration is! BoxDecoration) return false;
          return decoration.border ==
              Border.all(color: AppColors.primary, width: 2);
        }),
      );
      expect(ring, findsOneWidget);

      Tristate expanded() =>
          tester.getSemantics(header).flagsCollection.isExpanded;
      expect(expanded(), Tristate.isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(expanded(), Tristate.isFalse);
      expect(hasFocusWithin(header), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(expanded(), Tristate.isTrue);

      // The next Tab reaches the first card, not an inner header widget.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(hasFocusWithin(startHereCard('mandelbrot')), isTrue);
    });

    testWidgets('defaults to all categories', (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      final node = tester.getSemantics(allCategories);
      expect(node.label, startsWith('All categories filter, '));
      expect(node.label, isNot(contains('selected')));
      expect(node.flagsCollection.isSelected, Tristate.isTrue);
    });

    testWidgets('selected category chip has a 3:1 outline at least 1.5 px wide',
        (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      final category =
          find.byKey(const Key('catalogCategoryChip_complex_dynamics'));
      await tester.tap(category);
      await tester.pumpAndSettle();
      expect(tester.getSemantics(category).flagsCollection.isSelected,
          Tristate.isTrue);

      final chip = tester.widget<AnimatedContainer>(find.descendant(
        of: category,
        matching: find.byWidgetPredicate((widget) =>
            widget is AnimatedContainer && widget.decoration is BoxDecoration),
      ));
      final border = (chip.decoration! as BoxDecoration).border! as Border;
      const background = AppColors.background;
      expect(
        contrastRatio(
            Color.alphaBlend(border.top.color, background), background),
        greaterThanOrEqualTo(3.0),
        reason: 'The selected category outline must contrast with the rail.',
      );
      expect(border.top.width, greaterThanOrEqualTo(1.5));
    });

    testWidgets('Spanish catalog chips have localized semantics',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        'catalog_browse_collection': '@favorites',
        'catalog_favorite_ids': ['core.mandelbrot'],
      });
      await tester
          .pumpWidget(await buildTestWidget(locale: const Locale('es')));
      await tester.pumpAndSettle();

      final node = tester.getSemantics(allCategories);
      expect(
          node.label, matches(r'^Filtro: Todas las categorías, 1 fractal\b'));
      expect(node.label, isNot(contains('seleccionad')));
      expect(node.flagsCollection.isSelected, Tristate.isTrue);
      final recent = tester.getSemantics(
        find.byKey(const Key('catalogCategoryChip_recent')),
      );
      expect(recent.label, startsWith('Filtro: Recientes, 0 fractales'));
      expect(recent.flagsCollection.isSelected, Tristate.isFalse);
      expect(find.semantics.byLabel(RegExp(r'filter,')), findsNothing);
    });

    testWidgets('category section headers collapse their cards',
        (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      await tester
          .tap(find.byKey(const Key('catalogSectionHeader_start_here')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('catalogSectionGrid_complex_dynamics_0')),
          findsOneWidget);

      await tester
          .tap(find.byKey(const Key('catalogSectionHeader_complex_dynamics')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('catalogSectionGrid_complex_dynamics_0')),
          findsNothing);
    });

    testWidgets('filters modules by search query', (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      await showSearch(tester);
      await tester.enterText(
          find.byKey(const Key('catalogSearchField')), 'Burning');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(find.text('Burning Ship'), findsOneWidget);
      expect(find.text('Mandelbrot'), findsNothing);
      expect(find.byKey(const Key('catalogActiveSearchChip')), findsNothing);
    });

    testWidgets('omits duplicate active category summary row', (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('catalogCategoryChip_all')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('catalogActiveCategoryChip')), findsNothing);
      expect(find.byKey(const Key('catalogClearFiltersButton')), findsNothing);
    });

    testWidgets('horizontal swipe changes category selection', (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      await tester.tap(allCategories);
      await tester.pumpAndSettle();
      expect(tester.getSemantics(allCategories).flagsCollection.isSelected,
          Tristate.isTrue);

      await tester.fling(
        find.byKey(const Key('catalogCategorySwipeArea')),
        const Offset(-500, 0),
        1000,
      );
      await tester.pumpAndSettle();
      expect(tester.getSemantics(allCategories).flagsCollection.isSelected,
          Tristate.isFalse);

      await tester.fling(
        find.byKey(const Key('catalogCategorySwipeArea')),
        const Offset(500, 0),
        1000,
      );
      await tester.pumpAndSettle();
      expect(tester.getSemantics(allCategories).flagsCollection.isSelected,
          Tristate.isTrue);
    });

    // Category rail chips (not the Favorites and Recent collection chips),
    // in on-screen order.
    List<Key> railChipKeys(WidgetTester tester) {
      final keys = <Key>[];
      for (final element in find
          .byWidgetPredicate((widget) =>
              widget.key is ValueKey<String> &&
              (widget.key! as ValueKey<String>)
                  .value
                  .startsWith('catalogCategoryChip_') &&
              widget.key != const Key('catalogCategoryChip_favorites') &&
              widget.key != const Key('catalogCategoryChip_recent'))
          .evaluate()) {
        keys.add(element.widget.key!);
      }
      keys.sort((a, b) => tester
          .getRect(find.byKey(a))
          .left
          .compareTo(tester.getRect(find.byKey(b)).left));
      return keys;
    }

    bool isSelected(WidgetTester tester, Key key) =>
        tester.getSemantics(find.byKey(key)).flagsCollection.isSelected ==
        Tristate.isTrue;

    Future<void> swipeToNextCategory(WidgetTester tester) async {
      await tester.fling(
        find.byKey(const Key('catalogCategorySwipeArea')),
        const Offset(-500, 0),
        1000,
      );
      await tester.pumpAndSettle();
    }

    testWidgets('tapping a category chip leaves every chip in place',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      final chips = railChipKeys(tester);
      // The third category chip, scrolled into view first: at 390 dp the
      // rail shows about one chip.
      const index = 3;
      final tapped = find.byKey(chips[index]);
      final next = find.byKey(chips[index + 1]);
      await tester.ensureVisible(tapped);
      await tester.pumpAndSettle();
      final tappedBefore = tester.getRect(tapped);
      final nextBefore = tester.getRect(next);
      await tester.tap(tapped);
      await tester.pumpAndSettle();

      expect(isSelected(tester, chips[index]), isTrue);
      expect(railChipKeys(tester), chips);
      final tappedAfter = tester.getRect(tapped);
      final nextAfter = tester.getRect(next);
      expect((tappedAfter.left - tappedBefore.left).abs(), lessThan(0.5));
      expect((tappedAfter.top - tappedBefore.top).abs(), lessThan(0.5));
      expect((nextAfter.left - nextBefore.left).abs(), lessThan(0.5));
    });

    testWidgets('the category swipe follows the rail order', (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();
      final chips = railChipKeys(tester);
      expect(isSelected(tester, chips[0]), isTrue);

      for (var step = 1; step <= 3; step++) {
        await swipeToNextCategory(tester);
        expect(isSelected(tester, chips[step]), isTrue,
            reason: 'swipe $step should select rail chip $step');
        expect(railChipKeys(tester), chips);
      }
    });

    for (final size in const [Size(390, 844), Size(1024, 768)])
    testWidgets(
        'swiping to an off-screen category scrolls its chip into view '
        '(${size.width.toInt()} dp)', (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();
      final chips = railChipKeys(tester);
      final rail = tester.getRect(find.byKey(const Key('catalogCategoryScroll')));
      // The first category chip that starts off the right edge.
      final target = chips.indexWhere(
          (key) => tester.getRect(find.byKey(key)).left > rail.right);
      expect(target, greaterThan(0), reason: 'needs an off-screen chip');

      for (var step = 1; step <= target; step++) {
        await swipeToNextCategory(tester);
        final chip = tester.getRect(find.byKey(chips[step]));
        if (chip.width >= rail.width) {
          // Wider than the rail: its start is shown.
          expect((chip.left - rail.left).abs(), lessThan(0.5),
              reason: 'chip $step should start at the rail edge');
        } else {
          expect(chip.left, greaterThanOrEqualTo(rail.left - 0.5),
              reason: 'chip $step should be fully visible');
          expect(chip.right, lessThanOrEqualTo(rail.right + 0.5),
              reason: 'chip $step should be fully visible');
        }
      }
      expect(isSelected(tester, chips[target]), isTrue);
      final chip = tester.getRect(find.byKey(chips[target]));
      if (size.width > 1000) {
        expect(chip.width, lessThan(rail.width - 96),
            reason: 'the wide layout should exercise the edge-button check');
      }
      if (chip.width >= rail.width) return;
      expect(chip.left, greaterThanOrEqualTo(rail.left - 0.5));
      expect(chip.right, lessThanOrEqualTo(rail.right + 0.5));
      // Clear of the 48 dp edge buttons when the chip leaves room for them;
      // a wider chip gets equal margins instead.
      final room = rail.width - chip.width;
      final margin = room / 2 < 48.0 ? room / 2 : 48.0;
      expect(chip.left - rail.left, greaterThanOrEqualTo(margin - 0.5));
      expect(rail.right - chip.right, greaterThanOrEqualTo(margin - 0.5));
      if (room >= 96) {
        for (final edge in const [
          Key('catalogCategoryScrollForwardButton'),
          Key('catalogCategoryScrollBackButton'),
        ]) {
          final button = find.byKey(edge);
          if (button.evaluate().isEmpty) continue;
          expect(tester.getRect(button).overlaps(chip), isFalse,
              reason: '$edge covers the selected chip');
        }
      }
    });

    testWidgets('a chip keeps keyboard focus after Enter selects it',
        (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();
      final chips = railChipKeys(tester);
      final chip = find.byKey(chips[2]);

      bool chipHasFocus() {
        final focused = FocusManager.instance.primaryFocus?.context;
        if (focused == null) return false;
        final chipElement = tester.element(chip);
        if (focused == chipElement) return true;
        var found = false;
        focused.visitAncestorElements((ancestor) {
          found = ancestor == chipElement;
          return !found;
        });
        return found;
      }

      for (var i = 0; i < 80 && !chipHasFocus(); i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect(chipHasFocus(), isTrue, reason: 'Tab never reached the chip');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(isSelected(tester, chips[2]), isTrue);
      expect(chipHasFocus(), isTrue);
    });

    testWidgets('category rail uses circular edge controls when it clips',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      final forward =
          find.byKey(const Key('catalogCategoryScrollForwardButton'));
      expect(forward, findsOneWidget);
      expect(forward.hitTestable(), findsOneWidget);
      expect(find.byKey(const Key('catalogCategoryScrollBackButton')),
          findsNothing);
      final button = tester.widget<IconButton>(forward);
      expect(button.style?.shape?.resolve({}), isA<CircleBorder>());
      expect(tester.getSize(forward).width, greaterThanOrEqualTo(48));
      expect(tester.getSize(forward).height, greaterThanOrEqualTo(48));

      await tester.tap(forward);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('catalogCategoryScrollBackButton')),
          findsOneWidget);
      expect(find.byKey(const Key('catalogCategoryChip_all')), findsOneWidget);
    });

    for (final source in ['system', 'app', 'normal']) {
      testWidgets('category rail step with $source motion preference',
          (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 568));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final dispatcher = tester.binding.platformDispatcher;
        dispatcher.accessibilityFeaturesTestValue =
            FakeAccessibilityFeatures(disableAnimations: source == 'system');
        addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);
        final accessibility = await AccessibilityService.create();
        addTearDown(accessibility.dispose);
        await accessibility.setReducedMotion(source == 'app');
        await tester
            .pumpWidget(await buildTestWidget(accessibility: accessibility));
        await tester.pumpAndSettle();

        final scroll = tester.state<ScrollableState>(find.descendant(
          of: find.byKey(const Key('catalogCategoryScroll')),
          matching: find.byType(Scrollable),
        ));
        final initial = scroll.position.pixels;
        final forward =
            find.byKey(const Key('catalogCategoryScrollForwardButton'));
        await tester.tap(forward);
        await tester.pump();
        if (source == 'normal') {
          expect(scroll.position.pixels, initial);
          await tester.pumpAndSettle();
        }
        expect(scroll.position.pixels, greaterThan(initial));

        await tester
            .tap(find.byKey(const Key('catalogCategoryScrollBackButton')));
        await tester.pump();
        if (source == 'normal') {
          expect(scroll.position.pixels, greaterThan(initial));
          await tester.pumpAndSettle();
        }
        expect(scroll.position.pixels, initial);
      });
    }

    testWidgets(
        'Spanish collection tabs stay fully visible beside a compact dimension menu',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester
          .pumpWidget(await buildTestWidget(locale: const Locale('es')));
      await tester.pumpAndSettle();
      expect(
          tester.getSize(find.byKey(const Key('catalogDimensionMenu'))).width,
          lessThanOrEqualTo(48));
      final scroll =
          find.byKey(const Key('catalogCollectionAndDimensionScroll'));
      expect(scroll, findsOneWidget);
      final recent = find.text('Recientes');
      expect(recent, findsOneWidget);
      // A narrow rail may need one swipe; after that the full Spanish label is
      // visible and tappable rather than permanently cut off.
      await tester.drag(scroll, const Offset(-160, 0));
      await tester.pumpAndSettle();
      expect(tester.getRect(recent).right, lessThanOrEqualTo(320));
      expect(recent.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    // #486: on narrow phones the menu is a bare icon only for All.
    final dimensionMenu = find.byKey(const Key('catalogDimensionMenu'));
    Finder menuText(String text) =>
        find.descendant(of: dimensionMenu, matching: find.text(text));

    Future<void> chooseDimension(WidgetTester tester, String key) async {
      await tester.tap(dimensionMenu);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('catalogDimensionChip_$key')));
      await tester.pumpAndSettle();
    }

    for (final width in const [320.0, 360.0]) {
      testWidgets('dimension menu shows 3D once chosen at $width dp',
          (tester) async {
        await tester.binding.setSurfaceSize(Size(width, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(await buildTestWidget());
        await tester.pumpAndSettle();
        expect(menuText('3D'), findsNothing);

        await chooseDimension(tester, '3d');
        expect(menuText('3D'), findsOneWidget);

        await chooseDimension(tester, 'all');
        expect(menuText('3D'), findsNothing);
        expect(tester.getSize(dimensionMenu).width, lessThanOrEqualTo(48));
      });
    }

    testWidgets('a restored 3D filter shows on the menu at 360 dp',
        (tester) async {
      SharedPreferences.setMockInitialValues({'catalog_browse_dimension': 2});
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();
      expect(menuText('3D'), findsOneWidget);
    });

    testWidgets('Spanish Recientes stays reachable beside the 3D menu',
        (tester) async {
      SharedPreferences.setMockInitialValues({'catalog_browse_dimension': 2});
      await tester.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester
          .pumpWidget(await buildTestWidget(locale: const Locale('es')));
      await tester.pumpAndSettle();
      expect(menuText('3D'), findsOneWidget);
      final scroll =
          find.byKey(const Key('catalogCollectionAndDimensionScroll'));
      final recent = find.byKey(const Key('catalogCategoryChip_recent'));
      expect(find.descendant(of: recent, matching: find.text('Recientes')),
          findsOneWidget);
      // The active menu leaves less room for the rail, so swipe to its end.
      for (var swipe = 0; swipe < 2; swipe++) {
        await tester.drag(scroll, const Offset(-160, 0));
        await tester.pumpAndSettle();
      }
      final viewport = tester.getRect(scroll);
      final chip = tester.getRect(recent);
      expect(chip.left, greaterThanOrEqualTo(viewport.left));
      expect(chip.right, lessThanOrEqualTo(viewport.right));
      expect(recent.hitTestable(), findsOneWidget);
      await tester.tap(recent);
      await tester.pumpAndSettle();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('catalog_browse_collection'), '@recent');
      expect(tester.takeException(), isNull);
    });

    testWidgets('offers dimension filters independently of families',
        (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('catalogDimensionMenu')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('catalogDimensionChip_all')), findsOneWidget);
      expect(find.byKey(const Key('catalogDimensionChip_2d')), findsOneWidget);
      expect(find.byKey(const Key('catalogDimensionChip_3d')), findsOneWidget);
      expect(find.byKey(const Key('catalogDimensionChip_kaleidoscope')),
          findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    });

    for (final source in ['system', 'app', 'normal']) {
      testWidgets('loading thumbnail shimmer with $source motion preference',
          (tester) async {
        FractalCatalogScreen.debugAnimateShimmer = true;
        addTearDown(() => FractalCatalogScreen.debugAnimateShimmer = false);
        final accessibility = await AccessibilityService.create();
        addTearDown(accessibility.dispose);
        final dispatcher = tester.binding.platformDispatcher;
        addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);
        void setSystemReducedMotion(bool enabled) {
          dispatcher.accessibilityFeaturesTestValue =
              FakeAccessibilityFeatures(disableAnimations: enabled);
        }

        setSystemReducedMotion(source == 'system');
        await accessibility.setReducedMotion(source == 'app');
        // Inspect the first frame while the asset manifest is still loading.
        await tester
            .pumpWidget(await buildTestWidget(accessibility: accessibility));
        final skeleton = find.descendant(
          of: startHereCard('mandelbrot'),
          matching: find.byWidgetPredicate((widget) =>
              widget is AnimatedBuilder &&
              widget.listenable is AnimationController),
        );
        expect(skeleton, findsOneWidget);
        expect(MediaQuery.disableAnimationsOf(tester.element(skeleton)),
            source == 'system');
        final shimmer = tester.widget<AnimatedBuilder>(skeleton).listenable
            as AnimationController;
        final shader = find.descendant(
          of: skeleton,
          matching: find.byType(ShaderMask),
        );
        final reduced = source != 'normal';
        expect(shimmer.isAnimating, !reduced);
        expect(shader, reduced ? findsNothing : findsOneWidget);
        if (reduced) {
          final base = tester.widget<DecoratedBox>(find.descendant(
            of: skeleton,
            matching: find.byType(DecoratedBox),
          ));
          expect((base.decoration as BoxDecoration).color,
              const Color(0xFF2A2A3A));
        } else {
          final phase = shimmer.value;
          await tester.pump(const Duration(milliseconds: 200));
          expect(shimmer.value, isNot(phase));

          // Either signal can stop the same controller without remounting.
          setSystemReducedMotion(true);
          await tester.pump();
          expect(shimmer.isAnimating, isFalse);
          await accessibility.setReducedMotion(true);
          setSystemReducedMotion(false);
          await tester.pump();
          expect(shimmer.isAnimating, isFalse);
          await accessibility.setReducedMotion(false);
          await tester.pump();
          expect(shimmer.isAnimating, isTrue);
          await accessibility.setReducedMotion(true);
          await tester.pump();
          expect(shimmer.isAnimating, isFalse);
        }
      });
    }

    testWidgets('tapping module card selects module', (tester) async {
      final accessibility = await AccessibilityService.create();
      addTearDown(accessibility.dispose);
      addTearDown(tester
          .binding.platformDispatcher.clearAccessibilityFeaturesTestValue);
      for (final source in ['normal', 'system', 'app']) {
        tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
            FakeAccessibilityFeatures(disableAnimations: source == 'system');
        await accessibility.setReducedMotion(source == 'app');
        await tester
            .pumpWidget(await buildTestWidget(accessibility: accessibility));
        await tester.pumpAndSettle();
        await showSearch(tester);
        await tester.enterText(
            find.byKey(const Key('catalogSearchField')), 'julia_dual');
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pumpAndSettle();
        await tester.tap(moduleCard('julia_dual'));
        await tester.pumpAndSettle();

        expect(controller.module.id, 'julia_dual');
        final viewer = tester
            .widget<FractalViewerScreen>(find.byType(FractalViewerScreen));
        expect(viewer.restoreViewerSession, isFalse);
        expect(viewer.catalogFamily, CatalogFamily.core);
        final route =
            ModalRoute.of(tester.element(find.byType(FractalViewerScreen)))!;
        final duration =
            source == 'normal' ? AppAnimations.slow : Duration.zero;
        expect(route.transitionDuration, duration);
        expect(
            route.reverseTransitionDuration,
            source == 'normal'
                ? const Duration(milliseconds: 300)
                : Duration.zero);
        Navigator.of(tester.element(find.byType(FractalViewerScreen))).pop();
        await tester.pumpAndSettle();
        expect(find.byType(FractalViewerScreen), findsNothing);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      }
    });

    testWidgets('search helper replaces query after returning from viewer',
        (tester) async {
      // Match IntegrationTestWidgetsFlutterBinding: the native text input is
      // not stubbed, so clearClient does not reset binding.focusedEditable.
      tester.testTextInput.unregister();
      addTearDown(tester.testTextInput.register);
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();
      await enterCatalogSearch(tester, 'Mandelbrot');
      await tester.tap(moduleCard('mandelbrot'));
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.byType(FractalViewerScreen))).pop();
      await tester.pumpAndSettle();
      // Export dialogs can leave the restored catalog without input focus.
      tester.widget<TextField>(catalogSearchField()).focusNode!.unfocus();
      await tester.pump();

      await enterCatalogSearch(tester, 'Mandelbulb');
      expect(tester.widget<TextField>(catalogSearchField()).controller!.text,
          'Mandelbulb');
      expect(moduleCard('mandelbulb'), findsOneWidget);
      expect(moduleCard('mandelbrot'), findsNothing);
    });

    testWidgets('opening the current module reapplies its starting formula',
        (tester) async {
      final module = registry.byId('julia');
      controller.selectModule(module, animate: false);
      controller.updateParam('juliaCReal', 0.5);
      controller.updateParam('iterations', 99);
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byKey(const Key('catalogSearchField')), 'core.julia');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      await tester.tap(moduleCard('julia'));
      await tester.pumpAndSettle();
      expect(controller.params['juliaCReal'],
          module.defaultPreset.params['juliaCReal']);
      expect(controller.params['iterations'],
          module.defaultPreset.params['iterations']);
      expect(controller.view.zoom, module.defaultPreset.view.zoom);
    });

    for (final mode in [CatalogViewMode.grid, CatalogViewMode.list]) {
      testWidgets(
          'favorite keyboard activation does not open the card in ${mode.name}',
          (tester) async {
        SharedPreferences.setMockInitialValues({
          'catalog_browse_query': 'core.mandelbrot',
          'catalog_view_mode': mode.index,
        });
        await tester.pumpWidget(await buildTestWidget());
        await tester.pumpAndSettle();
        final button = find.byKey(const Key('catalogFavorite_core.mandelbrot'));
        final icon = find.descendant(of: button, matching: find.byType(Icon));
        Focus.of(tester.element(icon)).requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(
            tester.widget<IconButton>(button).tooltip, 'Remove from favorites');
        expect(find.byType(FractalViewerScreen), findsNothing);
        Focus.of(tester.element(icon)).requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();
        expect(tester.widget<IconButton>(button).tooltip, 'Add to favorites');
        expect(find.byType(FractalViewerScreen), findsNothing);
      });
    }

    for (final reducedMotion in [false, true]) {
      testWidgets(
          'formula details support keyboard and Back without opening viewer (reduced motion: $reducedMotion)',
          (tester) async {
        SharedPreferences.setMockInitialValues({
          'catalog_browse_query': 'core.mandelbrot',
        });
        final accessibility = await AccessibilityService.create();
        await accessibility.setReducedMotion(reducedMotion);
        addTearDown(accessibility.dispose);
        await tester
            .pumpWidget(await buildTestWidget(accessibility: accessibility));
        await tester.pumpAndSettle();
        final originalModule = controller.module;
        final details =
            find.byKey(const Key('catalogMathDetails_core.mandelbrot'));
        await tester.ensureVisible(details);
        await tester.pumpAndSettle();
        expect(details.hitTestable(), findsOneWidget);
        final icon = find.descendant(of: details, matching: find.byType(Icon));
        final invokingElement = tester.element(details);
        final invokingFocus = Focus.of(tester.element(icon));
        invokingFocus.requestFocus();
        await tester.pump();
        expect(tester.element(details), same(invokingElement));
        expect(Focus.of(tester.element(icon)), same(invokingFocus));
        for (final key in [
          LogicalKeyboardKey.enter,
          LogicalKeyboardKey.space
        ]) {
          await tester.sendKeyEvent(key);
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('currentMathematicalFormula')),
              findsOneWidget);
          expect(find.byType(FractalViewerScreen), findsNothing);
          expect(controller.module, same(originalModule));
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('currentMathematicalFormula')),
              findsNothing);
          expect(tester.element(details), same(invokingElement));
          expect(Focus.of(tester.element(icon)), same(invokingFocus));
          expect(invokingFocus.hasPrimaryFocus, isTrue,
              reason: 'Back must restore focus to the invoking details action');
        }
      });
    }

    testWidgets('has scroll view for scrolling', (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      expect(find.byType(CustomScrollView), findsOneWidget);
    });

    testWidgets('has search icon', (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      expect(
          find.byKey(const Key('catalogSearchToggleButton')), findsOneWidget);
    });

    testWidgets('grid cards keep a portrait layout on phone width',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      final box = tester.renderObject<RenderBox>(visibleModuleCards().first);
      expect(box.size.height, greaterThan(box.size.width));
    });

    testWidgets('favorite has compact artwork and a full touch target',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();
      final button =
          find.byKey(const Key('catalogStartHereFavorite_core.mandelbrot'));
      final visual = find
          .byKey(const Key('catalogStartHereFavoriteVisual_core.mandelbrot'));
      expect(tester.getSize(button), const Size(48, 48));
      expect(tester.getSize(visual), const Size(32, 32));
      // Tap the transparent padding, outside the visible 32px button.
      await tester.tapAt(tester.getTopLeft(button) + const Offset(3, 24));
      await tester.pumpAndSettle();
      expect(
          tester.widget<IconButton>(button).tooltip, 'Remove from favorites');
      expect(find.byType(FractalViewerScreen), findsNothing);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(tester.widget<IconButton>(button).tooltip, 'Add to favorites');
    });

    testWidgets('grid uses its panel width rather than the full window',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: 390, child: await buildTestWidget()),
      ));
      await tester.pumpAndSettle();
      final cards = visibleModuleCards();
      final first = tester.getRect(cards.at(0));
      final second = tester.getRect(cards.at(1));
      final third = tester.getRect(cards.at(2));
      expect(first.width, greaterThan(150));
      expect(second.top, first.top);
      expect(third.top, greaterThan(first.bottom));
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders list tiles for modules (smoke)', (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      // At least one lazily-built module card should render in the viewport.
      expect(visibleModuleCards(), findsWidgets);
    });

    testWidgets('search miss shows empty state and clear restores results',
        (tester) async {
      await tester.pumpWidget(await buildTestWidget(theme: AppTheme.dark));
      await tester.pumpAndSettle();

      await showSearch(tester);
      await tester.enterText(
          find.byKey(const Key('catalogSearchField')), 'zzzz-no-match');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.search_off_rounded), findsOneWidget);
      final clearButton = find.byKey(const Key('catalogClearSearchButton'));
      expect(clearButton, findsOneWidget);
      final label = find.descendant(
        of: clearButton,
        matching: find.text('Clear search'),
      );
      final labelContext = tester.element(label);
      final foreground = DefaultTextStyle.of(labelContext).style.color!;
      final background = Theme.of(labelContext).scaffoldBackgroundColor;
      expect(contrastRatio(foreground, background), greaterThanOrEqualTo(7));

      await tester.tap(clearButton);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      // Catalog results reappear after clearing search.
      expect(visibleModuleCards(), findsWidgets);
    });

    testWidgets('respects saved list-view preference at startup',
        (tester) async {
      SharedPreferences.setMockInitialValues({'catalog_view_grid': false});

      registry = ModuleRegistry();
      controller = FractalController(registry);
      presetStore = await PresetStore.create();
      rendererSettings =
          RendererSettingsService(await SharedPreferences.getInstance());

      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      // In list mode, toggle button should show "switch to miniatures" icon.
      expect(find.byIcon(Icons.view_module_rounded), findsOneWidget);
      // And the grid-to-list icon should not be the active toggle icon.
      expect(find.byIcon(Icons.view_list_rounded), findsNothing);
    });

    testWidgets('initial preference load does not overwrite a user view toggle',
        (tester) async {
      final loadedMode = Completer<CatalogViewMode>();

      await tester.pumpWidget(await buildTestWidget(
        viewModeLoader: () => loadedMode.future,
      ));
      await tester.tap(find.byKey(const Key('catalogViewToggleButton')));
      await tester.pump();
      loadedMode.complete(CatalogViewMode.miniatures);
      await tester.pump();

      // The screen was interactable in its initial grid mode, so the user's
      // first toggle selects list even if the older preference read completes.
      expect(find.byIcon(Icons.view_module_rounded), findsOneWidget);
    });

    testWidgets('ignores an invalid negative saved view mode', (tester) async {
      SharedPreferences.setMockInitialValues({'catalog_view_mode': -1});

      registry = ModuleRegistry();
      controller = FractalController(registry);
      presetStore = await PresetStore.create();
      rendererSettings =
          RendererSettingsService(await SharedPreferences.getInstance());

      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byIcon(Icons.view_list_rounded), findsOneWidget);
    });

    testWidgets('view toggle switches to list mode and persists preference',
        (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      // Starts in grid mode, so icon indicates switch-to-list.
      expect(find.byIcon(Icons.view_list_rounded), findsOneWidget);

      await tester.tap(find.byKey(const Key('catalogViewToggleButton')));
      await tester.pumpAndSettle();

      // After toggle, icon indicates switch to miniatures.
      expect(find.byIcon(Icons.view_module_rounded), findsOneWidget);
      expect(find.byIcon(Icons.view_list_rounded), findsNothing);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('catalog_view_grid'), isFalse);
    });

    testWidgets('list card titles wrap and disclose clipped names at 360dp',
        (tester) async {
      // Ahem's fixed-width glyphs are wider than the app's proportional font.
      // Use the pinned SDK's Roboto Bold fallback for the Poppins title style.
      await tester.runAsync(() async {
        final sdk = Platform.environment['FLUTTER_ROOT']!;
        final font =
            File('$sdk/bin/cache/artifacts/material_fonts/Roboto-Bold.ttf');
        await (FontLoader(AppTypography.titleFont)
              ..addFont(font.readAsBytes().then(ByteData.sublistView)))
            .load();
      });
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final dispatcher = tester.platformDispatcher;
      addTearDown(dispatcher.clearLetterSpacingOverrideTestValue);
      const name = 'Baker / Wandering-Domain Map';
      for (final (scale, letterSpacing, expectedClipped) in [
        (1.0, null, false),
        (1.3, null, null),
        (2.0, null, true),
        (1.0, 4.0, true),
      ]) {
        if (letterSpacing != null) {
          dispatcher.letterSpacingOverrideTestValue = letterSpacing;
        }
        final settings = '$scale× text, letter spacing: $letterSpacing';
        await tester.pumpWidget(await buildTestWidget(
          viewModeLoader: () async => CatalogViewMode.list,
          textScale: scale,
        ));
        await tester.pumpAndSettle();
        await enterCatalogSearch(tester, name);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: settings);

        final title = find.descendant(
          of: moduleCard('baker_wandering_domain'),
          matching: find.text(name),
        );
        expect(tester.widget<Text>(title).maxLines, 2);
        final clipped =
            tester.renderObject<RenderParagraph>(title).didExceedMaxLines;
        if (expectedClipped != null) {
          expect(clipped, expectedClipped, reason: settings);
        }
        expect(find.ancestor(of: title, matching: find.byTooltip(name)),
            clipped ? findsOneWidget : findsNothing,
            reason: settings);
      }
    });

    BoxDecoration listCardDecoration(WidgetTester tester, Finder card) {
      final background = find.descendant(
        of: card,
        matching: find.byWidgetPredicate((widget) =>
            widget is DecoratedBox &&
            widget.position == DecorationPosition.background),
      );
      return tester.widget<DecoratedBox>(background.first).decoration
          as BoxDecoration;
    }

    for (final source in ['system', 'app', 'normal']) {
      testWidgets('list card press feedback with $source motion preference',
          (tester) async {
        final accessibility = await AccessibilityService.create();
        addTearDown(accessibility.dispose);
        final dispatcher = tester.binding.platformDispatcher;
        addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);
        dispatcher.accessibilityFeaturesTestValue =
            FakeAccessibilityFeatures(disableAnimations: source == 'system');
        await accessibility.setReducedMotion(source == 'app');
        await tester.pumpWidget(await buildTestWidget(
          accessibility: accessibility,
          viewModeLoader: () async => CatalogViewMode.list,
        ));
        await tester.pumpAndSettle();

        final card = startHereCard('mandelbrot');
        final scales = find.descendant(
          of: card,
          matching: find.byType(ScaleTransition),
        );
        final arrow = find.descendant(
          of: card,
          matching: find.byIcon(Icons.arrow_forward_rounded),
        );
        expect(listCardDecoration(tester, card).color, AppColors.surface);
        final press = await tester.startGesture(tester.getCenter(card));
        await tester.pump(kPressTimeout);

        if (source == 'normal') {
          await tester.pump(AppAnimations.fast);
          expect(tester.widget<ScaleTransition>(scales).scale.value, 0.98);
        } else {
          final arrowBackground = find
              .ancestor(
                of: arrow,
                matching: find.byType(DecoratedBox),
              )
              .first;
          final decoration = listCardDecoration(tester, card);
          expect(decoration.color, AppColors.surfaceElevated);
          expect((decoration.border! as Border).top.color,
              AppColors.primary.withValues(alpha: 0.45));
          expect(tester.widget<Icon>(arrow).color, AppColors.primary);
          expect(
            (tester.widget<DecoratedBox>(arrowBackground).decoration
                    as BoxDecoration)
                .color,
            AppColors.primary.withValues(alpha: 0.2),
          );
          expect(
            tester
                .widgetList<ScaleTransition>(scales)
                .map((w) => w.scale.value),
            everyElement(1.0),
          );
        }

        await press.cancel();
        await tester.pump();
        if (source == 'normal') {
          await tester.pump(AppAnimations.fast);
          expect(tester.widget<ScaleTransition>(scales).scale.value, 1.0);
        }
        expect(listCardDecoration(tester, card).color, AppColors.surface);
      });
    }

    testWidgets('list card highlights on mouse enter and clears on exit',
        (tester) async {
      await tester.pumpWidget(await buildTestWidget(
        viewModeLoader: () async => CatalogViewMode.list,
      ));
      await tester.pumpAndSettle();

      final card = startHereCard('mandelbrot');
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(card));
      await tester.pumpAndSettle();
      expect(listCardDecoration(tester, card).color, AppColors.surfaceElevated);

      await mouse.moveTo(Offset.zero);
      await tester.pumpAndSettle();
      expect(listCardDecoration(tester, card).color, AppColors.surface);
    });

    testWidgets('list view labels only approximate thumbnails', (tester) async {
      await tester.pumpWidget(DefaultAssetBundle(
        bundle: _ThumbnailAssetBundle(),
        child: await buildTestWidget(),
      ));
      await tester.pumpAndSettle();
      CatalogRuntimeThumbnailCache.setManifestForTesting({'mandelbrot'});
      await tester.tap(find.byKey(const Key('catalogViewToggleButton')));
      await tester.pumpAndSettle();

      final exactCard = startHereCard('mandelbrot');
      final approximateCard = startHereCard('julia');
      final image =
          find.descendant(of: exactCard, matching: find.byType(Image));
      await tester.runAsync(() => precacheImage(
            tester.widget<Image>(image).image,
            tester.element(image),
          ).timeout(const Duration(seconds: 10)));
      await tester.pumpAndSettle();
      final pixels =
          find.descendant(of: image, matching: find.byType(RawImage));
      expect(tester.widget<RawImage>(pixels).image, isNotNull);

      const message = 'Approximate preview; reduced quality';
      final badge = find.text('Preview approximate');
      for (final card in [exactCard, approximateCard]) {
        expect(card, findsOneWidget);
        expect(find.descendant(of: card, matching: find.text(message)),
            findsNothing);
      }
      expect(find.descendant(of: exactCard, matching: badge), findsNothing);
      expect(find.descendant(of: exactCard, matching: find.byTooltip(message)),
          findsNothing);
      expect(find.descendant(of: approximateCard, matching: badge),
          findsOneWidget);
      expect(
          find.descendant(
              of: approximateCard, matching: find.byTooltip(message)),
          findsOneWidget);
    });

    testWidgets('loaded asset thumbnail has no approximate tooltip',
        (tester) async {
      await tester.pumpWidget(DefaultAssetBundle(
        bundle: _ThumbnailAssetBundle(),
        child: await buildTestWidget(
          viewModeLoader: () async => CatalogViewMode.miniatures,
        ),
      ));
      await tester.pumpAndSettle();
      CatalogRuntimeThumbnailCache.setManifestForTesting({'mandelbrot'});
      // Enter grid view with the asset present in the thumbnail manifest.
      await tester.tap(find.byKey(const Key('catalogViewToggleButton')));
      await tester.pumpAndSettle();

      final card = startHereCard('mandelbrot');
      final image = find.descendant(of: card, matching: find.byType(Image));
      await tester.runAsync(() => precacheImage(
            tester.widget<Image>(image).image,
            tester.element(image),
          ).timeout(const Duration(seconds: 10)));
      await tester.pumpAndSettle();
      final pixels =
          find.descendant(of: image, matching: find.byType(RawImage));
      expect(tester.widget<RawImage>(pixels).image, isNotNull);
      expect(
          find.descendant(of: card, matching: find.text('Approximate preview')),
          findsNothing);

      const message = 'Approximate preview; reduced quality';
      expect(find.descendant(of: card, matching: find.byTooltip(message)),
          findsNothing);

      bool checkPreviewSemantics(SemanticsNode node) {
        final data = node.getSemanticsData();
        expect(data.label, isNot(contains(message)));
        expect(data.tooltip, isNot(contains(message)));
        node.visitChildren(checkPreviewSemantics);
        return true;
      }

      final cardSemantics = find.ancestor(
        of: card,
        matching: find.byWidgetPredicate((widget) =>
            widget is Semantics &&
            (widget.properties.label ?? '').contains('Mandelbrot fractal')),
      );
      checkPreviewSemantics(tester.getSemantics(cardSemantics));
    });

    Future<void> showApproximateGrid(
      WidgetTester tester, {
      Locale locale = const Locale('en'),
      double? textScale,
    }) async {
      await tester.pumpWidget(await buildTestWidget(
        viewModeLoader: () async => CatalogViewMode.miniatures,
        locale: locale,
        textScale: textScale,
      ));
      await tester.pumpAndSettle();
      // Seed the fallback after starting the catalog's thumbnail session.
      CatalogRuntimeThumbnailCache.setManifestForTesting(const <String>{});
      await tester.tap(find.byKey(const Key('catalogViewToggleButton')));
      await tester.pumpAndSettle();
    }

    testWidgets('approximate grid badge is localized and fits above the title',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      // Just below the two-to-one column breakpoint, the enlarged Spanish
      // label needs more vertical space than the usual thumbnail provides.
      await showApproximateGrid(tester,
          locale: const Locale('es'), textScale: 1.9375);

      const label = 'Vista previa aproximada';
      final card = startHereCard('mandelbrot');
      final badge = find.descendant(of: card, matching: find.text(label));
      expect(badge, findsOneWidget);
      expect(find.text('Preview approximate'), findsNothing);

      final caption =
          find.byKey(const Key('catalogStartHereCaption_core.mandelbrot'));
      final paragraph = tester.renderObject<RenderParagraph>(badge);
      expect(paragraph.didExceedMaxLines, isFalse);
      // Wrapped trailing whitespace may extend past the line; check the words.
      for (final word in RegExp(r'\S+').allMatches(label)) {
        final boxes = paragraph.getBoxesForSelection(
          TextSelection(baseOffset: word.start, extentOffset: word.end),
        );
        expect(boxes, isNotEmpty);
        for (final box in boxes) {
          expect(box.left, greaterThanOrEqualTo(0));
          expect(box.right, lessThanOrEqualTo(paragraph.size.width));
          expect(box.top, greaterThanOrEqualTo(0));
          expect(box.bottom, lessThanOrEqualTo(paragraph.size.height));
        }
      }
      final controls =
          find.byKey(const Key('catalogStartHereMathDetails_core.mandelbrot'));
      final badgeRect = tester.getRect(badge);
      expect(
          badgeRect.top, greaterThanOrEqualTo(tester.getRect(controls).bottom));
      expect(badgeRect.bottom, lessThanOrEqualTo(tester.getRect(caption).top));
      expect(tester.takeException(), isNull);
    });

    testWidgets('approximate grid badge clears 7:1 across thumbnail colors',
        (tester) async {
      await showApproximateGrid(tester);

      final card = startHereCard('mandelbrot');
      final preview = find.descendant(
        of: card,
        matching: find.byTooltip('Approximate preview; reduced quality'),
      );
      final badge = find.descendant(of: preview, matching: find.byType(Text));
      final style = tester.widget<Text>(badge).style!;
      final backing = tester.widget<Container>(find.ancestor(
        of: badge,
        matching: find.byWidgetPredicate(
          (widget) => widget is Container && widget.child is Text,
        ),
      ));
      final backingColor = (backing.decoration! as BoxDecoration).color!;
      expect(style.fontSize, greaterThanOrEqualTo(12));
      for (final thumbnail in [Colors.white, Colors.black]) {
        final background = Color.alphaBlend(backingColor, thumbnail);
        final foreground = Color.alphaBlend(style.color!, background);
        expect(contrastRatio(foreground, background), greaterThanOrEqualTo(7));
      }
    });

    for (final (width, columns, tileWidth, textScale) in [
      (360.0, 4, 76.0, 1.0),
      (390.0, 4, 83.5, 1.0),
      (600.0, 6, 88.0, 1.0),
      (1024.0, 10, 92.0, 1.0),
      (1920.0, 19, 91.8, 1.0),
      (390.0, 2, 175.0, 2.0),
    ]) {
      testWidgets('miniature tile geometry at ${width}dp and $textScale× text',
          (tester) async {
        await tester.binding.setSurfaceSize(Size(width, 1024));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        // Use a category with enough entries to fill multiple desktop rows.
        SharedPreferences.setMockInitialValues({
          'catalog_browse_category': 'Complex dynamics',
        });
        await tester.pumpWidget(await buildTestWidget(
          viewModeLoader: () async => CatalogViewMode.miniatures,
          textScale: textScale,
        ));
        await tester.pumpAndSettle();

        final cards = visibleModuleCards().hitTestable();
        final first = tester.getRect(cards.first);
        final firstRow = cards
            .evaluate()
            .map((element) => tester.getRect(find.byKey(element.widget.key!)))
            .where((rect) => rect.top == first.top)
            .toList();
        expect(firstRow, hasLength(columns));
        for (final rect in firstRow) {
          expect(rect.width, closeTo(tileWidth, 0.5));
          expect(rect.height, closeTo(rect.width, 0.5));
        }
        for (var i = 1; i < firstRow.length; i++) {
          expect(firstRow[i].left - firstRow[i - 1].right, closeTo(8, 0.5));
        }
        expect(tester.getRect(cards.at(columns)).top - first.bottom,
            closeTo(8, 0.5));
      });
    }

    testWidgets(
        'only grid cards have favorite controls; miniature tap opens viewer',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({
        'catalog_favorite_ids': ['core.mandelbrot'],
      });
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      void expectFavoriteControls({required bool inGrid}) {
        for (final element in visibleModuleCards().evaluate()) {
          final card = find.byKey(element.widget.key!);
          final key = find.byWidgetPredicate((widget) {
            final key = widget.key;
            return key is ValueKey<String> &&
                (!inGrid || widget is IconButton) &&
                (key.value.startsWith('catalogFavorite') ||
                    key.value.startsWith('catalogStartHereFavorite'));
          });
          final tip = find.byWidgetPredicate((widget) =>
              widget is Tooltip &&
              (widget.message == 'Add to favorites' ||
                  widget.message == 'Remove from favorites'));
          final expected = inGrid ? findsOneWidget : findsNothing;
          expect(find.descendant(of: card, matching: key), expected);
          expect(find.descendant(of: card, matching: tip), expected);
        }
      }

      expectFavoriteControls(inGrid: true);
      final toggle = find.byKey(const Key('catalogViewToggleButton'));
      await tester.tap(toggle); // List.
      await tester.pumpAndSettle();
      await tester.tap(toggle); // Miniatures.
      await tester.pumpAndSettle();
      expect(visibleModuleCards(), findsWidgets);
      expectFavoriteControls(inGrid: false);

      final card = startHereCard('julia');
      await tester.tapAt(tester.getTopRight(card) + const Offset(-20, 20));
      await tester.pumpAndSettle();
      expect(controller.module.id, 'julia');
      expect(find.byType(FractalViewerScreen), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('catalog_favorite_ids'), ['core.mandelbrot']);
    });

    testWidgets('list card subtitle meets 7:1 contrast on the card surface',
        (tester) async {
      await tester.pumpWidget(await buildTestWidget(theme: AppTheme.dark));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('catalogViewToggleButton')));
      await tester.pumpAndSettle();

      final subtitle = find.descendant(
        of: startHereCard('mandelbrot'),
        matching: find.text('2D / Complex dynamics'),
      );
      final color = tester.widget<Text>(subtitle).style!.color!;
      expect(contrastRatio(color, AppColors.surface), greaterThanOrEqualTo(7));
    });

    // 337dp is just above the four-column breakpoint.
    for (final (width, textScale) in [(360.0, 1.0), (337.0, 1.99)]) {
      testWidgets(
          'truncated miniature caption has a full-name tooltip and contrast '
          'at ${width}dp and $textScale× text',
          (tester) async {
        await tester.binding.setSurfaceSize(Size(width, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(await buildTestWidget(
          viewModeLoader: () async => CatalogViewMode.miniatures,
          textScale: textScale,
        ));
        await tester.pumpAndSettle();

        const name = 'Sierpinski Triangle';
        final card = startHereCard('sierpinski_triangle');
        final caption = find.descendant(of: card, matching: find.text(name));
        final text = tester.widget<Text>(caption);
        expect(text.style!.fontSize, greaterThanOrEqualTo(12));
        expect(text.maxLines, 2);
        expect(text.overflow, TextOverflow.ellipsis);
        expect(tester.renderObject<RenderParagraph>(caption).didExceedMaxLines,
            isTrue);
        expect(find.descendant(of: card, matching: find.byTooltip(name)),
            findsOneWidget);

        final scrim = find.ancestor(
          of: caption,
          matching: find.byWidgetPredicate((widget) =>
              widget is Container &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration).gradient is LinearGradient),
        );
        final gradient =
            (tester.widget<Container>(scrim).decoration! as BoxDecoration)
                .gradient! as LinearGradient;
        final scrimRect = tester.getRect(scrim);
        final textRect = tester.getRect(caption);
        // Keep some artwork exposed, including its approximate-preview tooltip.
        expect(scrimRect.top, greaterThan(tester.getRect(card).top + 1));
        expect(gradient.begin, Alignment.topCenter);
        expect(gradient.end, Alignment.bottomCenter);
        for (final y in [textRect.top, textRect.bottom]) {
          final position = (y - scrimRect.top) / scrimRect.height;
          final color =
              Color.lerp(gradient.colors.first, gradient.colors.last, position)!;
          expect(color.a, greaterThanOrEqualTo(0.87));
          expect(
              contrastRatio(
                  text.style!.color!, Color.alphaBlend(color, Colors.white)),
              greaterThanOrEqualTo(7));
        }
      });
    }

    testWidgets('miniatures view shows four thumbnails per row on phones',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final listBadge = find.text('Preview approximate');
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();
      // Seed the catalog session with no exact thumbnails so these cards
      // deterministically use the fallback as each view is built.
      CatalogRuntimeThumbnailCache.setManifestForTesting(const <String>{});

      await tester.tap(find.byKey(const Key('catalogViewToggleButton')));
      await tester.pumpAndSettle();
      expect(listBadge, findsWidgets);

      await tester.tap(find.byKey(const Key('catalogViewToggleButton')));
      await tester.pumpAndSettle();
      expect(listBadge, findsNothing);
      expect(find.text('Approximate preview'), findsNothing);

      const approximationMessage = 'Approximate preview; reduced quality';
      final cards = visibleModuleCards().hitTestable();
      expect(cards, findsAtLeastNWidgets(5));
      for (final card in cards.evaluate()) {
        final tooltip = find.descendant(
          of: find.byKey(card.widget.key!),
          matching: find.byTooltip(approximationMessage),
        );
        expect(tooltip, findsOneWidget);
        expect(tester.semantics.find(tooltip).getSemanticsData().tooltip,
            approximationMessage);
      }
      final firstRowY = tester.getTopLeft(cards.at(0)).dy;
      for (var i = 1; i < 4; i++) {
        expect(tester.getTopLeft(cards.at(i)).dy, firstRowY);
      }
      expect(tester.getTopLeft(cards.at(4)).dy, greaterThan(firstRowY));

      final prefs = await SharedPreferences.getInstance();
      expect(
          prefs.getInt('catalog_view_mode'), CatalogViewMode.miniatures.index);

      await tester.tap(find.byKey(const Key('catalogViewToggleButton')));
      await tester.pumpAndSettle();
      expect(find.text('Approximate preview'), findsWidgets); // Grid
    });
  });
}
