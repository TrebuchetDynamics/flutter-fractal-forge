import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/core/services/storage/preset_store.dart';
import 'package:flutter_fractals/core/services/platform/accessibility_service.dart';
import 'package:flutter_fractals/core/theme/app_theme.dart';
import 'package:flutter_fractals/features/catalog/data/catalog_family.dart';
import 'package:flutter_fractals/core/services/storage/renderer_settings_service.dart';
import 'package:flutter_fractals/features/catalog/fractal_catalog_screen.dart';
import 'package:flutter_fractals/features/viewer/fractal_viewer_screen.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/helpers/ui_test_helpers.dart';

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
              key.value.startsWith('catalogModuleCard_');
        });

    Finder moduleCard(String moduleId) =>
        find.byKey(Key('catalogModuleCard_core.$moduleId'));

    Future<void> showSearch(WidgetTester tester) async {
      await tester.tap(find.byKey(const Key('catalogSearchToggleButton')));
      await tester.pumpAndSettle();
    }

    Widget buildTestWidget({
      Future<CatalogViewMode> Function()? viewModeLoader,
      AccessibilityService? accessibility,
      Locale locale = const Locale('en'),
    }) {
      return MultiProvider(
        providers: [
          Provider.value(value: registry),
          ChangeNotifierProvider.value(value: controller),
          Provider.value(value: presetStore),
          if (accessibility != null)
            ChangeNotifierProvider.value(value: accessibility),
          ChangeNotifierProvider.value(value: rendererSettings),
        ],
        child: MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: FractalCatalogScreen(viewModeLoader: viewModeLoader),
          ),
        ),
      );
    }

    testWidgets('displays catalog modules in default grid view',
        (tester) async {
      await tester.pumpWidget(buildTestWidget());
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
        await tester.pumpWidget(buildTestWidget());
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

    testWidgets('defaults to all categories', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      expect(
        find.bySemanticsLabel(RegExp(r'All categories filter, selected')),
        findsOneWidget,
      );
    });

    testWidgets('category section headers collapse their cards',
        (tester) async {
      await tester.pumpWidget(buildTestWidget());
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
      await tester.pumpWidget(buildTestWidget());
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
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('catalogCategoryChip_all')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('catalogActiveCategoryChip')), findsNothing);
      expect(find.byKey(const Key('catalogClearFiltersButton')), findsNothing);
    });

    testWidgets('horizontal swipe changes category selection', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('catalogCategoryChip_all')));
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(RegExp(r'All categories filter, selected')),
        findsOneWidget,
      );

      await tester.fling(
        find.byKey(const Key('catalogCategorySwipeArea')),
        const Offset(-500, 0),
        1000,
      );
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(RegExp(r'All categories filter, selected')),
        findsNothing,
      );

      await tester.fling(
        find.byKey(const Key('catalogCategorySwipeArea')),
        const Offset(500, 0),
        1000,
      );
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(RegExp(r'All categories filter, selected')),
        findsOneWidget,
      );
    });

    testWidgets('category rail uses circular edge controls when it clips',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(buildTestWidget());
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

    testWidgets(
        'Spanish collection tabs stay fully visible beside a compact dimension menu',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(buildTestWidget(locale: const Locale('es')));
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

    testWidgets('offers dimension filters independently of families',
        (tester) async {
      await tester.pumpWidget(buildTestWidget());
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

    testWidgets('tapping module card selects module', (tester) async {
      final accessibility = await AccessibilityService.create();
      addTearDown(accessibility.dispose);
      addTearDown(tester
          .binding.platformDispatcher.clearAccessibilityFeaturesTestValue);
      for (final source in ['normal', 'system', 'app']) {
        tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
            FakeAccessibilityFeatures(disableAnimations: source == 'system');
        await accessibility.setReducedMotion(source == 'app');
        await tester.pumpWidget(buildTestWidget(accessibility: accessibility));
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
      await tester.pumpWidget(buildTestWidget());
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
      await tester.pumpWidget(buildTestWidget());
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

    for (final mode in CatalogViewMode.values) {
      testWidgets(
          'favorite keyboard activation does not open the card in ${mode.name}',
          (tester) async {
        SharedPreferences.setMockInitialValues({
          'catalog_browse_query': 'core.mandelbrot',
          'catalog_view_mode': mode.index,
        });
        await tester.pumpWidget(buildTestWidget());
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
        await tester.pumpWidget(buildTestWidget(accessibility: accessibility));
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
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      expect(find.byType(CustomScrollView), findsOneWidget);
    });

    testWidgets('has search icon', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      expect(
          find.byKey(const Key('catalogSearchToggleButton')), findsOneWidget);
    });

    testWidgets('grid cards keep a portrait layout on phone width',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      final box = tester.renderObject<RenderBox>(visibleModuleCards().first);
      expect(box.size.height, greaterThan(box.size.width));
    });

    testWidgets('favorite has compact artwork and a full touch target',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();
      final favorites = find.byWidgetPredicate((widget) =>
          widget.key is ValueKey<String> &&
          (widget.key as ValueKey<String>)
              .value
              .startsWith('catalogFavorite_'));
      final button = favorites.first;
      final id = (tester.widget(button).key as ValueKey<String>)
          .value
          .replaceFirst('catalogFavorite_', '');
      final visual = find.byKey(Key('catalogFavoriteVisual_$id'));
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
        child: SizedBox(width: 390, child: buildTestWidget()),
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
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      // At least one lazily-built module card should render in the viewport.
      expect(visibleModuleCards(), findsWidgets);
    });

    testWidgets('search miss shows empty state and clear restores results',
        (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      await showSearch(tester);
      await tester.enterText(
          find.byKey(const Key('catalogSearchField')), 'zzzz-no-match');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.search_off_rounded), findsOneWidget);
      expect(find.byKey(const Key('catalogClearSearchButton')), findsOneWidget);

      await tester.tap(find.byKey(const Key('catalogClearSearchButton')));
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

      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      // In list mode, toggle button should show "switch to miniatures" icon.
      expect(find.byIcon(Icons.view_module_rounded), findsOneWidget);
      // And the grid-to-list icon should not be the active toggle icon.
      expect(find.byIcon(Icons.view_list_rounded), findsNothing);
      expect(find.text('Approximate preview; reduced quality'), findsWidgets);
    });

    testWidgets('initial preference load does not overwrite a user view toggle',
        (tester) async {
      final loadedMode = Completer<CatalogViewMode>();

      await tester.pumpWidget(buildTestWidget(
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

      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byIcon(Icons.view_list_rounded), findsOneWidget);
    });

    testWidgets('view toggle switches to list mode and persists preference',
        (tester) async {
      await tester.pumpWidget(buildTestWidget());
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

    testWidgets('miniatures view shows four thumbnails per row on phones',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final badge = find.text('Preview approximate');
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();
      // Seed the catalog session with no exact thumbnails so these cards
      // deterministically use the fallback as each view is built.
      CatalogRuntimeThumbnailCache.setManifestForTesting(const <String>{});

      await tester.tap(find.byKey(const Key('catalogViewToggleButton')));
      await tester.pumpAndSettle();
      expect(badge, findsWidgets); // List

      await tester.tap(find.byKey(const Key('catalogViewToggleButton')));
      await tester.pumpAndSettle();
      expect(badge, findsNothing);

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
      expect(badge, findsWidgets); // Grid
    });
  });
}
