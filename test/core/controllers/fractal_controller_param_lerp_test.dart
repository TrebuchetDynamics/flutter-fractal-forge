import 'dart:math';

import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('randomization keeps the chosen Mandelbulb variant and palette',
      (tester) async {
    final registry = ModuleRegistry();
    final controller = FractalController(registry);
    addTearDown(controller.dispose);
    controller.selectModule(registry.byId('mandelbulb'), animate: false);
    controller.updateParam('fractalType', 1);
    controller.updateParam('colorScheme', 2);

    // Seed 0 would pick Mandelbulb instead of the manually selected Mandelbox.
    controller.randomizeParams(random: Random(0));
    await tester.pump(const Duration(milliseconds: 700));

    expect(controller.params['fractalType'], 1);
    expect(controller.params['colorScheme'], 2);

    // The same parameter ID is still randomized without the declaration.
    controller.selectModule(registry.byId('mandelbox_shape_inversion'),
        animate: false);
    final originalVariant = controller.params['fractalType'];
    controller.randomizeParams(animate: false, random: Random(0));
    expect(controller.params['fractalType'], isNot(originalVariant));
  });

  // testWidgets runs Timer.periodic on the fake clock driven by pump.
  testWidgets(
    'zooming during the randomize animation keeps the iteration increase',
    (tester) async {
      final registry = ModuleRegistry();
      final controller = FractalController(registry);
      addTearDown(controller.dispose);
      controller.selectModule(registry.byId('julia'), animate: false);

      // The running seed animation must not overwrite the new quality budget.
      controller.randomizeParams(random: Random(4));
      await tester.pump(const Duration(milliseconds: 100));

      final before = controller.params['iterations']! as num;
      controller.updateView(
        controller.view.copyWith(zoom: controller.view.zoom * 1e6),
        adaptIterationsForZoom: true,
      );
      final increased = controller.params['iterations']! as num;
      expect(
        increased,
        greaterThan(before),
        reason: 'the deep zoom must trigger an adaptive increase',
      );

      await tester.pump(const Duration(milliseconds: 16));
      expect(controller.params['iterations'], increased);

      await tester.pump(const Duration(milliseconds: 700));
      expect(controller.params['iterations'], increased);
    },
  );
}
