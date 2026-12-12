import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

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
const deepFrameSize = 128;
const _bits = 256;

// These off-axis parameters land the critical orbit on a repelling fixed
// point (Z6, Z3 and Z5, respectively). Keep the decimal strings: binary64
// centre coordinates would miss the structures at these zoom levels.
final deepBurningShipCenter = DeepPoint.parse(
  '0.6716934933489540604199445907990651195844246888919515863869447514084736962394593004141',
  '-0.9045312000506884715516903599308937389253366559101426730760744212141747493902584211635',
  bits: _bits,
);
final _buffaloCenter = DeepPoint.parse(
  '-1.862803966286588861580567403410708490275552301334465071055770417586203336238767280999',
  '0.09923353901189049229978999909666672990813209336946403938454961301875475486958323005201',
  bits: _bits,
);
final _celticCenter = DeepPoint.parse(
  '-0.6836793679873203656391369448597650384994842038339887736541200338616497135873090863068',
  '1.513658688657060247238820610664909600485220623592921490336603986916747705200312632993',
  bits: _bits,
);

Future<void> expectDeepJuliaFrame(double zoom, {bool dendrite = false}) async {
  // Use enough iterations for the two views to escape after growing from
  // subpixel deltas, with a longer budget at the higher zoom. Long chaotic
  // tails at this slow Julia boundary diverge between float32 and binary64.
  final iterations = dendrite ? 500 : (zoom == deepJuliaZoom ? 840 : 1150);
  final center = dendrite
      ? DeepPoint.parse('0', '0', bits: _bits)
      // The repelling fixed point used by deep_zoom_oracle_test.dart.
      : DeepPoint.parse(
          '-0.52750311864353461078974640244491533756674594781170816033987519700320301109745138718922408418720970362853',
          '0.0759121783522878670718141948263480463664221948479780225397325934491868915030789599073183885536208357915215',
          bits: _bits,
        );
  final (cr, ci) = dendrite ? (0.0, 1.0) : (-0.8, 0.156);
  await _expectDirectFrame(
    'julia',
    center,
    zoom,
    DeepOracleFormula.julia,
    iterations: iterations,
    juliaConstant: (cr, ci),
  );
}

Future<void> expectDeepBurningShipFrame(double zoom) => _expectDirectFrame(
  'burning_ship',
  deepBurningShipCenter,
  zoom,
  DeepOracleFormula.burningShip,
  iterations: 256,
);

Future<void> _expectDirectFrame(
  String id,
  DeepPoint center,
  double zoom,
  DeepOracleFormula formula, {
  required int iterations,
  (double, double)? juliaConstant,
}) async {
  SharedPreferences.setMockInitialValues({});
  final palettes = await PaletteService.create();
  addTearDown(palettes.dispose);
  final standard = ModuleRegistry().byId(id);
  final module = buildEscapeTimePerturbModule(standard);
  final state = FractalRenderState(
    view: standard.defaultPreset.view.copyWith(
      deepAnchor: center,
      pan: Vector2.zero(),
      zoom: zoom,
    ),
    params: {
      'iterations': iterations,
      if (id == 'burning_ship') 'power': 2.0,
      if (juliaConstant case (final cr, final ci)) ...{
        'juliaCReal': cr,
        'juliaCImag': ci,
      },
      'bailout': 4.0,
    },
    transparentBackground: false,
  );
  final program = await ui.FragmentProgram.fromAsset(module.shaderAsset);
  final shader = program.fragmentShader();
  addTearDown(shader.dispose);
  const resolution = ui.Size.square(deepFrameSize * 1.0);
  await module.exactOrbitReady(state);
  module.setUniforms(shader, state, resolution, 0);
  final juliaC = switch (juliaConstant) {
    (final cr, final ci) => DeepPoint.parse('$cr', '$ci', bits: _bits),
    null => null,
  };
  final recorder = ui.PictureRecorder();
  ui.Canvas(
    recorder,
  ).drawRect(ui.Offset.zero & resolution, ui.Paint()..shader = shader);
  final picture = recorder.endRecording();
  addTearDown(picture.dispose);
  final image = await picture.toImage(deepFrameSize, deepFrameSize);
  addTearDown(image.dispose);
  await expectDeepFrameMatches(
    image,
    center: center,
    zoom: zoom,
    iterations: iterations,
    formula: formula,
    juliaC: juliaC,
  );
}

/// Compare a 128px rendered frame with the high-precision host oracle.
Future<void> expectDeepFrameMatches(
  ui.Image image, {
  required DeepPoint center,
  required double zoom,
  required int iterations,
  required DeepOracleFormula formula,
  DeepPoint? juliaC,
  double colorScheme = 0,
  int colorCount = 64,
}) async {
  const size = deepFrameSize;
  expect(image.width, size);
  expect(image.height, size);
  final palette = PaletteShaderAdapter.instance.samplerPaletteTexture(
    colorScheme,
    colorCount: colorCount,
  );
  final paletteData = (await palette.toByteData())!;
  final expected = renderDeepOracle(
    center: center,
    zoom: zoom,
    size: size,
    iterations: iterations,
    formula: formula,
    juliaC: juliaC,
    palette: DeepOraclePalette.texture(paletteData.buffer.asUint8List()),
  );
  final actual = (await image.toByteData())!.buffer.asUint8List();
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
  final columns = <String>{};
  final column = Uint8List(size * 4);
  for (var x = 0; x < size; x++) {
    for (var y = 0; y < size; y++) {
      column.setRange(y * 4, y * 4 + 4, expected, (y * size + x) * 4);
    }
    columns.add(base64Encode(column));
  }
  final receipt =
      '${formula.name} at $zoom: '
      '$matches/${size * size} (${(fraction * 100).toStringAsFixed(2)}%), '
      '${columns.length} distinct oracle columns';
  debugPrint(receipt);
  if (juliaC == null) {
    expect(columns.length, greaterThanOrEqualTo(32), reason: receipt);
  }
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
    test('Burning Ship oracle at $zoom', () async {
      expect(const bool.fromEnvironment('FORCE_GPU_RENDER'), isTrue);
      await expectDeepBurningShipFrame(zoom);
    });
  }
  for (final (id, center, formula) in [
    ('buffalo', _buffaloCenter, DeepOracleFormula.buffalo),
    ('celtic', _celticCenter, DeepOracleFormula.celtic),
  ]) {
    test('$id oracle at 1e15', () async {
      expect(const bool.fromEnvironment('FORCE_GPU_RENDER'), isTrue);
      await _expectDirectFrame(id, center, 1e15, formula, iterations: 256);
    });
  }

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
