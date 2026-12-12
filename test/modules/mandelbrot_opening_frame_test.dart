import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/core/models/fractal_view_state.dart';
import 'package:flutter_fractals/core/modules/fractal_module.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/features/renderer/diagnostics/render_audit_metrics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

const _size = ui.Size.square(128);

Future<img.Image> _render(
  ui.FragmentProgram program,
  FractalModule module,
  FractalViewState view,
  int scheme, {
  bool transparent = false,
}) async {
  final shader = program.fragmentShader();
  ui.Picture? picture;
  ui.Image? frame;
  try {
    module.setUniforms(
      shader,
      FractalRenderState(
        transparentBackground: transparent,
        params: {...module.defaultPreset.params, 'colorScheme': scheme},
        view: view,
      ),
      _size,
      0,
    );
    final recorder = ui.PictureRecorder();
    ui.Canvas(
      recorder,
    ).drawRect(ui.Offset.zero & _size, ui.Paint()..shader = shader);
    picture = recorder.endRecording();
    frame = await picture.toImage(128, 128);
    final bytes = (await frame.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    return img.Image.fromBytes(
      width: 128,
      height: 128,
      bytes: bytes.buffer,
      bytesOffset: bytes.offsetInBytes,
      numChannels: 4,
    );
  } finally {
    frame?.dispose();
    picture?.dispose();
    shader.dispose();
  }
}

double _linear(num channel) {
  final s = channel / 255;
  return s <= 0.04045
      ? s / 12.92
      : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Mandelbrot opens with the calmest qualifying palette', () async {
    final module = ModuleRegistry().byId('mandelbrot');
    final view = fitPlaneBounds(
      FractalController.wholeShapeBoundsFor(module.id)!,
      _size,
    );
    final program = await ui.FragmentProgram.fromAsset(module.shaderAsset);
    // Use shader alpha as the membership mask: black can also be a palette
    // color outside the set. The actual audit frames are opaque.
    final mask = await _render(program, module, view, 1, transparent: true);
    final candidates = <({int scheme, double loud})>[];
    for (final scheme in [1, 19, 41, 5]) {
      final frame = await _render(program, module, view, scheme);
      final exterior = <double>[];
      var loud = 0;
      for (final pixel in frame) {
        expect(pixel.a, 255);
        if (mask.getPixel(pixel.x, pixel.y).a == 0) {
          expect(pixel.r + pixel.g + pixel.b, 0);
          continue;
        }
        final max = math.max(pixel.r, math.max(pixel.g, pixel.b));
        final min = math.min(pixel.r, math.min(pixel.g, pixel.b));
        if (max / 255 > 0.8 && (max - min) / max > 0.8) loud++;
        exterior.add(
          0.2126 * _linear(pixel.r) +
              0.7152 * _linear(pixel.g) +
              0.0722 * _linear(pixel.b),
        );
      }
      expect(exterior.length, inExclusiveRange(0, 128 * 128));
      exterior.sort();
      final n = exterior.length;
      // Order exterior colors by relative luminance for the WCAG contrast.
      final medianLuminance = (exterior[(n - 1) ~/ 2] + exterior[n ~/ 2]) / 2;
      final contrast = (medianLuminance + 0.05) / 0.05;
      final ratio = RenderAuditMetrics.fromImage(frame).dominantColorRatio;
      final loudShare = loud / n;
      // ignore: avoid_print
      print(
        'Scheme $scheme: exterior=$n loud=$loudShare dominant=$ratio contrast=$contrast',
      );
      if (scheme != 1 && loudShare < 0.25 && ratio < 0.90 && contrast >= 3) {
        candidates.add((scheme: scheme, loud: loudShare));
      }
    }
    expect(
      candidates,
      isNotEmpty,
      reason:
          'No eligible palette clears all three opening-frame thresholds; keep scheme 1 and report the measurements.',
    );
    candidates.sort(
      (a, b) => a.loud == b.loud
          ? a.scheme.compareTo(b.scheme)
          : a.loud.compareTo(b.loud),
    );
    expect(module.defaultPreset.params['colorScheme'], candidates.first.scheme);
  });
}
