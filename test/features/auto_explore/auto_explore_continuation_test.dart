import 'package:flutter/material.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/core/services/platform/accessibility_service.dart';
import 'package:flutter_fractals/core/services/storage/renderer_settings_service.dart';
import 'package:flutter_fractals/features/auto_explore/auto_explore_service.dart';
import 'package:flutter_fractals/features/catalog/data/catalog_repository.dart';
import 'package:flutter_fractals/features/viewer/fractal_viewer_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/viewer_test_app.dart';

void main() {
  for (final scenario in [
    'off',
    'fade',
    'reduced motion',
    'number wall',
    'pause',
    'stop',
    'gesture'
  ]) {
    testWidgets('continuous exploration: $scenario', (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final accessibility = AccessibilityService(prefs);
      final settings = RendererSettingsService(prefs);
      final registry = ModuleRegistry();
      final initialModule = registry.byId('mandelbulb');
      final controller = FractalController(registry)
        ..selectModule(initialModule, animate: false);
      addTearDown(accessibility.dispose);
      addTearDown(settings.dispose);
      addTearDown(controller.dispose);
      await accessibility.setReducedMotion(scenario == 'reduced motion');
      await settings.setAutoExploreContinueToNext(
          scenario != 'off' && scenario != 'fade');

      await tester.pumpWidget(await viewerTestApp(
        home: const FractalViewerScreen(),
        controller: controller,
        accessibility: accessibility,
        rendererSettings: settings,
      ));
      await tester.pumpAndSettle();

      // Select a category through the same menu used by the Random button.
      final categories =
          CatalogRepository.fromFamilies(coreModules: registry.modules);
      final categoryById = {
        for (final entry in categories.entries) entry.module.id: entry.category
      };
      final numberWall = scenario == 'number wall';
      final category =
          categoryById[numberWall ? 'number_wall' : initialModule.id]!;
      if (scenario == 'fade' || scenario == 'reduced motion' || numberWall) {
        await tester
            .longPress(find.byKey(const ValueKey('viewerRandomFractalFab')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('randomOption_categories')));
        await tester.pumpAndSettle();
        final keys = tester
            .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
            .map((tile) => tile.key!)
            .toList();
        for (final key in keys) {
          if (key == ValueKey('randomCategory:$category')) continue;
          await tester.ensureVisible(find.byKey(key));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(key));
          await tester.pumpAndSettle();
        }
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }

      await tester.tap(find.byKey(const Key('viewerToolsButton')));
      await tester.pumpAndSettle();
      final play = find.byKey(const Key('viewerAutoExploreButton'));
      final service = tester.element(play).read<AutoExploreService?>()!;
      await tester.ensureVisible(play);
      await tester.tap(play);
      await tester.pumpAndSettle();
      expect(service.isExploring, isTrue);
      if (scenario == 'fade') {
        // Leave default playback running past the fallback deadline, then
        // opt in through the real sheet without restarting the run.
        await tester.pump(const Duration(minutes: 3));
        expect(controller.module, same(initialModule));
        await tester.tap(find.byKey(const Key('viewerToolsButton')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(play);
        await tester.longPress(play);
        await tester.pumpAndSettle();
        final setting = find.text('Continue to next fractal');
        await tester.ensureVisible(setting);
        await tester.tap(setting);
        await tester.pumpAndSettle();
        expect(settings.autoExploreContinueToNext, isTrue);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(service.isExploring, isTrue);
        expect(service.isPaused, isFalse);
      }
      final fade = tester
          .widget<FadeTransition>(find.byKey(const Key('autoExploreFade')))
          .opacity;
      final opacityChanges = <double>[];
      fade.addListener(() => opacityChanges.add(fade.value));

      // Exercise the actual service subscription by letting its fallback fire
      // before the wall-clock zoom legs can finish.
      await tester.pump(const Duration(minutes: 3));
      if (scenario == 'off') {
        expect(controller.module, same(initialModule));
        expect(opacityChanges, isEmpty);
      } else if (scenario == 'reduced motion') {
        expect(controller.module, isNot(same(initialModule)));
        expect(opacityChanges, isEmpty);
      } else {
        await tester.pump(const Duration(milliseconds: 200));
        expect(controller.module, same(initialModule));
        expect(fade.value, closeTo(0.5, 0.01));
        switch (scenario) {
          case 'pause':
            service.pause();
          case 'stop':
            service.stop();
          case 'gesture':
            await tester.tapAt(const Offset(400, 300)); // Reveal only.
            await tester.pump();
            final gesture = await tester.startGesture(const Offset(400, 300));
            await gesture.moveBy(const Offset(40, 0));
            expect(service.pausedByUserCorrection, isTrue);
            await gesture.up();
        }
        await tester.pump(const Duration(milliseconds: 200));
        expect(fade.value, 1);
        await tester.pump(const Duration(milliseconds: 1));
        if (numberWall) {
          // The exact grid is built in bounded chunks while the viewer is dark.
          for (var i = 0; i < 100 && controller.numberWallPending; i++) {
            expect(fade.value, 1);
            await tester.pump(const Duration(milliseconds: 1));
          }
        }
        await tester.pump(); // Start the reverse ticker.
        expect(
            controller.module,
            scenario == 'fade' || numberWall
                ? isNot(same(initialModule))
                : same(initialModule));
        await tester.pump(const Duration(milliseconds: 200));
        expect(fade.value, closeTo(0.5, 0.01));
        await tester.pump(const Duration(milliseconds: 200));
        expect(fade.value, 0);
      }
      if (scenario == 'fade' || scenario == 'reduced motion' || numberWall) {
        expect(categoryById[controller.module.id], category);
        expect(service.isExploring, isTrue);
        expect(service.isPaused, isFalse);
      }
      if (scenario == 'reduced motion') {
        final nextModule = controller.module;
        await tester.pump(const Duration(minutes: 3));
        expect(controller.module, isNot(same(nextModule)));
        expect(categoryById[controller.module.id], category);
        expect(opacityChanges, isEmpty);
      }
      if (numberWall) {
        expect(controller.module.id, 'number_wall');
        expect(controller.numberWallGrid, isNotNull);
        // This category has only one module. Do not pick it again or bypass
        // the user's filter once it is already open.
        opacityChanges.clear();
        await tester.pump(const Duration(minutes: 3));
        expect(controller.module.id, 'number_wall');
        expect(opacityChanges, everyElement(0.0));

        // Special modules still need an accessible resume affordance when a
        // continuous run lands on them and the user pauses.
        final stop = find.byKey(const Key('viewerAutoExploreStopButton'));
        await tester.tapAt(tester.getCenter(stop)); // Reveal only.
        await tester.pumpAndSettle();
        await tester.tap(stop);
        await tester.pumpAndSettle();
        expect(service.isPaused, isTrue);
        await tester.tap(find.byKey(const Key('viewerToolsButton')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(play);
        await tester.tap(play);
        await tester.pumpAndSettle();
        expect(service.isPaused, isFalse);
      }
      service.stop();
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
