import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_fractals/core/modules/fractal_module.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart' show Vector2;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final registry = ModuleRegistry();

  for (final (id, function) in [
    ('durand_kerner', 'runDK'),
    ('ehrlich_aberth', 'runEA'),
  ]) {
    test('$function marks the divergence exit as non-converged', () async {
      final asset = registry.byId(id).shaderAsset;
      await ui.FragmentProgram.fromAsset(asset);
      final source = File(asset).readAsStringSync();
      final loop = source.substring(
          source.indexOf('vec3 $function('), source.indexOf('void main()'));
      expect(loop, isNot(contains('> 1024.0) { it = j;')));
      expect(loop, contains('> 1024.0) { it = target;'));
    });
  }

  test('Durand-Kerner draws divergence black without recoloring a root',
      () async {
    final module = registry.byId('durand_kerner');
    final preset = module.defaultPreset;
    final state = FractalRenderState(
      params: {...preset.params, 'degree': 4, 'trackRoot': 0, 'colorScheme': 0},
      view: preset.view.copyWith(pan: Vector2.zero(), zoom: 0.4),
      transparentBackground: false,
    );
    const size = 65;
    final bounds = ui.Offset.zero & ui.Size.square(size.toDouble());
    final program = await ui.FragmentProgram.fromAsset(module.shaderAsset);
    final shader = program.fragmentShader();
    addTearDown(shader.dispose);
    module.setUniforms(shader, state, bounds.size, 0);
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawRect(bounds, ui.Paint()..shader = shader);
    final picture = recorder.endRecording();
    addTearDown(picture.dispose);
    final image = await picture.toImage(size, size);
    addTearDown(image.dispose);
    final data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    final pixels =
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    List<int> pixel(int x, int y) {
      final offset = 4 * (y * size + x);
      return pixels.sublist(offset, offset + 4);
    }

    // At this pan and zoom the two pixel centers map to 0 and 1 on the real axis.
    expect(pixel(58, 32), [255, 87, 159, 255]); // Pre-fix root color.
    expect(pixel(32, 32), [0, 0, 0, 255]);
  });
}
