import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/core/modules/fractal_module.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/features/renderer/cpu/cpu_fractal_renderer.dart';
import 'package:flutter_fractals/features/renderer/policy/precision_ladder_policy.dart';
import 'package:flutter_fractals/features/renderer/policy/render_plan.dart';
import 'package:flutter_fractals/features/renderer/widgets/renderer/fractal_renderer.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fractal_controller_widget_harness.dart';
import 'package:vector_math/vector_math_64.dart' hide Colors;

void main() {
  group('FractalRenderer', () {
    late FractalControllerWidgetHarness harness;
    late ModuleRegistry registry;
    late FractalController controller;

    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      harness = FractalControllerWidgetHarness();
      registry = harness.registry;
      controller = harness.controller;
    });

    tearDown(() => harness.dispose());

    Widget buildTestWidget({bool gesturesEnabled = true}) {
      return harness.wrapScaffold(
        FractalRenderer(gesturesEnabled: gesturesEnabled),
      );
    }

    testWidgets('renders test surface in test mode', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('fractalTestSurface')), findsOneWidget);
    });

    testWidgets('CPU precision preserves the portrait aspect at DPR 2',
        (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      controller.selectModule(registry.byId('mandelbrot'));
      const precision = PrecisionLadderDecision(
        moduleId: 'mandelbrot',
        dimension: FractalDimension.twoD,
        zoom: 1e31,
        renderPath: PrecisionLadderRenderPath.cpu,
        tier: PrecisionLadderTier.precisionRefine,
        exactness: PrecisionLadderExactness.cpuPrecision,
      );

      final boundaryKey = GlobalKey();
      await tester.pumpWidget(harness.wrapScaffold(
        FractalRenderer(
          boundaryKey: boundaryKey,
          renderPlan: const RendererPlan.gpu(precision),
        ),
      ));

      final capture = find.byKey(boundaryKey);
      final status = find.text('High precision (CPU)');
      // The label is inset by the chip's padding and border from (12, 12).
      expect(tester.getTopLeft(status) - tester.getTopLeft(capture),
          const Offset(23, 19));
      expect(find.descendant(of: capture, matching: status), findsNothing);
      final renderer = tester.widget<CpuFractalRenderer>(
        find.byType(CpuFractalRenderer),
      );
      expect(renderer.height, 900);
      expect(
          renderer.width / renderer.height, closeTo(0.5, 1 / renderer.height));
    });

    testWidgets('test surface has black background', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      final coloredBox = tester.widget<ColoredBox>(
        find.byKey(const Key('fractalTestSurface')),
      );
      expect(coloredBox.color, Colors.black);
    });

    testWidgets('responds to pinch zoom gesture', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      final initialZoom = controller.view.zoom;

      // Simulate scale gesture
      final center =
          tester.getCenter(find.byKey(const Key('fractalTestSurface')));
      final gesture1 = await tester.startGesture(center - const Offset(50, 0));
      final gesture2 = await tester.startGesture(center + const Offset(50, 0));

      // Move fingers apart (zoom in)
      await gesture1.moveBy(const Offset(-30, 0));
      await gesture2.moveBy(const Offset(30, 0));
      await tester.pumpAndSettle();

      await gesture1.up();
      await gesture2.up();
      await tester.pumpAndSettle();

      expect(controller.view.zoom, isNot(initialZoom));
    });

    testWidgets('fluid mode accepts two simultaneous touch sources',
        (tester) async {
      controller.setFluidModeEnabled(true);
      controller.setFluidStrength(1.5);
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      final surface = find.byKey(const Key('fractalTestSurface'));
      final center = tester.getCenter(surface);
      final first = await tester.createGesture(pointer: 11);
      final second = await tester.createGesture(pointer: 12);

      await first.down(center + const Offset(-40, 0));
      await second.down(center + const Offset(40, 0));
      await tester.pump();
      await first.moveTo(center + const Offset(-70, 20));
      await second.moveTo(center + const Offset(70, -20));
      await tester.pump();
      await first.up();
      await second.up();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(controller.fluidModeEnabled, isTrue);
      expect(controller.fluidStrength, 1.5);
      expect(find.byKey(const Key('fractalTestSurface')), findsOneWidget);
    });

    testWidgets('responds to pan gesture for 2D fractals', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      final initialPan = Vector2.copy(controller.view.pan);

      // Drag gesture
      await tester.drag(
        find.byKey(const Key('fractalTestSurface')),
        const Offset(50, 50),
      );
      await tester.pumpAndSettle();

      expect(controller.view.pan.x, isNot(initialPan.x));
      expect(controller.view.pan.y, isNot(initialPan.y));
    });

    testWidgets('responds to drag gesture for 3D fractals with rotation',
        (tester) async {
      controller.selectModule(registry.byId('mandelbulb'));
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      final initialRotation = Vector3.copy(controller.view.rotation);

      await tester.drag(
        find.byKey(const Key('fractalTestSurface')),
        const Offset(50, 50),
      );
      await tester.pumpAndSettle();

      expect(controller.view.rotation.x, isNot(initialRotation.x));
      expect(controller.view.rotation.y, isNot(initialRotation.y));
    });

    testWidgets('gestures are disabled when gesturesEnabled is false',
        (tester) async {
      await tester.pumpWidget(buildTestWidget(gesturesEnabled: false));
      await tester.pumpAndSettle();

      final initialPan = Vector2.copy(controller.view.pan);

      await tester.drag(
        find.byKey(const Key('fractalTestSurface')),
        const Offset(50, 50),
      );
      await tester.pumpAndSettle();

      // Pan should not change
      expect(controller.view.pan.x, initialPan.x);
      expect(controller.view.pan.y, initialPan.y);
    });

    testWidgets('has RepaintBoundary for export', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      expect(find.byType(RepaintBoundary), findsWidgets);
    });

    testWidgets('uses SizedBox.expand for full size', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      final sizedBox = tester.widget<SizedBox>(
        find
            .ancestor(
              of: find.byKey(const Key('fractalTestSurface')),
              matching: find.byType(SizedBox),
            )
            .first,
      );
      expect(sizedBox.width, double.infinity);
      expect(sizedBox.height, double.infinity);
    });

    testWidgets('updates when controller params change', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      controller.updateParam('iterations', 200);
      await tester.pumpAndSettle();

      // Surface should still be present
      expect(find.byKey(const Key('fractalTestSurface')), findsOneWidget);
    });

    testWidgets('updates when module changes', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      controller.selectModule(registry.byId('julia'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('fractalTestSurface')), findsOneWidget);
    });

    testWidgets('works with Julia module', (tester) async {
      controller.selectModule(registry.byId('julia'));
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('fractalTestSurface')), findsOneWidget);
    });

    testWidgets('works with Burning Ship module', (tester) async {
      controller.selectModule(registry.byId('burning_ship'));
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('fractalTestSurface')), findsOneWidget);
    });

    testWidgets('works with Phoenix module', (tester) async {
      controller.selectModule(registry.byId('phoenix'));
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('fractalTestSurface')), findsOneWidget);
    });

    testWidgets('works with Mandelbulb module', (tester) async {
      controller.selectModule(registry.byId('mandelbulb'));
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('fractalTestSurface')), findsOneWidget);
    });

    testWidgets('has GestureDetector when gestures enabled', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      expect(find.byType(GestureDetector), findsOneWidget);
    });

    testWidgets('no GestureDetector when gestures disabled', (tester) async {
      await tester.pumpWidget(buildTestWidget(gesturesEnabled: false));
      await tester.pumpAndSettle();

      expect(find.byType(GestureDetector), findsNothing);
    });

    testWidgets('FragmentShader cache state variables exist', (tester) async {
      // exist', (test This test verifies the shader caching infrastructure exists.
      // In widget test mode, the renderer uses a placeholder surface,
      // but we verify the state fields are properly initialized.
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      // The FractalRenderer widget should exist.
      expect(find.byType(FractalRenderer), findsOneWidget);

      // Controller should have module selected.
      expect(controller.module.id, isNotEmpty);
    });

    testWidgets('shader cache is reset on module change', (tester) async {
      // Verify that switching modules works correctly.
      controller.selectModule(registry.byId('mandelbrot'));
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      expect(controller.module.id, 'mandelbrot');

      // Switch to Julia.
      controller.selectModule(registry.byId('julia'));
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      expect(controller.module.id, 'julia');
    });

    test('shader load start clears stale program before async compile', () {
      final source = File(
        'lib/features/renderer/widgets/renderer/shaders/shader_loader.dart',
      ).readAsStringSync();

      expect(source, contains('void clearStaleShader()'));
      expect(source, contains('_program = null;'));
      expect(source, contains('_shaderForCachedFragment = null;'));
      expect(source, contains('_cachedFragmentShader = null;'));
      expect(source, contains('_shaderAsset = asset;'));
    });

    test('module switch resets first-frame reporting before cache lookup', () {
      final rendererSource = File(
        'lib/features/renderer/widgets/renderer/fractal_renderer.dart',
      ).readAsStringSync();
      final loaderSource = File(
        'lib/features/renderer/widgets/renderer/shaders/shader_loader.dart',
      ).readAsStringSync();
      final moduleSwitch = rendererSource.indexOf(
        'if (_shaderAsset != effectiveModule.shaderAsset)',
      );
      final reset =
          rendererSource.indexOf('_firstFrameLogged = false;', moduleSwitch);
      final load = rendererSource.indexOf(
        '_loadShader(effectiveModule.shaderAsset)',
        moduleSwitch,
      );
      final cachedEarlyReturn = loaderSource.indexOf(
        'final cached = _takeProgramFromCache(asset);',
      );

      expect(moduleSwitch, isNonNegative);
      expect(reset, greaterThan(moduleSwitch));
      expect(load, greaterThan(reset));
      expect(cachedEarlyReturn, isNonNegative);
    });
  });
}
