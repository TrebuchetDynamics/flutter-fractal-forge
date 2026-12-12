import 'dart:math';

import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/core/models/fractal_parameter.dart';
import 'package:flutter_fractals/core/models/fractal_view_state.dart';
import 'package:flutter_fractals/core/modules/fractal_module.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ModuleRegistry registry;
  late FractalController controller;
  setUp(() {
    registry = ModuleRegistry();
    controller = FractalController(registry);
    addTearDown(controller.dispose);
  });

  test(
    '50 seeded Julia randomizations vary the seed without changing quality',
    () {
      controller.selectModule(registry.byId('julia'), animate: false);
      controller.updateParam('iterations', 197);
      controller.updateParam('bailout', 7.5);
      final original = controller.params;
      final seeds = <(Object?, Object?)>{};
      for (var seed = 0; seed < 50; seed++) {
        controller.randomizeParams(animate: false, random: Random(seed));
        final params = controller.params;
        expect(
          params['iterations'],
          original['iterations'],
          reason: 'seed $seed',
        );
        expect(params['bailout'], original['bailout'], reason: 'seed $seed');
        seeds.add((params['juliaCReal'], params['juliaCImag']));
      }
      expect(seeds, hasLength(greaterThan(1)));
    },
  );

  test(
    'Mandelbrot switches built-in views without repeating or changing quality',
    () {
      final presets = registry.byId('mandelbrot').builtInPresets;
      controller.updateParam('colorScheme', 17);
      controller.updateParam('iterations', 197);
      controller.updateParam('bailout', 7.5);
      final originalParams = controller.params;
      final presetViews = presets.map((preset) => _camera(preset.view)).toSet();
      var previous = _camera(controller.view);
      for (var i = 0; i < 2; i++) {
        // Restart the same RNG so independent draws would choose the same view.
        // Include the default animated call used by Edit.
        controller.randomizeParams(animate: i != 0, random: Random(1));
        final next = _camera(controller.view);
        expect(presetViews, contains(next));
        expect(next, isNot(previous));
        expect(controller.params, originalParams);
        previous = next;
      }
    },
  );

  test('a default-only module with one preset keeps its edited state', () {
    final base = controller.module;
    final preset = base.defaultPreset.copyWith(
      moduleId: 'single_preset',
      params: {'rule': 'RL'},
    );
    controller.selectModule(
      FractalModule(
        id: preset.moduleId,
        displayName: (_) => 'Single preset',
        dimension: base.dimension,
        shaderAsset: base.shaderAsset,
        parameters: [
          FractalParameter(
            id: 'rule',
            label: (_) => 'Rule',
            type: FractalParamType.turnRule,
            min: 0,
            max: 0,
            step: 1,
            defaultValue: 'RL',
          ),
        ],
        defaultPreset: preset,
        builtInPresets: [preset],
        setUniforms: base.setUniforms,
      ),
      animate: false,
    );
    controller.updateParam('rule', 'RLL');
    controller.updateZoom(2);
    final before = controller.params;
    final camera = _camera(controller.view);
    expect(
      () => controller.randomizeParams(animate: false, random: Random(1)),
      returnsNormally,
    );
    expect(controller.params, before);
    expect(_camera(controller.view), camera);
  });
}

Object _camera(FractalViewState view) => (view.pan, view.zoom, view.rotation);
