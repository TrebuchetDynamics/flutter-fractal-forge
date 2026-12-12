import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter/widgets.dart';
import 'package:flutter_fractals/core/models/deep_point.dart';
import 'package:flutter_fractals/core/modules/escape_time_perturb_module.dart';
import 'package:flutter_fractals/core/modules/fractal_module.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/core/services/export/export_service.dart';
import 'package:flutter_fractals/core/services/rendering/palette/palette_shader_adapter.dart';
import 'package:flutter_fractals/features/renderer/models/fractal_render_snapshot.dart';
import 'package:flutter_fractals/features/renderer/widgets/renderer/fractal_renderer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_fractals/core/services/rendering/palette/palette_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vector_math/vector_math_64.dart' show Vector2;

import '../helpers/deep_zoom_oracle.dart';
import '../helpers/fractal_controller_widget_harness.dart';
import 'shader_cache_recovery_gpu.dart' show pumpUntil;

const deepJuliaZoom = 1e20;

Future<void> expectDeepJuliaFrame(double zoom, {bool dendrite = false}) async {
  SharedPreferences.setMockInitialValues({});
  final palettes = await PaletteService.create();
  addTearDown(palettes.dispose);
  const size = 128;
  // Use enough iterations for the two views to escape after growing from
  // subpixel deltas, with a longer budget at the higher zoom. Long chaotic
  // tails at this slow Julia boundary diverge between float32 and binary64.
  final iterations = dendrite ? 500 : (zoom == deepJuliaZoom ? 840 : 1150);
  const bits = 256;
  final center = dendrite
      ? DeepPoint.parse('0', '0', bits: bits)
      // The repelling fixed point used by deep_zoom_oracle_test.dart.
      : DeepPoint.parse(
          '-0.52750311864353461078974640244491533756674594781170816033987519700320301109745138718922408418720970362853',
          '0.0759121783522878670718141948263480463664221948479780225397325934491868915030789599073183885536208357915215',
          bits: bits,
        );
  final (cr, ci) = dendrite ? (0.0, 1.0) : (-0.8, 0.156);
  final julia = ModuleRegistry().byId('julia');
  final module = buildEscapeTimePerturbModule(julia);
  final state = FractalRenderState(
    view: julia.defaultPreset.view.copyWith(
      deepAnchor: center,
      pan: Vector2.zero(),
      zoom: zoom,
    ),
    params: {
      'iterations': iterations,
      'juliaCReal': cr,
      'juliaCImag': ci,
      'bailout': 4.0,
    },
    transparentBackground: false,
  );
  final palette = PaletteShaderAdapter.instance.samplerPaletteTexture(0);
  final paletteData = (await palette.toByteData())!;
  final expected = renderDeepOracle(
    center: center,
    zoom: zoom,
    size: size,
    iterations: iterations,
    formula: DeepOracleFormula.julia,
    juliaC: DeepPoint.parse('$cr', '$ci', bits: bits),
    palette: DeepOraclePalette.texture(paletteData.buffer.asUint8List()),
  );
  final actual = await _draw(module, state, size);
  _expectOracleMatch(actual, expected, size, 'Julia c=$cr+$ci i at $zoom');
}

Future<void> expectDeepMandelbrotFrame(double zoom) async {
  const size = 128;
  const iterations = 300;
  final center = DeepPoint.parse('0', '1', bits: 256);
  final mandelbrot = ModuleRegistry().byId('mandelbrot');
  final module = buildEscapeTimePerturbModule(mandelbrot);
  final state = FractalRenderState(
    view: mandelbrot.defaultPreset.view.copyWith(
      deepAnchor: center,
      pan: Vector2.zero(),
      zoom: zoom,
    ),
    params: {'iterations': iterations, 'colorScheme': 0, 'bailout': 4.0},
    transparentBackground: false,
  );
  final expected = renderDeepOracle(
    center: center,
    zoom: zoom,
    size: size,
    iterations: iterations,
    formula: DeepOracleFormula.mandelbrot,
    // DF2's smooth palette has a coordinate-dependent phase. At c=i at
    // these depths the per-pixel correction is negligible.
    palette: DeepOraclePalette.scheme0(
      phase: 0.18 * math.sin(7) + 0.12 * math.cos(23),
    ),
  );
  final actual = await _draw(module, state, size);
  _expectOracleMatch(actual, expected, size, 'Mandelbrot c=i at $zoom');
}

