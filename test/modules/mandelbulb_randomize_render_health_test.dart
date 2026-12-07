import 'dart:convert';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/core/modules/fractal_module.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/features/renderer/diagnostics/render_audit_metrics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Mandelbulb randomization keeps visible and varied frames', () async {
    const side = 128;
    const size = ui.Size(side * 1.0, side * 1.0);
    final registry = ModuleRegistry();
    final module = registry.byId('mandelbulb');
    final preset = module.defaultPreset;
    final controller = FractalController(registry);
    addTearDown(controller.dispose);
    controller.selectModule(module, animate: false);
    final program = await ui.FragmentProgram.fromAsset(module.shaderAsset);
    final frames = <String>{};
    final ratios = <double>[];
    final unhealthy = <String>[];

    for (var seed = 0; seed < 20; seed++) {
      await controller.applyPreset(preset);
      controller.randomizeParams(animate: false, random: Random(seed));
      final params = controller.params;
      final shader = program.fragmentShader();
      ui.Picture? picture;
      ui.Image? frame;
      try {
        module.setUniforms(
          shader,
          FractalRenderState(
            transparentBackground: false,
            params: params,
            view: preset.view,
          ),
          size,
          0,
        );
        final recorder = ui.PictureRecorder();
        ui.Canvas(recorder).drawRect(
          ui.Offset.zero & size,
          ui.Paint()..shader = shader,
        );
        picture = recorder.endRecording();
        frame = await picture.toImage(side, side);
        final bytes =
            (await frame.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        final rgba =
            bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);
        frames.add(base64Encode(rgba));
        final image = img.Image.fromBytes(
          width: side,
          height: side,
          bytes: rgba.buffer,
          bytesOffset: rgba.offsetInBytes,
          numChannels: 4,
        );
        final ratio = RenderAuditMetrics.fromImage(image).dominantColorRatio;
        ratios.add(ratio);
        if (ratio > 0.60) {
          unhealthy
              .add('seed $seed: dominantColorRatio=$ratio, params=$params');
        }
      } finally {
        frame?.dispose();
        picture?.dispose();
        shader.dispose();
      }
    }

    print('Mandelbulb dominantColorRatio: '
        '${ratios.reduce(min)}–${ratios.reduce(max)}; '
        '${frames.length} distinct frames');
    expect(unhealthy, isEmpty, reason: unhealthy.join('\n'));
    expect(frames.length, greaterThanOrEqualTo(10));
  });
}
