import 'dart:math';
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/core/services/rendering/palette/palette_service.dart';
import 'package:flutter_fractals/core/services/storage/history_store.dart';
import 'package:flutter_fractals/core/theme/app_theme.dart';
import 'package:flutter_fractals/core/services/storage/preset_store.dart';
import 'package:flutter_fractals/core/services/storage/renderer_settings_service.dart';
import 'package:flutter_fractals/features/history/history_provider.dart';
import 'package:flutter_fractals/features/viewer/calm_quick_palettes.dart';
import 'package:flutter_fractals/features/viewer/fractal_viewer_screen.dart';
import 'package:flutter_fractals/shared/widgets/app_bottom_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/overflow_guard.dart';
import '../helpers/viewer_test_app.dart';

void main() {
  group('palette picker', () {
    late ModuleRegistry registry;
    late FractalController controller;
    late PresetStore presetStore;
    late RendererSettingsService rendererSettings;
    late HistoryStore historyStore;
    late HistoryProvider historyProvider;
    late PaletteService paletteService;
    bool paletteDisposed = false;

    setUp(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      paletteDisposed = false;
      SharedPreferences.setMockInitialValues({});
      registry = ModuleRegistry();
      controller = FractalController(registry);
      presetStore = await PresetStore.create();
      rendererSettings =
          RendererSettingsService(await SharedPreferences.getInstance());
      historyStore = await HistoryStore.create();
      historyProvider = HistoryProvider(store: historyStore);
      paletteService = await PaletteService.create();
    });

    tearDown(() {
      historyProvider.dispose();
      controller.dispose();
      rendererSettings.dispose();
      if (!paletteDisposed) paletteService.dispose();
    });

    Future<Widget> buildTestWidget({
      double textScale = 1.0,
      ThemeData? theme,
      Locale locale = const Locale('en'),
      Random? quickPaletteRandom,
    }) =>
        viewerTestApp(
          controller: controller,
          rendererSettings: rendererSettings,
          locale: locale,
          theme: theme,
          textScale: textScale,
          extraProviders: [
            Provider.value(value: presetStore),
            ChangeNotifierProvider.value(value: historyProvider),
          ],
          home: FractalViewerScreen(quickPaletteRandom: quickPaletteRandom),
        );

    Future<void> openPicker(
      WidgetTester tester, {
      double textScale = 1.0,
      ThemeData? theme,
      Locale locale = const Locale('en'),
    }) async {
      await tester.pumpWidget(
        await buildTestWidget(
            textScale: textScale, theme: theme, locale: locale),
      );
      await tester.pumpAndSettle();
      final palette = find.byKey(const ValueKey('viewerPaletteButton'));
      if (palette.evaluate().isEmpty) {
        await tester.tap(find.byKey(const ValueKey('viewerToolsButton')));
        await tester.pumpAndSettle();
      }
      // A wrapped rail builds offscreen cells too; existence is not visibility.
      await tester.ensureVisible(palette);
      await tester.pumpAndSettle();
      expect(palette.hitTestable(), findsOneWidget);
      // A long press on Color opens the picker.
      await tester.longPress(palette);
      await tester.pumpAndSettle();
    }

    final row = find.byKey(const ValueKey('palettePickerScroll'));
    final scrollable =
        find.descendant(of: row, matching: find.byType(Scrollable));
    Finder choice(int value) => find.byKey(ValueKey('paletteChoice$value'));
    Finder swatch(Finder tile) => find.descendant(
          of: tile,
          matching: find.byWidgetPredicate((widget) =>
              widget is DecoratedBox &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration).gradient is LinearGradient),
        );

    void expectInside(Rect inner, Rect outer) {
      expect(inner.left, greaterThanOrEqualTo(outer.left - 0.01));
      expect(inner.right, lessThanOrEqualTo(outer.right + 0.01));
      expect(inner.top, greaterThanOrEqualTo(outer.top - 0.01));
      expect(inner.bottom, lessThanOrEqualTo(outer.bottom + 0.01));
    }

    for (final size in const [Size(411, 914), Size(360, 640)]) {
      testWidgets('palette strip leaves at least 64% of $size visible',
          (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.reset);
        await openPicker(tester, theme: AppTheme.dark);

        final top = tester.getTopLeft(find.byType(AppBottomSheet)).dy;
        expect(top.round(), greaterThanOrEqualTo((size.height * 0.64).round()),
            reason: 'sheet top at y=$top on $size');
      });
    }

    testWidgets(
        'Tools palette settings keeps Close and title pinned during a drag',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(411, 914));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();
      final tools = find.byKey(const ValueKey('viewerToolsButton'));
      await tester.ensureVisible(tools);
      await tester.pumpAndSettle();
      expect(tools.hitTestable(), findsOneWidget);
      await tester.tap(tools);
      await tester.pumpAndSettle();
      final settings =
          find.byKey(const ValueKey('viewerColorCycleButtonOptions'));
      await tester.ensureVisible(settings);
      await tester.pumpAndSettle();
      expect(settings.hitTestable(), findsOneWidget);
      await tester.tap(settings);
      await tester.pumpAndSettle();
      final title = find.text('Color Scheme');
      final close = find.byTooltip('Close');
      final titleBounds = tester.getRect(title);
      final closeBounds = tester.getRect(close);

      await tester.drag(row, const Offset(-20000, 0));
      await tester.pumpAndSettle();
      expect(choice(63).hitTestable(), findsOneWidget);
      expectInside(tester.getRect(choice(63)), tester.getRect(row));
      expect(tester.getRect(title), titleBounds);
      expect(tester.getRect(close), closeBounds);
      expect(title.hitTestable(), findsOneWidget);
      expect(close.hitTestable(), findsOneWidget);
      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(row, findsNothing);
    });

    Future<Finder> showSeededColorButton(WidgetTester tester, String id) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      controller.selectModule(registry.byId(id), animate: false);
      await tester.pumpWidget(
        await buildTestWidget(quickPaletteRandom: Random(577)),
      );
      await tester.pumpAndSettle();
      final button = find.byKey(const ValueKey('viewerPaletteButton'));
      expect(button.hitTestable(), findsOneWidget);
      return button;
    }

    testWidgets('Color enters the calm list and reaches every entry', (
      tester,
    ) async {
      final calmSchemes = calmQuickPaletteIndices.toSet();
      final color = await showSeededColorButton(tester, 'mandelbrot');
      expect(controller.params['colorScheme'], 19);
      await tester.tap(color);
      expect(controller.params['colorScheme'], isIn(calmSchemes));
      expect(controller.params['colorScheme'], isNot(19));
      // A restored scheme outside the calm list can still enter it.
      controller.updateParam('colorScheme', 1);
      expect(1, isNot(isIn(calmSchemes)));
      var current = controller.params['colorScheme'];
      final reached = <Object?>{};
      for (var i = 0; i < 200; i++) {
        await tester.tap(color);
        final next = controller.params['colorScheme'];
        expect(next, isIn(calmSchemes), reason: 'quick press ${i + 1}');
        expect(next, isNot(current));
        reached.add(next);
        current = next;
      }
      expect(reached, calmSchemes);
      await tester.pumpAndSettle();
      expect(row, findsNothing);
    });

    testWidgets('Color still reaches all four module-local palettes', (
      tester,
    ) async {
      final color = await showSeededColorButton(tester, 'ulam_spiral');
      final reached = <Object?>{};
      for (var i = 0; i < 40; i++) {
        final current = controller.params['colorScheme'];
        await tester.tap(color);
        final next = controller.params['colorScheme'];
        expect(next, isNot(current));
        reached.add(next);
      }
      expect(reached, {0, 1, 2, 3});
      await tester.pumpAndSettle();
    });

    for (final id in ['mandelbrot_tex', 'julia']) {
      testWidgets('Color is unrestricted for the $id palette sampler', (
        tester,
      ) async {
        final color = await showSeededColorButton(tester, id);
        if (id == 'julia') {
          // This zoom selects the texture-sampling perturbation shader.
          controller.updateView(controller.view.copyWith(zoom: 1e7));
          await tester.pumpAndSettle();
        }
        final reached = <Object?>{};
        for (var i = 0; i < 40; i++) {
          await tester.tap(color);
          reached.add(controller.params['colorScheme']);
        }
        expect(reached.difference(calmQuickPaletteIndices.toSet()), isNotEmpty);
        await tester.pumpAndSettle();
      });
    }

    testWidgets('Tools Next palette advances from index 1 to index 2', (
      tester,
    ) async {
      await showSeededColorButton(tester, 'mandelbrot');
      controller.updateParam('colorScheme', 1);
      await tester.pumpAndSettle();
      expect(controller.params['colorScheme'], 1);
      await tester.tap(find.byKey(const ValueKey('viewerToolsButton')));
      await tester.pumpAndSettle();
      final next = find.byKey(const ValueKey('viewerColorCycleButton'));
      await tester.ensureVisible(next);
      await tester.pumpAndSettle();
      await tester.tap(next);
      expect(controller.params['colorScheme'], 2);
      await tester.pumpAndSettle();
    });

    testWidgets('normal initial selection retains visible title and close',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await openPicker(tester, theme: AppTheme.dark);
      expect(find.byType(AppBottomSheetHeader).hitTestable(), findsOneWidget);
      expect(find.byIcon(Icons.close_rounded).hitTestable(), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_rounded).hitTestable(),
          findsOneWidget);
      final initialScheme = controller.params['colorScheme'] as int;
      final otherScheme = initialScheme == 0 ? 1 : initialScheme - 1;
      final selected = tester.widget<AnimatedContainer>(find.descendant(
          of: choice(initialScheme), matching: find.byType(AnimatedContainer)));
      await tester.scrollUntilVisible(
          choice(otherScheme), initialScheme == 0 ? 100 : -100,
          scrollable: scrollable);
      await tester.pumpAndSettle();
      final unselected = tester.widget<AnimatedContainer>(find.descendant(
          of: choice(otherScheme), matching: find.byType(AnimatedContainer)));
      final selectedDecoration = selected.decoration! as BoxDecoration;
      final unselectedDecoration = unselected.decoration! as BoxDecoration;
      expect(
          selectedDecoration.color, AppTheme.dark.colorScheme.primaryContainer);
      expect((selectedDecoration.border! as Border).top.color,
          AppTheme.dark.colorScheme.primary);
      expect((unselectedDecoration.border! as Border).top.color,
          Colors.transparent,
          reason: 'Unselected outlines must not overwhelm the selected state');
    });

    testWidgets('opens with a deep selected palette visible', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      controller.updateParam('colorScheme', 63);

      await openPicker(tester);

      expect(choice(63).hitTestable(), findsOneWidget);
      expectInside(tester.getRect(choice(63)), tester.getRect(row));
    });

    testWidgets(
        'desktop picker reveals a middle selection inside its capped panel',
        (tester) async {
      const size = Size(1440, 900);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.binding.setSurfaceSize(size);
      addTearDown(() async {
        tester.view.reset();
        await tester.binding.setSurfaceSize(null);
      });
      controller.updateParam('colorScheme', 31);
      await openPicker(tester, theme: AppTheme.dark);
      expect(choice(31).hitTestable(), findsOneWidget);
      expectInside(tester.getRect(choice(31)), tester.getRect(row));
    });
    testWidgets('sheet and selection follow the active color system',
        (tester) async {
      await openPicker(tester, theme: AppTheme.highContrast);

      final sheetContainer = tester.widget<Container>(
        find
            .descendant(
              of: find.byType(AppBottomSheet),
              matching: find.byType(Container),
            )
            .first,
      );
      final sheetDecoration = sheetContainer.decoration! as BoxDecoration;
      expect(sheetDecoration.color, HighContrastColors.surface);

      final selectedIcon = tester.widget<Icon>(
        find.byIcon(Icons.check_circle_rounded),
      );
      expect(selectedIcon.color, HighContrastColors.primary);
    });

    testWidgets('previews preserve authored palette stop positions',
        (tester) async {
      controller.updateParam('colorScheme', 0);
      await openPicker(tester);

      final fireSwatch = tester.widget<DecoratedBox>(swatch(choice(0)));
      final firePreview =
          (fireSwatch.decoration as BoxDecoration).gradient! as LinearGradient;

      expect(firePreview.stops, [0.0, 0.35, 0.7, 1.0]);
    });

    testWidgets('marks exactly one palette as selected for screen readers',
        (tester) async {
      final handle = tester.ensureSemantics();
      controller.updateParam('colorScheme', 13);
      await openPicker(tester);
      final target = choice(14);
      await tester.scrollUntilVisible(target, 150, scrollable: scrollable);
      await tester.pump();
      await tester.tap(target);
      await tester.pumpAndSettle();
      expect(controller.params['colorScheme'], 14);
      expect(row, findsOneWidget);

      final selected = <String>[];
      void walk(SemanticsNode node) {
        if (!node.isMergedIntoParent) {
          final data = node.getSemanticsData();
          if (data.flagsCollection.isSelected == Tristate.isTrue) {
            selected.add(data.label);
          }
        }
        node.visitChildren((child) {
          walk(child);
          return true;
        });
      }

      // Semantics live on this pipeline owner; rootPipelineOwner.semanticsOwner
      // is null in a widget test. Matches test/a11y/semantics/.
      // ignore: deprecated_member_use
      walk(tester.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode!);

      // The active palette is otherwise signalled only by a check icon and a
      // border colour, neither of which reaches a screen reader.
      expect(
        selected,
        hasLength(1),
        reason: 'the active palette carries no selected state',
      );
      final label = find.descendant(of: target, matching: find.byType(Text));
      expect(selected.single, tester.widget<Text>(label).data);
      handle.dispose();
    });

    for (final locale in const [Locale('en'), Locale('es')]) {
      for (final size in const [
        Size(320, 480),
        Size(320, 568),
        Size(411, 914),
        Size(568, 320),
        Size(1280, 720)
      ]) {
        for (final scale in [1.0, 2.0, 3.0]) {
          testWidgets(
              'full palette labels fit ${size.width}x${size.height} ${scale}x $locale',
              (tester) async {
            tester.view.devicePixelRatio = 1;
            tester.view.physicalSize = size;
            tester.view.viewPadding = switch (size) {
              const Size(320, 480) =>
                const FakeViewPadding(top: 24, bottom: 48),
              const Size(320, 568) => const FakeViewPadding(bottom: 34),
              const Size(568, 320) =>
                const FakeViewPadding(left: 30, top: 24, right: 30, bottom: 48),
              _ => const FakeViewPadding(),
            };
            tester.view.padding = tester.view.viewPadding;
            addTearDown(tester.view.reset);
            controller.updateParam('colorScheme', 13);
            await openPicker(tester,
                textScale: scale, locale: locale, theme: AppTheme.highContrast);
            if (scale == 1 && size.width < size.height) {
              final top = tester.getTopLeft(find.byType(AppBottomSheet)).dy;
              expect(top, greaterThanOrEqualTo(size.height * 0.64 - 0.01));
            }
            final position = tester.state<ScrollableState>(scrollable).position;
            expect(position.axis, Axis.horizontal);
            expectInside(tester.getRect(choice(13)), tester.getRect(row));
            position.jumpTo(0);
            await tester.pumpAndSettle();
            for (var value = 0; value < 64; value++) {
              final tile = choice(value);
              await tester.scrollUntilVisible(tile, 150,
                  scrollable: scrollable);
              await tester.pump();
              final label =
                  find.descendant(of: tile, matching: find.byType(Text));
              final bounds = tester.getRect(tile);
              expectInside(bounds, tester.getRect(row));
              expectInside(tester.getRect(label), bounds);
              expect(tester.getSize(swatch(tile)).height, greaterThan(0));
              expect(bounds.width, greaterThanOrEqualTo(48));
              expect(bounds.height, greaterThanOrEqualTo(48));
              expect(tester.widget<Text>(label).maxLines, isNull,
                  reason: 'palette names must not be ellipsized');
              final paragraph = tester.renderObject<RenderParagraph>(label);
              final text = tester.widget<Text>(label).data!;
              for (final word in RegExp(r'\S+').allMatches(text)) {
                final boxes = paragraph.getBoxesForSelection(TextSelection(
                    baseOffset: word.start, extentOffset: word.end));
                expect(boxes, isNotEmpty, reason: 'Missing word in $text');
                if (value == 13) {
                  expect(boxes, hasLength(1),
                      reason: 'No mid-word breaks in $text');
                }
                for (final box in boxes) {
                  expectInside(box.toRect(), Offset.zero & paragraph.size);
                }
              }
            }
            expect(choice(63).hitTestable(), findsOneWidget);
            expect(
                find.byIcon(Icons.close_rounded).hitTestable(), findsOneWidget);
            expect(tester.takeException(), isNull);
          });
        }
      }
    }

    testWidgets('selecting a palette updates the controller and actual preview',
        (tester) async {
      controller.updateParam('colorScheme', 13);
      await openPicker(tester);
      final target = find.byKey(const ValueKey('paletteChoice14'));
      await tester.scrollUntilVisible(target, 150,
          scrollable: find.descendant(
              of: find.byKey(const ValueKey('palettePickerScroll')),
              matching: find.byType(Scrollable)));
      await tester.pump();
      await tester.tap(target);
      await tester.pumpAndSettle();
      expect(controller.params['colorScheme'], 14);
      final palette = paletteService.paletteAtIndex(14);
      final preview = tester
          .widgetList<DecoratedBox>(
              find.descendant(of: target, matching: find.byType(DecoratedBox)))
          .map((box) => box.decoration)
          .whereType<BoxDecoration>()
          .map((d) => d.gradient)
          .whereType<LinearGradient>()
          .single;
      expect(preview.colors,
          [for (final stop in palette.stops) Color(stop.colorArgb)]);
      expect(preview.stops, [for (final stop in palette.stops) stop.position]);
      expect(
          find.descendant(
              of: target, matching: find.byIcon(Icons.check_circle_rounded)),
          findsOneWidget);
    });

    testWidgets(
        'every indexed preview uses actual stops and final palette is selectable',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await openPicker(tester, textScale: 3, locale: const Locale('es'));
      tester.state<ScrollableState>(scrollable).position.jumpTo(0);
      await tester.pumpAndSettle();
      for (var i = 0; i < 64; i++) {
        final tile = find.byKey(ValueKey('paletteChoice$i'));
        await tester.scrollUntilVisible(tile, 150,
            maxScrolls: 100,
            scrollable: find.descendant(
                of: find.byKey(const ValueKey('palettePickerScroll')),
                matching: find.byType(Scrollable)));
        final preview = tester
            .widgetList<DecoratedBox>(
                find.descendant(of: tile, matching: find.byType(DecoratedBox)))
            .map((box) => box.decoration)
            .whereType<BoxDecoration>()
            .map((d) => d.gradient)
            .whereType<LinearGradient>()
            .single;
        final palette = paletteService.paletteAtIndex(i);
        expect(preview.colors,
            [for (final stop in palette.stops) Color(stop.colorArgb)],
            reason: 'actual preview $i');
        expect(
            preview.stops, [for (final stop in palette.stops) stop.position]);
      }
      final finalTile = find.byKey(const ValueKey('paletteChoice63'));
      await tester.ensureVisible(finalTile);
      await tester.pumpAndSettle();
      expect(finalTile.hitTestable(), findsOneWidget);
      await tester.tap(finalTile);
      await tester.pumpAndSettle();
      expect(controller.params['colorScheme'], 63);
      expect(
          find.descendant(
              of: finalTile, matching: find.byIcon(Icons.check_circle_rounded)),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    for (final language in ['en', 'es']) {
      testWidgets('short landscape retains final palette and close ($language)',
          (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(568, 320);
        tester.view.viewPadding =
            const FakeViewPadding(left: 30, top: 24, bottom: 48, right: 30);
        tester.view.padding = tester.view.viewPadding;
        addTearDown(tester.view.reset);
        controller.updateParam('colorScheme', 63);
        await openPicker(tester,
            textScale: 3,
            locale: Locale(language),
            theme: AppTheme.highContrast);
        final finalTile = choice(63);
        expect(finalTile.hitTestable(), findsOneWidget);
        expectInside(tester.getRect(finalTile), tester.getRect(row));
        final label =
            find.descendant(of: finalTile, matching: find.byType(Text));
        expectInside(tester.getRect(label), tester.getRect(finalTile));
        final check = find.descendant(
            of: finalTile, matching: find.byIcon(Icons.check_circle_rounded));
        expect(check.hitTestable(), findsOneWidget);
        expectInside(tester.getRect(check), tester.getRect(swatch(finalTile)));
        controller.updateParam('colorScheme', 0);
        await tester.pumpAndSettle();
        await tester.tap(finalTile);
        await tester.pumpAndSettle();
        expect(controller.params['colorScheme'], 63);
        final close = find.byIcon(Icons.close_rounded);
        expect(close.hitTestable(), findsOneWidget);
        expect(
            tester
                .getSize(find
                    .ancestor(of: close, matching: find.byType(GestureDetector))
                    .first)
                .height,
            greaterThanOrEqualTo(48));
        await tester.tap(close);
        await tester.pumpAndSettle();
        expect(row, findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    for (final (id, max, label, locale) in const [
      ('mandelbox', 8, 'Sculptural', Locale('en')),
      ('mandelbulb', 4, 'Escultural', Locale('es')),
    ]) {
      testWidgets('$id picker keeps every legacy choice alongside $label',
          (tester) async {
        await tester.binding.setSurfaceSize(const Size(1200, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        controller.selectModule(registry.byId(id), animate: false);
        controller.updateParam('colorScheme', 2);
        await openPicker(tester, locale: locale);

        tester.state<ScrollableState>(scrollable).position.jumpTo(0);
        await tester.pumpAndSettle();
        for (var value = 0; value <= max; value++) {
          await tester.scrollUntilVisible(choice(value), 150,
              scrollable: scrollable);
          await tester.pump();
          expect(choice(value).hitTestable(), findsOneWidget);
        }
        expect(choice(max + 1), findsNothing);
        final sculpture = choice(max);
        expect(find.descendant(of: sculpture, matching: find.text(label)),
            findsOneWidget);
        expect(
          find.descendant(
              of: sculpture, matching: find.byIcon(Icons.palette_outlined)),
          findsOneWidget,
          reason: 'Sculptural is not a global palette swatch',
        );
        await tester.tap(sculpture);
        await tester.pumpAndSettle();
        expect(controller.params['colorScheme'], max);
        await tester.scrollUntilVisible(choice(2), -150,
            scrollable: scrollable);
        await tester.pump();
        await tester.tap(choice(2));
        await tester.pumpAndSettle();
        expect(controller.params['colorScheme'], 2);
        expect(
            find.descendant(
                of: choice(2),
                matching: find.byIcon(Icons.check_circle_rounded)),
            findsOneWidget);
      });

      testWidgets('$id palette randomization uses the module-local range',
          (tester) async {
        await tester.binding.setSurfaceSize(const Size(1200, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        controller.selectModule(registry.byId(id), animate: false);
        await tester.pumpWidget(await buildTestWidget());
        await tester.pumpAndSettle();
        final palette = find.byKey(const ValueKey('viewerPaletteButton'));
        expect(palette.hitTestable(), findsOneWidget);
        for (final start in [2, max]) {
          final results = <Object?>{};
          // Sample fixed starts: starting from max must not just wrap to 0,
          // and starting from a legacy ID must not always choose Sculptural.
          for (var draw = 0; draw < 24; draw++) {
            controller.updateParam('colorScheme', start);
            await tester.tap(palette);
            final result = controller.params['colorScheme'];
            expect(result, inInclusiveRange(0, max));
            expect(result, isNot(start));
            results.add(result);
          }
          expect(results.length, greaterThan(1));
        }
        await tester.pumpAndSettle();
      });
    }

    testWidgets('missing palette service does not invent a gradient',
        (tester) async {
      paletteService.dispose();
      paletteDisposed = true;
      await openPicker(tester);
      final gradients = tester
          .widgetList<DecoratedBox>(find.descendant(
              of: find.byKey(const ValueKey('palettePickerScroll')),
              matching: find.byType(DecoratedBox)))
          .map((box) => box.decoration)
          .whereType<BoxDecoration>()
          .map((d) => d.gradient)
          .whereType<LinearGradient>();
      expect(gradients, isEmpty);
      expect(find.byIcon(Icons.palette_outlined), findsWidgets);
      expect(
          tester
              .widgetList<Semantics>(find.descendant(
                  of: find.byKey(const ValueKey('palettePickerScroll')),
                  matching: find.byType(Semantics)))
              .any((node) =>
                  node.properties.hint == 'Palette preview unavailable'),
          isTrue);
    });

    for (final scale in const [1.0, 1.5, 2.0, 3.0]) {
      testWidgets('picker strip survives a ${scale}x text scale',
          (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await expectNoOverflow(
          () => openPicker(tester, textScale: scale),
          reason: 'at $scale x',
        );
        expectInside(
            tester.getRect(choice(controller.params['colorScheme'] as int)),
            tester.getRect(row));
      });
    }
  });
}
