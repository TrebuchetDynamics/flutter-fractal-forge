import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/core/modules/fractal_module.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/features/looper/looper_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const id = 'quaternion_julia_3d';

  test(
    '4D Slice binds the named uniform and changes the rendered section',
    () async {
      final module = ModuleRegistry().byId(id);
      final program = await ui.FragmentProgram.fromAsset(module.shaderAsset);
      const size = ui.Size(160, 160);

      Future<Uint8List> render(double? w, {double? namedUniform}) async {
        final shader = program.fragmentShader();
        final params = {...module.defaultPreset.params}..remove('sliceW');
        if (w != null) params['sliceW'] = w;
        module.setUniforms(
          shader,
          FractalRenderState(
            params: params,
            view: module.defaultPreset.view,
            transparentBackground: false,
          ),
          size,
          0,
        );
        if (namedUniform != null)
          shader.getUniformFloat('uSliceW').set(namedUniform);
        final recorder = ui.PictureRecorder();
        ui.Canvas(
          recorder,
        ).drawRect(ui.Offset.zero & size, ui.Paint()..shader = shader);
        final picture = recorder.endRecording();
        final image = await picture.toImage(160, 160);
        final bytes = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!.buffer.asUint8List();
        image.dispose();
        picture.dispose();
        shader.dispose();
        return bytes;
      }

      final zero = await render(0);
      final half = await render(0.5);
      expect(
        await render(null),
        zero,
        reason: 'Old presets use the zero slice',
      );
      expect(
        await render(null, namedUniform: 0.5),
        half,
        reason:
            'Controller slice must reach the same uniform as a direct named write',
      );
      var difference = 0;
      for (var i = 0; i < zero.length; i += 4) {
        for (var channel = 0; channel < 3; channel++) {
          difference += (zero[i + channel] - half[i + channel]).abs();
        }
      }
      expect(
        difference / (160 * 160 * 3),
        greaterThan(2),
        reason: 'Mean absolute RGB difference must exceed 2/255 per channel',
      );
    },
  );

  test('looper accepts slice-only keyframes and sweeps between them', () {
    final registry = ModuleRegistry();
    final controller = FractalController(registry)
      ..selectModule(registry.byId(id), animate: false);
    final looper = LooperController(controller: controller);
    addTearDown(controller.dispose);
    addTearDown(looper.dispose);
    looper.setAFromCurrent();
    looper.setBFromCurrent();
    expect(looper.hasIdenticalKeyframes, isTrue);
    controller.updateParam('sliceW', 1.0);
    looper.setBFromCurrent();
    looper.setDuration(const Duration(seconds: 15));
    expect(looper.hasIdenticalKeyframes, isFalse);
    expect(looper.plan!.stateAtPhase(0).params['sliceW'], 0);
    expect(looper.plan!.stateAtPhase(0.25).params['sliceW'], 0.5);
    expect(looper.plan!.stateAtPhase(0.5).params['sliceW'], 1);
    expect(looper.plan!.stateAtPhase(0.75).params['sliceW'], 0.5);
    expect(looper.plan!.duration, const Duration(seconds: 15));
  });
}
