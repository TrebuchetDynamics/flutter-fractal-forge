import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_fractals/core/modules/escape_time_perturb_module.dart';
import 'package:flutter_fractals/core/services/rendering/palette/palette_service.dart';
import 'package:flutter_fractals/features/fourier/services/fourier_offscreen_renderer.dart';
import 'package:flutter_fractals/features/renderer/models/fractal_render_snapshot.dart';
import 'package:flutter_fractals/features/renderer/widgets/renderer/fractal_renderer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vector_math/vector_math_64.dart' show Vector2;

import '../../test/fractal/deep_zoom_perturbation_gpu.dart';
import '../../test/fractal/shader_cache_recovery_gpu.dart' show pumpUntil;
import '../../test/helpers/deep_zoom_oracle.dart';
import '../../test/helpers/fractal_controller_widget_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('native Julia at 1e20 matches the deep oracle', (tester) async {
    await tester.runAsync(() => expectDeepJuliaFrame(deepJuliaZoom));
  });

  testWidgets('native Burning Ship at 1e20 matches the deep oracle', (
    tester,
  ) async {
    await tester.runAsync(() => expectDeepBurningShipFrame(1e20));
  });

  testWidgets('native Burning Ship preset renders at the viewer zoom cap', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final palettes = await tester.runAsync(PaletteService.create);
    addTearDown(palettes!.dispose);
    final harness = FractalControllerWidgetHarness();
    final controller = harness.controller;
    final module = harness.registry.byId('burning_ship');
    final preset = module.defaultPreset;
    // The viewer restores binary64 coordinates and caps views at 1e12.
    // The 1e20 test above binds the exact anchor directly in the module.
    const zoom = 1e12;
    final (x, y) = deepBurningShipCenter.toDouble();
    final pan = Vector2(x, y);
    controller.selectModule(module, animate: false);
    await controller.applyPreset(
      preset.copyWith(
        params: {
          ...preset.params,
          'power': 2.0,
          'bailout': 4.0,
          'colorScheme': 0.0,
          'colorCount': 64,
          'iterations': 256,
        },
        view: preset.view.copyWith(pan: pan, zoom: zoom),
      ),
    );
    final sink = FractalRenderSnapshotSink();
    try {
      await tester.pumpWidget(
        harness.wrapScaffold(
          Center(
            child: SizedBox.square(
              dimension: deepFrameSize * 1.0,
              child: FractalRenderer(
                animationEnabled: false,
                showRendererIndicator: false,
                renderSnapshotSink: sink,
              ),
            ),
          ),
        ),
      );
      await pumpUntil(tester, () {
        final snapshot = sink.snapshot;
        final effective = snapshot?.module;
        return effective is EscapeTimePerturbModule &&
            effective.hasExactOrbit(snapshot!.state);
      }, 'the exact Burning Ship perturbation frame');
      final snapshot = sink.snapshot!;
      final state = snapshot.state;
      expect(state.view.zoom, zoom);
      expect(state.view.pan, pan);
      // Replay the effective viewer frame, as for Fourier captures. On this
      // Linux test backend, scene-boundary readback does not complete.
      const readbackTimeout = Duration(seconds: 30);
      final image = await FourierOffscreenRenderer()
          .render(
            snapshot: snapshot,
            width: deepFrameSize,
            height: deepFrameSize,
          )
          .timeout(readbackTimeout);
      try {
        await expectDeepFrameMatches(
          image,
          center: state.view.effectiveCenter(deepBurningShipCenter.bits),
          zoom: zoom,
          iterations: (state.params['iterations'] as num).toInt(),
          formula: DeepOracleFormula.burningShip,
        ).timeout(readbackTimeout);
        final output = Platform.environment['FLUTTER_TEST_OUTPUTS_DIR'];
        if (output != null) {
          final png = (await image
              .toByteData(format: ui.ImageByteFormat.png)
              .timeout(readbackTimeout))!;
          File('$output/burning_ship_viewer_1e12.png').writeAsBytesSync(
            png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
          );
        }
      } finally {
        image.dispose();
      }
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      harness.dispose();
    }
  });
}
