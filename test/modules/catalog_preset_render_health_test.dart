import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:flutter_fractals/core/modules/fractal_module.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/features/renderer/diagnostics/render_audit_metrics.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Mandelbrot default view is nearly unchanged across the bailout range',
      () async {
    const side = 128;
    const size = ui.Size(side * 1.0, side * 1.0);
    final module = ModuleRegistry().byId('mandelbrot');
    final preset = module.defaultPreset;
    final program = await ui.FragmentProgram.fromAsset(module.shaderAsset);

    Future<ByteData> render(double bailout) async {
      final shader = program.fragmentShader();
      ui.Picture? picture;
      ui.Image? frame;
      try {
        module.setUniforms(
          shader,
          FractalRenderState(
            transparentBackground: false,
            params: {...preset.params, 'bailout': bailout},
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
        return (await frame.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      } finally {
        frame?.dispose();
        picture?.dispose();
        shader.dispose();
      }
    }

    final low = await render(2.0);
    final high = await render(8.0);
    var changed = 0;
    for (var pixel = 0; pixel < side * side; pixel++) {
      for (var channel = 0; channel < 4; channel++) {
        final offset = pixel * 4 + channel;
        if ((low.getUint8(offset) - high.getUint8(offset)).abs() > 8) {
          changed++;
          break;
        }
      }
    }
    debugPrint('Mandelbrot bailout: $changed of ${side * side} pixels differ');
    expect(changed / (side * side), lessThan(0.01));
  });

  // Each preset is an independent pixel-health assertion. Do not put seven
  // variable-cost runtime-effect rasterizations behind one shared deadline.
  for (final entry in {
    'amazing_box': 'amazing_box-compact',
    'apollonian_sphere_packing_3d':
        'apollonian_sphere_packing_3d-golden_bubbles',
    'buffalo': 'buffalo-relief-plains',
    'mandelbox': 'mandelbox-cathedral',
    'phoenix': 'phoenix-rising',
    'riemann_zeta': 'riemann_zeta-relief',
    'shape_modulus_julia': 'shape_modulus_julia-classic',
  }.entries) {
    test('audited alternate presets render visible structure: ${entry.value}',
        () async {
      final stage = Stopwatch()..start();
      void trace(String label) {
        debugPrint('[preset-audit] ${entry.value} $label: '
            '${stage.elapsedMicroseconds}us');
        stage.reset();
      }

      final module = ModuleRegistry().byId(entry.key);
      final preset =
          module.builtInPresets.singleWhere((p) => p.id == entry.value);
      final program = await ui.FragmentProgram.fromAsset(module.shaderAsset);
      trace('load');
      final shader = program.fragmentShader();
      ui.Picture? picture;
      ui.Image? frame;
      try {
        module.setUniforms(
            shader,
            FractalRenderState(
                transparentBackground: false,
                params: {...module.defaultPreset.params, ...preset.params},
                view: preset.view),
            const ui.Size(128, 128),
            0);
        final recorder = ui.PictureRecorder();
        ui.Canvas(recorder).drawRect(const ui.Rect.fromLTWH(0, 0, 128, 128),
            ui.Paint()..shader = shader);
        picture = recorder.endRecording();
        trace('draw');
        frame = await picture.toImage(128, 128);
        trace('raster');
        final bytes =
            (await frame.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        trace('readback');
        final image = img.Image.fromBytes(
            width: 128, height: 128, bytes: bytes.buffer, numChannels: 4);
        expect(RenderAuditMetrics.fromImage(image).verdict, 'pass',
            reason: entry.value);
      } finally {
        frame?.dispose();
        picture?.dispose();
        shader.dispose();
      }
    });
  }
}
