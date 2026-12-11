import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/core/services/platform/accessibility_service.dart';
import 'package:flutter_fractals/core/services/storage/renderer_settings_service.dart';
import 'package:flutter_fractals/core/theme/app_theme.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/features/viewer/chrome/fractal_controls_hud.dart';
import 'package:flutter_fractals/features/viewer/fractal_viewer_screen.dart';
import 'package:flutter_fractals/features/viewer/chrome/fractal_view_controls.dart';
import 'package:flutter_fractals/shared/widgets/app_tool_button.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/overflow_guard.dart';
import '../../helpers/viewer_test_app.dart';
import '../semantics/interactive_name_audit.dart';
import '../shared/a11y_test_helpers.dart';

void main() {
  group('FractalViewerScreen accessibility', () {
    late ModuleRegistry registry;
    late FractalController controller;
    late AccessibilityService accessibilityService;
    late RendererSettingsService rendererSettingsService;

    setUp(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      registry = ModuleRegistry();
      controller = FractalController(registry);
      accessibilityService = await AccessibilityService.create();
      rendererSettingsService = await RendererSettingsService.create();
    });

    tearDown(() {
      controller.dispose();
    });

    Future<Widget> buildApp({
      double textScale = 1.0,
      Locale locale = const Locale('en'),
    }) {
      return viewerTestApp(
        controller: controller,
        accessibility: accessibilityService,
        rendererSettings: rendererSettingsService,
        locale: locale,
        theme: AppTheme.dark,
        textScale: textScale,
        home: const FractalViewerScreen(),
      );
    }

    testWidgets('meets Android tap target guideline', (tester) async {
      await tester.pumpWidget(await buildApp());
      await expectMeetsAccessibilityGuideline(
          tester, androidTapTargetGuideline);
    });

    testWidgets('meets labeled tap target guideline', (tester) async {
      await tester.pumpWidget(await buildApp());
      await expectMeetsAccessibilityGuideline(
          tester, labeledTapTargetGuideline);
    });

    testWidgets('meets text contrast guideline', (tester) async {
      await tester.pumpWidget(await buildApp());
      await expectMeetsAccessibilityGuideline(tester, textContrastGuideline);
    });

    testWidgets('every control is named exactly once', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(await buildApp());
      await pumpAccessibilityTestFrames(tester);

      final root = semanticsRoot(tester);
      expect(operableControlNames(root), isNotEmpty,
          reason: 'the toolbar never entered, so the rest of this and the '
              'guidelines above would pass vacuously');
      const toolbarNames = {
        'viewerPreviousFractalButton': 'Undo',
        'viewerPlayButton': 'Start auto-explore',
        'viewerControlsButton': 'Randomize parameters',
        'viewerPaletteButton':
            'Randomize palette. Long press for palette settings',
        'viewerRandomFractalFab': 'Random Fractal',
        'viewerSaveShareButton':
            'Save image. Long press for save and share options',
        'viewerToolsButton': 'Tools',
      };
      final visible = toolbarNames.entries.where((entry) {
        final finder = find.byKey(ValueKey(entry.key));
        if (finder.evaluate().isEmpty) return false;
        final tool = tester.widget<AppToolButton>(finder);
        return tool.onPressed != null || tool.onLongPress != null;
      }).toList();
      expect(visible.map((entry) => entry.key),
          containsAll(['viewerControlsButton', 'viewerSaveShareButton']));
      for (final entry in visible) {
        expect(operableControlNames(root).where((name) => name == entry.value),
            hasLength(1));
      }
      expect(
          operableControlNames(root)
              .where((name) => name == 'Mandelbrot. Show formula and limits.'),
          hasLength(1));
      expect(operableControlNames(root), hasLength(visible.length + 2),
          reason: 'visible toolbar tools, the title button and the canvas, '
              'not hidden More rows');
      expect(findUnnamedControls(root).map((c) => '$c').toList(), isEmpty);
      expect(findStackedStops(root), isEmpty);
      expect(findUnnamedSliders(root), isEmpty);

      handle.dispose();
      await disposeAccessibilityTestWidget(tester);
    });

    for (final (locale, label) in [
      (const Locale('en'), 'Mandelbrot. Show formula and limits.'),
      (const Locale('es'), 'Mandelbrot. Mostrar fórmula y límites.'),
    ]) {
      testWidgets('viewer title is an accessible formula button in $locale',
          (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 568));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(await buildApp(locale: locale));
        await pumpAccessibilityTestFrames(tester);

        final node = tester.getSemantics(find.bySemanticsLabel(label));
        expect(node.label, label);
        expect(node.flagsCollection.isButton, isTrue);
        expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
        expect(node.rect.width, greaterThanOrEqualTo(48));
        expect(node.rect.height, greaterThanOrEqualTo(48));
        await disposeAccessibilityTestWidget(tester);
      });
    }

    testWidgets('Save has exactly one localized operable node in Spanish',
        (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(await buildApp(locale: const Locale('es')));
      await pumpAccessibilityTestFrames(tester);
      const label = 'Guardar imagen. Mantén presionado para ver las opciones '
          'de guardado y uso compartido';
      expect(find.byTooltip(label), findsOneWidget);
      expect(
          operableControlNames(semanticsRoot(tester))
              .where((name) => name == label),
          hasLength(1));
      handle.dispose();
      await disposeAccessibilityTestWidget(tester);
    });

    testWidgets('Controls HUD removes the overlapping toolbar and semantics',
        (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(await buildApp());
      await pumpAccessibilityTestFrames(tester);

      // A long press opens Controls directly.
      await tester
          .longPress(find.byKey(const ValueKey('viewerControlsButton')));
      await pumpAccessibilityTestFrames(tester);

      expect(find.byType(FractalControlsHud), findsOneWidget);
      expect(find.byKey(const ValueKey('viewerControlsButton')), findsNothing);
      expect(find.bySemanticsLabel('More'), findsNothing);
      expect(find.byKey(const ValueKey('viewerFourierFab')), findsNothing);
      expect(find.bySemanticsLabel('Fourier view'), findsNothing);

      handle.dispose();
      await disposeAccessibilityTestWidget(tester);
    });

    for (final scale in [1.0, 3.0]) {
      testWidgets(
          'More tools remain named once with accessible targets at ${scale}x',
          (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 568));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(await buildApp(textScale: scale));
        await pumpAccessibilityTestFrames(tester);
        Future<void> audit(Iterable<MapEntry<String, String>> entries) async {
          for (final entry in entries) {
            final tool = find.byKey(ValueKey(entry.key));
            await tester.ensureVisible(tool);
            await pumpAccessibilityTestFrames(tester);
            expect(tool.hitTestable(), findsOneWidget, reason: entry.key);
            final target = tester.getSize(tool);
            expect(target.width, greaterThanOrEqualTo(48), reason: entry.key);
            expect(target.height, greaterThanOrEqualTo(48), reason: entry.key);
            final root = semanticsRoot(tester);
            // This harness has no HistoryProvider, so Redo is named but disabled.
            expect(
                operableControlNames(root).where((name) => name == entry.value),
                hasLength(entry.key == 'viewerRedoButton' ? 0 : 1),
                reason: entry.key);
            expect(findUnnamedControls(root), isEmpty, reason: entry.key);
            expect(findStackedStops(root), isEmpty, reason: entry.key);
            expect(findUnnamedSliders(root), isEmpty, reason: entry.key);
            // Audit the fully revealed control, not unrelated rows clipped by
            // the scroll viewport (whose visible semantics may be a thin sliver).
            final semanticTarget = tester
                .getSemantics(find.descendant(
                    of: tool, matching: find.bySemanticsLabel(entry.value)))
                .rect
                .size;
            expect(semanticTarget.width, greaterThanOrEqualTo(48),
                reason: entry.key);
            expect(semanticTarget.height, greaterThanOrEqualTo(48),
                reason: entry.key);
            await expectLater(
                tester, meetsGuideline(labeledTapTargetGuideline));
          }
        }

        await tester
            .ensureVisible(find.byKey(const ValueKey('viewerSaveShareButton')));
        await pumpAccessibilityTestFrames(tester);
        await tester.longPress(find.byKey(const ValueKey('viewerSaveShareButton')));
        await pumpAccessibilityTestFrames(tester);
        await audit(const {
          'viewerOpenExportAction': 'Export',
          'viewerShareLinkAction': 'Copy view link',
          'viewerShareImageAction': 'Share image',
        }.entries);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await pumpAccessibilityTestFrames(tester);
        await tester
            .ensureVisible(find.byKey(const ValueKey('viewerToolsButton')));
        await pumpAccessibilityTestFrames(tester);
        await tester.tap(find.byKey(const ValueKey('viewerToolsButton')));
        await pumpAccessibilityTestFrames(tester);

        final tools = {
          'viewerRandomOptionsAction': 'Random options',
          'viewerColorCycleButton': 'Next palette',
          'viewerColorCycleButtonOptions': 'Palette settings',
          'viewerAutoExploreButton': 'Start auto-explore',
          'viewerAutoExploreButtonOptions': 'Exploration settings',
          'viewerKaleidoscopeFab': 'Kaleidoscope',
          'viewerKaleidoscopeFabOptions': 'Kaleidoscope settings',
          'viewerFourierFab': 'Fourier view',
          'viewerFourierFabOptions': 'Fourier settings',
          'viewerTextOverlayFab': 'Text overlay',
          'viewerTextOverlayFabOptions': 'Edit text overlay',
          'viewerRedoButton': 'Redo',
          'viewerFullscreenButton': 'Fullscreen view',
          'viewerSaveShareOptions': 'Save & share',
        };
        // Suppressed primaries are also single, fully named menu stops.
        for (final button in tester.widgetList<FloatingActionButtonWidget>(
            find.descendant(
                of: find.byType(BottomSheet),
                matching: find.byType(FloatingActionButtonWidget)))) {
          tools.putIfAbsent(
              (button.key! as ValueKey<String>).value, () => button.tooltip);
        }
        await audit(tools.entries);
        handle.dispose();
        await disposeAccessibilityTestWidget(tester);
      });
    }

    /// Fullscreen strips the chrome down to the canvas and a single exit
    /// button, which is the one FAB with no long-press action, so it exercises
    /// a different branch of FloatingActionButtonWidget than the column does.
    testWidgets('fullscreen-unobtrusive mode stays accessible', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(await buildApp());
      await pumpAccessibilityTestFrames(tester);

      await tester
          .ensureVisible(find.byKey(const ValueKey('viewerToolsButton')));
      await tester.tap(find.byKey(const ValueKey('viewerToolsButton')));
      await pumpAccessibilityTestFrames(tester);
      final fullscreen = find.byKey(const ValueKey('viewerFullscreenButton'));
      await tester.ensureVisible(fullscreen);
      await pumpAccessibilityTestFrames(tester);
      await tester.tap(fullscreen);
      await pumpAccessibilityTestFrames(tester);

      final root = semanticsRoot(tester);
      expect(operableControlNames(root), contains('Exit fullscreen view'));
      expect(findUnnamedControls(root).map((c) => '$c').toList(), isEmpty);
      expect(findStackedStops(root), isEmpty);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

      handle.dispose();
      await disposeAccessibilityTestWidget(tester);
    });

    // The three guidelines above run at the default 800x600 and 1.0x only. The
    // viewer is absent from test/layout's sweep entirely, so nothing checked it
    // at a phone size, in landscape, or above 1.0x until now.
    for (final scale in const [1.0, 1.3, 2.0, 3.0]) {
      for (final size in const [
        Size(360, 640),
        Size(320, 568),
        Size(640, 360),
        Size(568, 320),
      ]) {
        testWidgets('no overflow at ${scale}x on $size', (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = size;
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);

          await expectNoOverflow(
            () async {
              await tester.pumpWidget(await buildApp(textScale: scale));
              await pumpAccessibilityTestFrames(tester);
            },
            reason: '$scale x on $size',
          );
          await disposeAccessibilityTestWidget(tester);
        });
      }
    }

    testWidgets('Palette menu does not overflow at 3.0x on a small phone',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await expectNoOverflow(
        () async {
          await tester.pumpWidget(await buildApp(textScale: 3.0));
          await pumpAccessibilityTestFrames(tester);
          final palette = find.byKey(const ValueKey('viewerPaletteButton'));
          if (palette.evaluate().isEmpty) {
            await tester.tap(find.byKey(const ValueKey('viewerToolsButton')));
            await pumpAccessibilityTestFrames(tester);
            await tester.ensureVisible(palette);
            await pumpAccessibilityTestFrames(tester);
          }
          await tester.ensureVisible(palette);
          await pumpAccessibilityTestFrames(tester);
          await tester.longPress(palette);
          await pumpAccessibilityTestFrames(tester);
        },
        reason: 'Palette menu at 3.0x on Size(320, 568)',
      );
      final strip = find.byKey(const ValueKey('palettePickerScroll'));
      expect(strip.hitTestable(), findsOneWidget);
      expect(tester.widget<ListView>(strip).scrollDirection, Axis.horizontal);
      expect(find.byTooltip('Close').hitTestable(), findsOneWidget);
      await disposeAccessibilityTestWidget(tester);
    });

    for (final size in const [Size(360, 640), Size(640, 360)]) {
      testWidgets('meets guidelines at 2.0x on $size', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(await buildApp(textScale: 2.0));
        await pumpAccessibilityTestFrames(tester);

        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

        handle.dispose();
        await disposeAccessibilityTestWidget(tester);
      });
    }
  });
}
