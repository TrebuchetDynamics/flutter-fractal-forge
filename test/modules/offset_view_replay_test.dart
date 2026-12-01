import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/core/models/fractal_preset.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final (id, offset) in [
    ('zeta_newton', Vector2(0, 16)),
    ('bessel_zero_field', Vector2(10, 0)),
  ]) {
    test('$id restores legacy absolute and current local views', () async {
      final registry = ModuleRegistry();
      final controller = FractalController(registry);
      addTearDown(controller.dispose);
      final original = registry.byId(id).defaultPreset;
      final localPan = Vector2(1.25, -2.5);

      for (final storedPan in [offset + localPan, localPan]) {
        final stored = original.copyWith(
          view: original.view.copyWith(pan: storedPan, zoom: 1.25),
        );
        final preset = FractalPreset.fromJson(stored.toJson());
        expect(
          await controller.loadState(
            moduleId: id,
            params: preset.params,
            view: preset.view,
          ),
          isTrue,
        );
        expect(controller.view.pan, localPan, reason: 'snapshot replay');
        expect(controller.view.zoom, 1.25);

        controller.selectModule(registry.byId('mandelbrot'), animate: false);
        controller.selectModule(registry.byId(id), animate: false);
        await controller.applyPreset(preset);
        expect(controller.view.pan, localPan, reason: 'saved preset replay');
        expect(controller.view.zoom, 1.25);
      }
    });
  }
}
