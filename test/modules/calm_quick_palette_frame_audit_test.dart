import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

// Existing locked test dependency.
// ignore: depend_on_referenced_packages
import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/painting.dart';
import 'package:flutter_fractals/core/modules/fractal_module.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/features/viewer/calm_quick_palettes.dart';
import 'package:flutter_test/flutter_test.dart';

const _side = 128;
const _size = ui.Size.square(_side * 1.0);
const _samples = 512;
// All ten candidates from #577, including any that the audit excludes.
const _issueCandidates = [3, 5, 7, 18, 19, 31, 32, 33, 34, 41];

// Port of palette(t, scheme) in mandel_step_smooth.frag. This measures the
// raw cosine output, before the renderer's sRGB transfer and view sampling.
List<double> _cosinePalette(double t, int scheme) {
  const phases = [
    [0.0, 0.4, 0.7],
    [0.5, 0.3, 0.0],
    [0.0, 0.33, 0.67],
    [0.0, 0.0, 0.0],
  ];
  if (scheme < phases.length) {
    return [
      for (final d in phases[scheme]) 0.5 + 0.5 * math.cos(6.28318 * (t + d)),
    ];
  }
  return List.generate(3, (i) {
    final a = 0.55 + 0.15 * math.sin((i + 1) * (0.37 * scheme + 0.1));
    final b =
        0.45 + 0.25 * math.cos([1.7, 2.3, 2.9][i] * (0.29 * scheme + 0.2));
    final c = 1.0 + 0.80 * math.sin([0.8, 1.3, 1.7][i] * (0.11 * scheme + 0.3));
    final phase =
        math.sin([12.9898, 78.233, 37.719][i] * (scheme + 0.5)) * 43758.5453;
    final d = phase - phase.floor();
    return (a + b * math.cos(6.28318 * (c * t + d))).clamp(0.0, 1.0);
  });
}

({double loudShare, int hueBins}) _measurePalette(int scheme) {
  var loud = 0;
  final bins = List.filled(12, 0);
  for (var sample = 0; sample < _samples; sample++) {
    final [r, g, b] = _cosinePalette(sample / _samples, scheme);
    final value = math.max(r, math.max(g, b));
    final delta = value - math.min(r, math.min(g, b));
    if (delta == 0) continue; // Achromatic samples have no hue.
    if (delta / value > 0.8 && value > 0.8) loud++;
    final sector = value == r
        ? (g - b) / delta
        : value == g
        ? 2 + (b - r) / delta
        : 4 + (r - g) / delta;
    bins[((sector % 6) * 2).floor() % 12]++;
  }
  return (
    loudShare: loud / _samples,
    hueBins: bins.where((count) => count / _samples > 0.03).length,
  );
}

Future<ByteData> _openingFrame(
  FractalModule module,
  ui.FragmentProgram program,
  int scheme,
) async {
  final preset = module.defaultPreset;
  final shader = program.fragmentShader();
  ui.Picture? picture;
  ui.Image? frame;
  try {
    module.setUniforms(
      shader,
      FractalRenderState(
        transparentBackground: false,
        params: {...preset.params, 'colorScheme': scheme},
        view: preset.view,
      ),
      _size,
      0,
    );
    final recorder = ui.PictureRecorder();
    ui.Canvas(
      recorder,
    ).drawRect(ui.Offset.zero & _size, ui.Paint()..shader = shader);
    picture = recorder.endRecording();
    frame = await picture.toImage(_side, _side);
    return (await frame.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  } finally {
    frame?.dispose();
    picture?.dispose();
    shader.dispose();
  }
}

double _loudShare(ByteData rgba) {
  var loud = 0;
  for (var i = 0; i < rgba.lengthInBytes; i += 4) {
    final hsv = HSVColor.fromColor(
      ui.Color.fromARGB(
        rgba.getUint8(i + 3),
        rgba.getUint8(i),
        rgba.getUint8(i + 1),
        rgba.getUint8(i + 2),
      ),
    );
    if (hsv.saturation > 0.8 && hsv.value > 0.8) loud++;
  }
  return loud / (_side * _side);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'verified shaders still use the cosine formula ported by this audit',
    () {
      final paletteFunction = RegExp(
        r'vec3\s+palette\s*\([^)]*\)\s*\{.*?^\}',
        multiLine: true,
        dotAll: true,
      );
      for (final path in [
        ...calmQuickPaletteShaderAssets,
        // The viewer also keeps calm picks on Mandelbrot's double-float path.
        'shaders/legacy/precision/mandelbrot_df2.frag',
      ]) {
        final shader = File(path).readAsStringSync();
        final palette = paletteFunction.stringMatch(shader);
        expect(palette, isNotNull, reason: '$path no longer defines palette()');
        final normalized = palette!.replaceAll(RegExp(r'\s+|//[^\n]*'), '');
        expect(
          sha256.convert(utf8.encode(normalized)).toString(),
          '8a67d9d86a5a3f4231c524742a8b1eeffe2ddfe2eafe796caadff1b04f0a020e',
          reason:
              '$path palette() changed; recheck eligibility, the Dart port '
              'and calmness before updating the digest.',
        );
      }
    },
  );

  test('quick palettes are calm across the cosine palette function', () {
    final measures = List.generate(50, _measurePalette);
    expect(calmQuickPaletteIndices.toSet().length, greaterThanOrEqualTo(5));
    expect(measures[3].hueBins, 0, reason: 'grayscale has no hue');
    expect(measures[1].hueBins, 12, reason: 'the default is a loud control');
    expect(measures[1].loudShare, greaterThan(0.5));
    for (final scheme in calmQuickPaletteIndices) {
      expect(scheme, inInclusiveRange(0, 49), reason: 'relief is not eligible');
      final measure = measures[scheme];
      expect(
        measure.loudShare,
        lessThanOrEqualTo(0.10),
        reason: 'scheme $scheme',
      );
      expect(measure.hueBins, lessThanOrEqualTo(6), reason: 'scheme $scheme');
    }
  });

  test('measures loud pixels in Mandelbrot opening frames', () async {
    final module = ModuleRegistry().byId('mandelbrot');
    final program = await ui.FragmentProgram.fromAsset(module.shaderAsset);
    final openingDefault = await _openingFrame(module, program, 1);
    expect(
      _loudShare(openingDefault),
      greaterThan(0),
      reason: 'The default must contain loud pixels to rule out blank readback.',
    );
    final eligible = <int>[];
    for (final scheme in _issueCandidates) {
      final rgba = await _openingFrame(module, program, scheme);
      expect(rgba.lengthInBytes, _side * _side * 4);
      final loudShare = _loudShare(rgba);
      final measure = _measurePalette(scheme);
      print(
        'Scheme $scheme: ${(loudShare * 100).toStringAsFixed(4)}% loud '
        'frame pixels; ${measure.hueBins} raw hue bins',
      );
      if (loudShare < 0.25 &&
          measure.loudShare <= 0.10 &&
          measure.hueBins <= 6) {
        eligible.add(scheme);
      }
    }
    expect(
      eligible,
      hasLength(greaterThanOrEqualTo(5)),
      reason: 'If fewer than five pass both rules, stop and report on #577.',
    );
    expect(
      calmQuickPaletteIndices,
      eligible,
      reason: 'Match the audited list of candidates passing both rules.',
    );
  });
}
