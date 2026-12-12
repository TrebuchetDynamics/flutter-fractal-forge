import 'dart:ui' as ui;

import 'package:flutter_fractals/core/modules/escape_time_perturb_module.dart';
import 'package:flutter_fractals/core/modules/fractal_module.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/core/models/deep_point.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:vector_math/vector_math_64.dart' show Vector2;

/// Regression test for the core-Julia perturbation flat-render bug: with
/// dz never seeded, every pixel evaluated to the reference orbit and the
/// frame was one flat color. Run:
///   xvfb-run -a flutter test integration_test/rendering/perturb_julia_flat_render_test.dart -d linux
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('julia perturbation renders spatially varying output', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final julia = ModuleRegistry().byId('julia');
      final module = buildEscapeTimePerturbModule(julia);
      final program = await ui.FragmentProgram.fromAsset(module.shaderAsset);
      final shader = program.fragmentShader();
      addTearDown(shader.dispose);

      // Basilica Julia (c = -1), around the repelling fixed point
      // (1 - sqrt(5))/2: the neighbourhood must have varied escape counts.
      final state = FractalRenderState(
        view: julia.defaultPreset.view.copyWith(
          pan: Vector2.zero(),
          zoom: 1e8,
          deepAnchor: DeepPoint.parse(
            '-0.6180339887498948482045868343656381',
            '0',
            bits: 128,
          ),
        ),
        params: const {
          'iterations': 500,
          'juliaCReal': -1.0,
          'juliaCImag': 0.0,
        },
        transparentBackground: false,
      );
      await module.exactOrbitReady(state);
      module.setUniforms(shader, state, const ui.Size.square(256), 0);

      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(
        recorder,
        const ui.Rect.fromLTWH(0, 0, 256, 256),
      );
      canvas.drawRect(
        const ui.Rect.fromLTWH(0, 0, 256, 256),
        ui.Paint()..shader = shader,
      );
      final picture = recorder.endRecording();
      final image = picture.toImageSync(256, 256);
      picture.dispose();

      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      final px = data!.buffer.asUint8List();
      final distinct = <int>{};
      for (var i = 0; i < px.length; i += 4) {
        distinct.add((px[i] << 16) | (px[i + 1] << 8) | px[i + 2]);
      }
      image.dispose();

      expect(
        distinct.length,
        greaterThan(8),
        reason:
            'julia perturbation must not render a flat frame '
            '(got ${distinct.length} distinct colors)',
      );
    });
  });
}
