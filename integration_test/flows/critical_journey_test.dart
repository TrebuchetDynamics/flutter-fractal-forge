import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_fractals/core/services/diagnostics/app_logger_service.dart';
import 'package:flutter_fractals/core/services/platform/accessibility_service.dart';
import 'package:flutter_fractals/core/services/platform/runtime_mode_service.dart';
import 'package:flutter_fractals/core/services/storage/history_store.dart';
import 'package:flutter_fractals/core/services/rendering/palette/palette_service.dart';
import 'package:flutter_fractals/core/services/storage/preset_store.dart';
import 'package:flutter_fractals/core/services/storage/renderer_settings_service.dart';
import 'package:flutter_fractals/features/export/export_options_sheet.dart';
import 'package:flutter_fractals/main.dart';

import '../helpers/ui_test_helpers.dart';

/// Critical User Journey integration test.
///
/// Exercises the most important end-to-end user flow:
///   App launch -> catalog screen -> tap fractal card -> viewer loads ->
///   verify controls -> hold Save -> verify export sheet -> go back.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('Critical User Journey', () {
    late PresetStore presetStore;
    late HistoryStore historyStore;
    late AccessibilityService accessibilityService;
    late RendererSettingsService rendererSettingsService;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final results = await Future.wait([
        PresetStore.create(),
        HistoryStore.create(),
        AccessibilityService.create(),
        RendererSettingsService.create(),
        PaletteService.create(),
      ]);
      presetStore = results[0] as PresetStore;
      historyStore = results[1] as HistoryStore;
      accessibilityService = results[2] as AccessibilityService;
      rendererSettingsService = results[3] as RendererSettingsService;
    });

    /// Pumps the full app and waits for initial frames to render.
    ///
    /// Uses bounded pumps instead of pumpAndSettle because shader/animation
    /// frames may never fully settle.
    Future<void> pumpApp(WidgetTester tester) async {
      await tester.pumpWidget(FlutterFractalsApp(
        presetStore: presetStore,
        historyStore: historyStore,
        accessibilityService: accessibilityService,
        rendererSettingsService: rendererSettingsService,
        locale: const Locale('en'),
      ));
      await pumpForAppBoot(tester);
    }

    testWidgets(
      'launch -> catalog -> tap Mandelbrot -> viewer controls -> export -> back',
      (WidgetTester tester) async {
        // ------------------------------------------------------------------
        // Step 1: App launches and catalog screen appears
        // ------------------------------------------------------------------
        await pumpApp(tester);

        // The catalog may sort/group entries dynamically, so assert the
        // screen surface first, then narrow to Mandelbrot via search.
        expect(
          catalogModuleCards(),
          findsWidgets,
          reason: 'Catalog screen must show fractal entries after launch',
        );

        // ------------------------------------------------------------------
        // Step 2: Verify catalog has fractal entries
        // ------------------------------------------------------------------
        expect(
          catalogModuleCards().evaluate().length,
          greaterThanOrEqualTo(4),
          reason: 'Catalog should show at least 4 fractal entries',
        );

        await enterCatalogSearch(
          tester,
          'Mandelbrot',
          settle: const Duration(milliseconds: 600),
        );

        final mandelbrotCard = catalogModuleCard('core.mandelbrot');
        // Search keeps catalog order, so with ~1.6k modules the core entry can
        // sit below the fold of the lazy grid; scroll it into existence first.
        await tester.scrollUntilVisible(
          mandelbrotCard,
          400,
          scrollable: find.byType(Scrollable).first,
          maxScrolls: 80,
        );
        expect(
          mandelbrotCard,
          findsOneWidget,
          reason: 'Mandelbrot fractal card must appear after filtering',
        );

        // ------------------------------------------------------------------
        // Step 3: Tap on Mandelbrot card to open viewer
        // ------------------------------------------------------------------
        // scrollUntilVisible can leave the card only partially on screen,
        // which makes tap() miss its center; bring it fully into view first.
        await tester.ensureVisible(mandelbrotCard);
        await tester.pump(const Duration(milliseconds: 200));
        await tester.tap(mandelbrotCard);
        drainKnownShaderExceptions(tester);

        // ------------------------------------------------------------------
        // Step 4: Verify viewer screen loaded
        // ------------------------------------------------------------------
        // Software-GL emulators compile shaders slowly, so poll for the
        // toolbar and (when rendering) the first frame with bounded pumps.
        final viewerFabColumn = find.byKey(const ValueKey('viewerFabColumn'));
        var viewerLoaded = false;
        LogEntry? firstFrame;
        for (var i = 0; i < 60; i++) {
          await tester.pump(const Duration(milliseconds: 500));
          drainKnownShaderExceptions(tester);
          if (viewerFabColumn.evaluate().isEmpty) continue;
          viewerLoaded = true;
          if (RuntimeModeService.useRendererPlaceholderSurface) break;

          for (final entry in AppLogger.instance.entries.reversed) {
            if (entry.category == 'perf' &&
                entry.message == 'gpu_first_frame' &&
                entry.data?['module'] == 'mandelbrot') {
              firstFrame = entry;
              break;
            }
          }
          if (firstFrame != null) break;
        }
        expect(
          viewerLoaded,
          isTrue,
          reason: 'Viewer must show its toolbar within 30s',
        );
        if (!RuntimeModeService.useRendererPlaceholderSurface) {
          expect(firstFrame, isNotNull,
              reason: 'Mandelbrot GPU first frame was not logged within 30s');
          expect(firstFrame!.data?['backend'], 'gpu');
        }

        // ------------------------------------------------------------------
        // Step 5: Verify viewer controls are present
        // ------------------------------------------------------------------
        // Primary Controls button
        expect(
          find.byKey(const Key('viewerControlsButton')),
          findsOneWidget,
          reason: 'Viewer Controls button must be present',
        );

        // Save exports on tap and opens sharing options on hold.
        expect(
          find.byKey(const Key('viewerSaveShareButton')),
          findsOneWidget,
          reason: 'Viewer Save button must be present',
        );

        // Random fractal remains a primary toolbar action.
        final randomFractal =
            find.byKey(const ValueKey('viewerRandomFractalFab'));
        expect(
          randomFractal,
          findsOneWidget,
          reason: 'Viewer random fractal FAB must be present',
        );

        expect(
            find.byKey(const ValueKey('viewerPaletteButton')), findsOneWidget);

        // ------------------------------------------------------------------
        // Step 6: Hold Save to open Save & share, then choose Export
        // ------------------------------------------------------------------
        await openSaveShareTools(tester);

        final exportAction =
            find.byKey(const ValueKey('viewerOpenExportAction'));
        expect(find.text('Export'), findsOneWidget);
        expect(
          exportAction,
          findsOneWidget,
          reason: 'Shared action menu must include the image export action',
        );
        await tester.ensureVisible(exportAction);
        await pumpForUiTransition(tester);
        await tester.tap(exportAction);
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(milliseconds: 500));

        // The ExportOptionsSheet should now be visible as a modal bottom sheet.
        expect(
          find.byType(ExportOptionsSheet),
          findsOneWidget,
          reason: 'Export options sheet must appear after tapping export',
        );

        // Verify the Save and Share action buttons are present inside the sheet.
        expect(
          find.byKey(const Key('exportSaveButton')),
          findsOneWidget,
          reason: 'Export save button must be present in export sheet',
        );
        expect(
          find.byKey(const Key('exportShareButton')),
          findsOneWidget,
          reason: 'Export share button must be present in export sheet',
        );

        // Dismiss the export sheet by tapping the scrim / pressing back.
        // Navigator.pop closes the modal bottom sheet.
        final navigatorState = Navigator.of(
          tester.element(find.byType(ExportOptionsSheet)),
        );
        navigatorState.pop();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 500));

        // Export sheet should be dismissed.
        expect(
          find.byType(ExportOptionsSheet),
          findsNothing,
          reason: 'Export sheet must be dismissed after pop',
        );

        // ------------------------------------------------------------------
        // Step 7: Go back to catalog
        // ------------------------------------------------------------------
        // The redesigned viewer relies on system back (Navigator.maybePop via
        // gesture); simulate the platform back request.
        await tester.binding.handlePopRoute();
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));

        // Confirm we are back on the catalog screen.
        expect(
          catalogModuleCards(),
          findsWidgets,
          reason: 'Must return to the catalog module list after pressing back',
        );
      },
    );
  });
}