Future<Uint8List> _draw(
  FractalModule module,
  FractalRenderState state,
  int size, {
  double time = 0,
}) async {
  if (module is EscapeTimePerturbModule) await module.exactOrbitReady(state);
  final program = await ui.FragmentProgram.fromAsset(module.shaderAsset);
  final shader = program.fragmentShader();
  addTearDown(shader.dispose);
  final resolution = ui.Size.square(size.toDouble());
  module.setUniforms(shader, state, resolution, time);
  final recorder = ui.PictureRecorder();
  ui.Canvas(
    recorder,
  ).drawRect(ui.Offset.zero & resolution, ui.Paint()..shader = shader);
  final picture = recorder.endRecording();
  addTearDown(picture.dispose);
  final image = await picture.toImage(size, size);
  addTearDown(image.dispose);
  return (await image.toByteData(
    format: ui.ImageByteFormat.rawRgba,
  ))!.buffer.asUint8List();
}

void _expectOracleMatch(
  Uint8List actual,
  Uint8List expected,
  int size,
  String label,
) {
  var matches = 0;
  final colors = <int>{};
  expect(actual, hasLength(expected.length));
  for (var i = 0; i < actual.length; i += 4) {
    colors.add((actual[i] << 16) | (actual[i + 1] << 8) | actual[i + 2]);
    if (Iterable<int>.generate(4).every(
      (channel) => (actual[i + channel] - expected[i + channel]).abs() <= 2,
    )) {
      matches++;
    }
  }
  final fraction = matches / (size * size);
  final receipt =
      '$label: '
      '$matches/${size * size} (${(fraction * 100).toStringAsFixed(2)}%)';
  debugPrint(receipt);
  expect(
    colors.length,
    greaterThan(8),
    reason: 'the GPU render must not be flat',
  );
  expect(fraction, greaterThanOrEqualTo(0.95), reason: receipt);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final (zoom, dendrite) in [
    (deepJuliaZoom, false),
    (1e29, false),
    (deepJuliaZoom, true),
  ]) {
    test('Julia oracle at $zoom (c=i: $dendrite)', () async {
      expect(const bool.fromEnvironment('FORCE_GPU_RENDER'), isTrue);
      await expectDeepJuliaFrame(zoom, dendrite: dendrite);
    });
  }

  for (final zoom in [1e15, 1e20, 1e29]) {
    test('Mandelbrot oracle at $zoom (c=i)', () async {
      expect(const bool.fromEnvironment('FORCE_GPU_RENDER'), isTrue);
      await expectDeepMandelbrotFrame(zoom);
    });
  }

  testWidgets('Mandelbrot viewer keeps color at the 1e10 shader switch', (
    tester,
  ) async {
    expect(const bool.fromEnvironment('FORCE_GPU_RENDER'), isTrue);
    final harness = FractalControllerWidgetHarness();
    final controller = harness.controller;
    final sink = FractalRenderSnapshotSink();
    const size = 32;
    const perturbationAsset =
        'shaders/escape_time_family/core/escape_time_perturb_gpu.frag';
    final module = harness.registry.byId('mandelbrot');
    controller.selectModule(module, animate: false);
    controller.updateParam('iterations', 160);
    controller.updateParam('bailout', 4.0);

    Future<List<int>> centerPixel(double zoom, String asset) async {
      controller.updateView(controller.view.copyWith(zoom: zoom));
      await pumpUntil(
        tester,
        () =>
            sink.snapshot?.module.shaderAsset == asset &&
            sink.snapshot?.state.view.zoom == zoom,
        '$asset at $zoom',
      );
      final frame = sink.snapshot!;
      final effective = frame.module;
      if (effective is EscapeTimePerturbModule) {
        // The canvas started the reference in the widget test zone; keep
        // pumping it instead of waiting for it from a paused fake clock.
        await pumpUntil(
          tester,
          () => effective.hasExactOrbit(frame.state),
          'an exact orbit at $zoom',
        );
      }
      final rgba = await tester.runAsync(
        () => _draw(frame.module, frame.state, size, time: frame.time),
      );
      const i = (size * (size ~/ 2) + size ~/ 2) * 4;
      return rgba!.sublist(i, i + 4);
    }

    try {
      await tester.pumpWidget(
        harness.wrapScaffold(
          Center(
            child: SizedBox.square(
              dimension: size.toDouble(),
              child: FractalRenderer(
                animationEnabled: false,
                showRendererIndicator: false,
                renderSnapshotSink: sink,
              ),
            ),
          ),
        ),
      );
      List<int>? exterior;
      for (final (x, y, scheme) in [
        (0.3, 0.7, 0),
        (0.3, 0.7, 50),
        (0.0, 0.0, 0),
        // Escapes at ~630 iterations: a budget jump would make the entire
        // viewport switch from the interior colour to an exterior colour.
        (-0.75, 0.005, 0),
      ]) {
        controller.updateParam('colorScheme', scheme);
        controller.updateView(controller.view.copyWith(pan: Vector2(x, y)));
        final df2 = await centerPixel(
          9.9e9,
          'shaders/legacy/precision/mandelbrot_df2.frag',
        );
        final perturbation = await centerPixel(1e10, perturbationAsset);
        expect(df2.last, 255);
        expect(df2.take(3).any((value) => value > 0), isTrue);
        if (scheme == 50) expect(df2, isNot(exterior));
        if (scheme == 0 && x == 0.3) exterior = df2;
        debugPrint(
          'Mandelbrot switch c=$x+$y i scheme $scheme: '
          '$df2 → $perturbation',
        );
        expect(perturbation, orderedEquals(df2.map((c) => closeTo(c, 1))));
        if (x == -0.75) {
          final deeper = await centerPixel(2e10, perturbationAsset);
          expect(
            deeper,
            isNot(orderedEquals(perturbation.map((c) => closeTo(c, 1)))),
            reason: 'late escape is visible as the iteration budget grows',
          );
        }
      }
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      harness.dispose();
    }
  }, variant: TargetPlatformVariant({TargetPlatform.linux}));

  testWidgets('viewer PNG export waits for the perturbation frame', (
    tester,
  ) async {
    final harness = FractalControllerWidgetHarness();
    final controller = harness.controller;
    final sink = FractalRenderSnapshotSink();
    final boundaryKey = GlobalKey();
    controller.selectModule(harness.registry.byId('julia'), animate: false);
    controller.updateParam('juliaCReal', 0.0);
    controller.updateParam('juliaCImag', 1.0);
    controller.updateView(
      controller.view.copyWith(pan: Vector2(0, 1), zoom: 1e11),
    );
    Future<Uint8List>? capture;
    Uint8List? png;
    Object? error;
    try {
      await tester.pumpWidget(
        harness.wrapScaffold(
          Center(
            child: SizedBox.square(
              dimension: 64,
              child: FractalRenderer(
                animationEnabled: false,
                showRendererIndicator: false,
                boundaryKey: boundaryKey,
                renderSnapshotSink: sink,
                onShaderFrame: () {
                  if (capture != null) return;
                  capture = const ExportService().capturePng(
                    boundaryKey,
                    pixelRatio: 1,
                  );
                  capture!.then<void>(
                    (bytes) {
                      png = bytes;
                    },
                    onError: (Object failure) {
                      error = failure;
                    },
                  );
                },
              ),
            ),
          ),
        ),
      );
      await pumpUntil(
        tester,
        () => png != null || error != null,
        'a completed PNG export',
      );
      expect(error, isNull);
      final snapshot = sink.snapshot!;
      final module = snapshot.module;
      expect(module, isA<EscapeTimePerturbModule>());
      expect(
        (module as EscapeTimePerturbModule).hasExactOrbit(snapshot.state),
        isTrue,
      );
      expect(png!.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      harness.dispose();
    }
  });
}
