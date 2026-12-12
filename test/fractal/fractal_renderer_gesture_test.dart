import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/core/services/storage/renderer_settings_service.dart';
import 'package:flutter_fractals/features/renderer/widgets/renderer/fractal_renderer.dart';
import 'package:flutter_fractals/features/renderer/widgets/renderer/input/gesture_view_bounds.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_fractals/l10n/app_localizations.dart';
import 'package:vector_math/vector_math_64.dart' show Vector2, Vector3;

void main() {
  Widget buildTestWidget(
    FractalController controller, {
    Size surfaceSize = const Size(300, 300),
    RendererSettingsService? settings,
    VoidCallback? onOpenControls,
    VoidCallback? onOpenPresets,
    VoidCallback? onOpenExport,
    DateTime Function()? gestureClock,
    VoidCallback? onUserInteraction,
    VoidCallback? onUserInteractionStart,
    VoidCallback? onUserInteractionEnd,
  }) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: controller),
        if (settings != null) ChangeNotifierProvider.value(value: settings),
      ],
      child: MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SizedBox(
            width: surfaceSize.width,
            height: surfaceSize.height,
            child: FractalRenderer(
              onOpenControls: onOpenControls,
              onOpenPresets: onOpenPresets,
              onOpenExport: onOpenExport,
              gestureClock: gestureClock ?? DateTime.now,
              onUserInteraction: onUserInteraction,
              onUserInteractionStart: onUserInteractionStart,
              onUserInteractionEnd: onUserInteractionEnd,
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('disabled double-tap leaves zoom unchanged', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = await RendererSettingsService.create();
    addTearDown(settings.dispose);
    await settings.setDoubleTapZoomEnabled(false);
    final controller = FractalController(ModuleRegistry());
    addTearDown(controller.dispose);
    await tester.pumpWidget(buildTestWidget(controller, settings: settings));
    await tester.pumpAndSettle();
    final start = controller.view.zoom;
    final renderer = find.byType(FractalRenderer);
    await tester.tap(renderer);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(renderer);
    await tester.pumpAndSettle();
    expect(controller.view.zoom, start);
  });

  for (final module in ['mandelbrot', 'mandelbulb']) {
    testWidgets('$module sensitivity scales 100 px drag and fling',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final settings = await RendererSettingsService.create();
      addTearDown(settings.dispose);

      Future<(double, double)> drag(double sensitivity) async {
        await settings.setDragSensitivity(sensitivity);
        final registry = ModuleRegistry();
        final controller = FractalController(registry);
        controller.selectModule(registry.byId(module), animate: false);
        controller.updateView(controller.view.copyWith(
          pan: Vector2.zero(),
          rotation: Vector3.zero(),
          zoom: 10,
        ));
        await tester
            .pumpWidget(buildTestWidget(controller, settings: settings));
        await tester.pumpAndSettle();
        double position() => module == 'mandelbrot'
            ? controller.view.pan.x
            : controller.view.rotation.y;
        final initial = position();
        final center = tester.getCenter(find.byType(FractalRenderer));
        final gesture = await tester.startGesture(center);
        for (var i = 1; i <= 4; i++) {
          await gesture.moveBy(const Offset(25, 0),
              timeStamp: Duration(milliseconds: i * 20));
          await tester.pump(const Duration(milliseconds: 20));
        }
        final release = position();
        await gesture.up(timeStamp: const Duration(milliseconds: 80));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        final momentum = position() - release;
        await tester.pumpWidget(const SizedBox.shrink());
        controller.dispose();
        return ((release - initial).abs(), momentum.abs());
      }

      final (drag1, fling1) = await drag(1.0);
      final (drag2, fling2) = await drag(2.0);
      expect(drag1, greaterThan(0));
      expect(fling1, greaterThan(0));
      expect(drag2, closeTo(2 * drag1, 2 * drag1 * 1e-6));
      expect(fling2, closeTo(2 * fling1, 2 * fling1 * 1e-6));
    });
  }

  testWidgets('FractalRenderer drag updates pan; pinch updates zoom',
      (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final controller = FractalController(ModuleRegistry());
    final initialPan = controller.view.pan.clone();
    final initialZoom = controller.view.zoom;

    await tester.pumpWidget(buildTestWidget(controller));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('fractalTestSurface')), findsOneWidget);

    // Drag gesture should update pan.
    await tester.drag(find.byType(FractalRenderer), const Offset(40, 20));
    await tester.pump();

    expect(controller.view.pan.x, isNot(equals(initialPan.x)));
    expect(controller.view.pan.y, isNot(equals(initialPan.y)));

    // Pinch gesture should update zoom.
    // Use two touch pointers moving apart.
    final center = tester.getCenter(find.byType(FractalRenderer));
    final g1 = await tester.createGesture();
    final g2 = await tester.createGesture();

    await g1.down(center + const Offset(-40, 0));
    await g2.down(center + const Offset(40, 0));
    await tester.pump();

    await g1.moveTo(center + const Offset(-70, 0));
    await g2.moveTo(center + const Offset(70, 0));
    await tester.pump();

    await g1.up();
    await g2.up();
    // Wait for double-tap timeout and momentum animations to complete
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(controller.view.zoom, isNot(equals(initialZoom)));
  });

  testWidgets('pan and 3D fling travel do not depend on display cadence',
      (tester) async {
    for (final (moduleId, expectedYawSign, dragDx) in [
      ('mandelbrot', -1, 100.0),
      ('mandelbulb', -1, 100.0),
      ('coral_growth_3d', -1, 100.0),
      ('quaternion_julia_3d', 1, 100.0),
      ('quaternion_julia_3d', -1, -100.0),
    ]) {
      for (final total in [320000, 2000000]) {
        Vector2? expectedPan;
        Vector3? expectedRotation;
        for (final cadence in [8333, 16667, 33333, 100000]) {
          final registry = ModuleRegistry();
          final controller = FractalController(registry);
          controller.selectModule(
              registry.modules.firstWhere((module) => module.id == moduleId));
          controller.updateView(controller.view.copyWith(
              zoom: 10, pan: Vector2.zero(), rotation: Vector3.zero()));
          await tester.pumpWidget(buildTestWidget(controller));
          await tester.pumpAndSettle();
          final center = tester.getCenter(find.byType(FractalRenderer));
          final gesture = await tester.startGesture(center);
          for (var i = 1; i <= 3; i++) {
            await gesture.moveBy(Offset(dragDx, 0),
                timeStamp: Duration(milliseconds: i * 20));
            await tester.pump(const Duration(milliseconds: 20));
          }
          await gesture.up(timeStamp: const Duration(milliseconds: 60));
          await tester.pump();
          final releasedPan = controller.view.pan.clone();
          final releasedRotation = controller.view.rotation.clone();
          if (moduleId != 'mandelbrot') {
            expect(releasedRotation.y * expectedYawSign, greaterThan(0),
                reason: '$moduleId drag must use its camera convention');
          }
          var elapsed = 0;
          while (elapsed < total) {
            final dt = (total - elapsed).clamp(0, cadence);
            await tester.pump(Duration(microseconds: dt));
            elapsed += dt;
          }
          final pan = controller.view.pan - releasedPan;
          final rotation = controller.view.rotation - releasedRotation;
          if (moduleId == 'mandelbrot') {
            expect(pan.x.abs(), greaterThan(0.01));
          } else {
            expect(rotation.y * expectedYawSign, greaterThan(0.01),
                reason: '$moduleId fling must continue the drag');
          }
          expectedPan ??= pan;
          expectedRotation ??= rotation;
          expect((pan - expectedPan).length, lessThan(1e-8),
              reason: '$moduleId total=$total cadence=$cadence');
          expect((rotation - expectedRotation).length, lessThan(1e-8),
              reason: '$moduleId total=$total cadence=$cadence');
          await tester.pumpWidget(const SizedBox.shrink());
          controller.dispose();
        }
      }
    }
  });

  testWidgets('pinch inertia is frame-independent and keeps its 2D focal point',
      (tester) async {
    for (final moduleId in ['mandelbrot', 'mandelbulb']) {
      for (final total in [320000, 2000000]) {
        double? expectedZoom;
        for (final cadence in [8333, 16667, 33333, 100000]) {
          final registry = ModuleRegistry();
          final controller = FractalController(registry);
          controller.selectModule(
              registry.modules.firstWhere((module) => module.id == moduleId));
          controller.updateView(controller.view.copyWith(
              zoom: 10, pan: Vector2.zero(), rotation: Vector3.zero()));
          await tester.pumpWidget(buildTestWidget(controller));
          await tester.pumpAndSettle();
          final renderer = find.byType(FractalRenderer);
          final detector = tester
              .widgetList<GestureDetector>(find.descendant(
                of: renderer,
                matching: find.byType(GestureDetector),
              ))
              .firstWhere((widget) => widget.onScaleUpdate != null);
          final focal = tester.getCenter(renderer) + const Offset(50, -30);
          detector.onScaleStart!(
              ScaleStartDetails(focalPoint: focal, pointerCount: 2));
          detector.onScaleUpdate!(
              ScaleUpdateDetails(focalPoint: focal, pointerCount: 2, scale: 2));
          final releasedZoom = controller.view.zoom;
          final n = Vector2(50 / 300, -30 / 300);
          final world = controller.view.pan + n / releasedZoom;
          detector.onScaleEnd!(ScaleEndDetails());
          await tester.pump();
          var elapsed = 0;
          while (elapsed < total) {
            final dt = (total - elapsed).clamp(0, cadence);
            await tester.pump(Duration(microseconds: dt));
            elapsed += dt;
          }
          expect(controller.view.zoom, greaterThan(releasedZoom));
          expectedZoom ??= controller.view.zoom;
          expect(controller.view.zoom, closeTo(expectedZoom, 1e-9),
              reason: '$moduleId total=$total cadence=$cadence');
          if (moduleId == 'mandelbrot') {
            expect(
                (controller.view.pan + n / controller.view.zoom - world).length,
                lessThan(1e-12),
                reason: 'the released focal point must not drift');
          }
          await tester.pumpWidget(const SizedBox.shrink());
          controller.dispose();
        }
      }
    }
  });

  testWidgets('pinch inertia stops at zoom limits and ends interaction once',
      (tester) async {
    for (final zoomIn in [true, false]) {
      final controller = FractalController(ModuleRegistry());
      final limit = zoomIn
          ? RendererGestureViewBounds.maxZoom
          : RendererGestureViewBounds.minZoom;
      controller.updateView(
          controller.view.copyWith(zoom: zoomIn ? limit / 2 : limit * 2));
      var ends = 0;
      await tester.pumpWidget(
          buildTestWidget(controller, onUserInteractionEnd: () => ends++));
      await tester.pumpAndSettle();
      final renderer = find.byType(FractalRenderer);
      final detector = tester
          .widgetList<GestureDetector>(find.descendant(
              of: renderer, matching: find.byType(GestureDetector)))
          .firstWhere((widget) => widget.onScaleUpdate != null);
      final focal = tester.getCenter(renderer);
      detector
          .onScaleStart!(ScaleStartDetails(focalPoint: focal, pointerCount: 2));
      detector.onScaleUpdate!(ScaleUpdateDetails(
          focalPoint: focal, pointerCount: 2, scale: zoomIn ? 2 : 0.5));
      detector.onScaleEnd!(ScaleEndDetails());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(controller.view.zoom, limit);
      expect(ends, 1);
      await tester.pump(const Duration(seconds: 2));
      expect(controller.view.zoom, limit);
      expect(ends, 1);
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    }
  });

  testWidgets(
      'a new gesture cancels pinch inertia without ending the new gesture',
      (tester) async {
    final controller = FractalController(ModuleRegistry());
    var ends = 0;
    await tester.pumpWidget(
        buildTestWidget(controller, onUserInteractionEnd: () => ends++));
    await tester.pumpAndSettle();
    final renderer = find.byType(FractalRenderer);
    final detector = tester
        .widgetList<GestureDetector>(find.descendant(
            of: renderer, matching: find.byType(GestureDetector)))
        .firstWhere((widget) => widget.onScaleUpdate != null);
    final focal = tester.getCenter(renderer);
    detector
        .onScaleStart!(ScaleStartDetails(focalPoint: focal, pointerCount: 2));
    detector.onScaleUpdate!(
        ScaleUpdateDetails(focalPoint: focal, pointerCount: 2, scale: 2));
    detector.onScaleEnd!(ScaleEndDetails());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(ends, 0);
    detector
        .onScaleStart!(ScaleStartDetails(focalPoint: focal, pointerCount: 1));
    final held = controller.view.zoom;
    await tester.pump(const Duration(seconds: 2));
    expect(controller.view.zoom, held);
    expect(ends, 0);
    detector.onScaleEnd!(ScaleEndDetails());
    expect(ends, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('interaction end waits until pinch momentum stops',
      (tester) async {
    final controller = FractalController(ModuleRegistry());
    double? zoomAtInteractionEnd;

    await tester.pumpWidget(buildTestWidget(
      controller,
      onUserInteractionEnd: () {
        zoomAtInteractionEnd = controller.view.zoom;
      },
    ));
    await tester.pumpAndSettle();

    final center = tester.getCenter(find.byType(FractalRenderer));
    final first = await tester.createGesture();
    final second = await tester.createGesture();
    await first.down(center + const Offset(-40, 0));
    await second.down(center + const Offset(40, 0));
    await tester.pump();
    await first.moveTo(center + const Offset(-70, 0));
    await second.moveTo(center + const Offset(70, 0));
    await tester.pump(const Duration(milliseconds: 16));
    await first.moveTo(center + const Offset(-90, 0));
    await second.moveTo(center + const Offset(90, 0));
    await tester.pump(const Duration(milliseconds: 16));
    await first.up();
    await second.up();
    await tester.pump();

    expect(zoomAtInteractionEnd, isNull);
    await tester.pump(const Duration(milliseconds: 80));
    expect(zoomAtInteractionEnd, isNull);
    await tester.pumpAndSettle();
    expect(zoomAtInteractionEnd, controller.view.zoom);
  });

  testWidgets('high-zoom drag preserves full one-to-one world-space movement',
      (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final controller = FractalController(ModuleRegistry());
    const startX = -0.743643887037151;
    const startY = 0.13182590420533;
    const zoom = 1e12;
    controller.updateView(
      controller.view.copyWith(
        pan: Vector2(startX, startY),
        zoom: zoom,
      ),
      adaptIterationsForZoom: false,
    );

    await tester.pumpWidget(buildTestWidget(controller));
    await tester.pumpAndSettle();

    final renderer = find.byType(FractalRenderer);
    final start = tester.getCenter(renderer);
    final gesture = await tester.startGesture(start);
    // The first move crosses touch slop and lets the scale recognizer win.
    // Its accepted distance must still contribute to the one-to-one pan.
    await gesture.moveBy(const Offset(20, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(30, -15));
    await tester.pump();
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 50));

    expect(controller.view.pan.x, closeTo(startX - 50 / 300 / zoom, 1e-16));
    expect(controller.view.pan.y, closeTo(startY + 15 / 300 / zoom, 1e-16));
  });

  testWidgets('pinch to pan handoff resumes without a focal-point jump',
      (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final controller = FractalController(ModuleRegistry());
    await tester.pumpWidget(buildTestWidget(controller));
    await tester.pumpAndSettle();

    final renderer = find.byType(FractalRenderer);
    final center = tester.getCenter(renderer);
    final first = await tester.createGesture();
    final second = await tester.createGesture();
    await first.down(center + const Offset(-40, 0));
    await second.down(center + const Offset(40, 0));
    await tester.pump();
    await first.moveTo(center + const Offset(-60, 0));
    await second.moveTo(center + const Offset(60, 0));
    await tester.pump();
    final panBeforeHandoff = controller.view.pan;

    await second.up();
    await tester.pump();
    final panAfterHandoff = controller.view.pan;
    final zoomAfterHandoff = controller.view.zoom;

    await first.moveBy(const Offset(30, 0));
    await tester.pump();
    final panAfterDrag = controller.view.pan;
    await first.up();
    await tester.pump(const Duration(milliseconds: 50));

    expect(panAfterHandoff.x, closeTo(panBeforeHandoff.x, 1e-9));
    expect(panAfterHandoff.y, closeTo(panBeforeHandoff.y, 1e-9));
    expect(
      panAfterDrag.x,
      closeTo(panAfterHandoff.x - 30 / 300 / zoomAfterHandoff, 1e-9),
    );
    expect(panAfterDrag.y, closeTo(panAfterHandoff.y, 1e-9));
  });

  testWidgets('gesture surface accepts drags from the viewport edge',
      (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final controller = FractalController(ModuleRegistry());
    await tester.pumpWidget(buildTestWidget(controller));
    await tester.pumpAndSettle();

    final renderer = find.byType(FractalRenderer);
    final initialPan = controller.view.pan;
    final topLeft = tester.getTopLeft(renderer);
    final gesture = await tester.startGesture(topLeft + const Offset(1, 1));
    await gesture.moveBy(const Offset(30, 20));
    await tester.pump();
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 50));

    expect(controller.view.pan.x, lessThan(initialPan.x));
    expect(controller.view.pan.y, lessThan(initialPan.y));
  });

  testWidgets('Ford Circles drag follows screen axes when view has rotZ',
      (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final registry = ModuleRegistry();
    final controller = FractalController(registry);
    controller.selectModule(registry.byId('ford_circles'), animate: false);
    controller.updateView(
      controller.view.copyWith(
        pan: Vector2(0.18115533888339996, -0.13101544976234436),
        zoom: 5.405464206556574,
        rotation: Vector3(0.0, 0.0, 1.403832197189331),
      ),
      adaptIterationsForZoom: false,
    );
    final initialPan = controller.view.pan.clone();

    await tester.pumpWidget(buildTestWidget(controller));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(FractalRenderer), const Offset(40, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final expectedDx = 40 / 300 / 5.405464206556574;
    expect(controller.view.pan.x, closeTo(initialPan.x - expectedDx, 1e-6));
    expect(controller.view.pan.y, closeTo(initialPan.y, 1e-6));
  });

  testWidgets('Double-tap zooms in by default', (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final controller = FractalController(ModuleRegistry());

    await tester.pumpWidget(buildTestWidget(controller));
    await tester.pumpAndSettle();

    final initialZoom = controller.view.zoom;

    await tester.tap(find.byType(FractalRenderer));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.byType(FractalRenderer));
    await tester.pumpAndSettle();

    expect(controller.view.zoom, greaterThan(initialZoom));
  });

  group('double-tap-and-drag', () {
    testWidgets('pans instead of zooming when double-tap zoom is disabled',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final settings = await RendererSettingsService.create();
      addTearDown(settings.dispose);
      await settings.setDoubleTapZoomEnabled(false);
      final controller = FractalController(ModuleRegistry());
      addTearDown(controller.dispose);
      var now = DateTime(2026);
      await tester.pumpWidget(buildTestWidget(controller,
          settings: settings, gestureClock: () => now));
      await tester.pumpAndSettle();

      final before = controller.view;
      final center = tester.getCenter(find.byType(FractalRenderer));
      await tester.tapAt(center);
      const gap = Duration(milliseconds: 80);
      now = now.add(gap);
      await tester.pump(gap);
      final drag = await tester.startGesture(center);
      await drag.moveBy(const Offset(0, 100));
      await drag.up();
      await tester.pumpAndSettle();
      expect(controller.view.zoom, before.zoom);
      expect(controller.view.pan.y, isNot(before.pan.y));
    });

    for (final (module, dy) in [
      ('mandelbrot', 100.0),
      ('mandelbrot', -100.0),
      ('mandelbulb', 100.0)
    ]) {
      testWidgets('$module drag by $dy zooms without panning or rotating',
          (tester) async {
        final registry = ModuleRegistry();
        final controller = FractalController(registry);
        addTearDown(controller.dispose);
        controller.selectModule(registry.byId(module), animate: false);
        var now = DateTime(2026);
        var starts = 0;
        var ends = 0;
        await tester.pumpWidget(buildTestWidget(controller,
            gestureClock: () => now,
            onUserInteractionStart: () => starts++,
            onUserInteractionEnd: () => ends++));
        await tester.pumpAndSettle();

        final initial = controller.view;
        final center = tester.getCenter(find.byType(FractalRenderer));
        await tester.tapAt(center);
        now = now.add(const Duration(milliseconds: 80));
        await tester.pump(const Duration(milliseconds: 80));
        final drag = await tester.startGesture(center);
        for (var i = 0; i < 4; i++) {
          final zoom = controller.view.zoom;
          now = now.add(const Duration(milliseconds: 16));
          await drag.moveBy(Offset(0, dy / 4));
          await tester.pump(const Duration(milliseconds: 16));
          expect(controller.view.zoom,
              dy > 0 ? greaterThan(zoom) : lessThan(zoom));
          expect((controller.view.pan - initial.pan).length, lessThan(1e-9));
          expect(controller.view.rotation, initial.rotation);
        }
        expect(starts, 1);
        expect(ends, 0);
        final releasedZoom = controller.view.zoom;
        await drag.up();
        await tester.pumpAndSettle();
        expect(controller.view.zoom, releasedZoom);
        expect((controller.view.pan - initial.pan).length, lessThan(1e-9));
        expect(controller.view.rotation, initial.rotation);
        expect(starts, 1);
        expect(ends, 1);
      });
    }

    testWidgets('anchors off-center zoom at the second tap', (tester) async {
      final controller = FractalController(ModuleRegistry());
      addTearDown(controller.dispose);
      var now = DateTime(2026);
      var corrections = 0;
      await tester.pumpWidget(buildTestWidget(controller,
          gestureClock: () => now, onUserInteraction: () => corrections++));
      await tester.pumpAndSettle();
      final surface = find.byType(FractalRenderer);
      final center = tester.getCenter(surface);
      final second = center + const Offset(90, -45);
      final n = Vector2(90, -45) / tester.getSize(surface).shortestSide;
      final before = controller.view;
      final world = before.pan + n / before.zoom;
      await tester.tapAt(second + const Offset(-12, 4));
      now = now.add(const Duration(milliseconds: 80));
      await tester.pump(const Duration(milliseconds: 80));
      final drag = await tester.startGesture(second);
      await drag.moveBy(const Offset(12, 80));
      expect(controller.view.zoom, greaterThan(before.zoom));
      expect((controller.view.pan + n / controller.view.zoom - world).length,
          lessThan(1e-9));
      await drag.cancel();
      await tester.pumpAndSettle();
      expect(corrections, 1);
    });

    testWidgets('keeps the anchor at the module zoom floor', (tester) async {
      final registry = ModuleRegistry();
      final controller = FractalController(registry);
      addTearDown(controller.dispose);
      controller.selectModule(registry.byId('cantor_set'), animate: false);
      controller
          .updateView(controller.view.copyWith(zoom: .25, pan: Vector2.zero()));
      var now = DateTime(2026);
      await tester
          .pumpWidget(buildTestWidget(controller, gestureClock: () => now));
      await tester.pumpAndSettle();
      final surface = find.byType(FractalRenderer);
      final second = tester.getCenter(surface) + const Offset(60, 0);
      final n = Vector2(60, 0) / tester.getSize(surface).shortestSide;
      final world = controller.view.pan + n / controller.view.zoom;
      await tester.tapAt(second);
      const gap = Duration(milliseconds: 80);
      now = now.add(gap);
      await tester.pump(gap);
      final drag = await tester.startGesture(second);
      for (final distance in [-100.0, -125.0]) {
        await drag.moveTo(second + Offset(0, distance));
        expect(controller.view.zoom, .2);
        expect((controller.view.pan + n / controller.view.zoom - world).length,
            lessThan(1e-9));
      }
      await drag.up();
      await tester.pumpAndSettle();
    });

    testWidgets('restores the anchor after reversing away from a pan limit',
        (tester) async {
      final controller = FractalController(ModuleRegistry());
      addTearDown(controller.dispose);
      controller
          .updateView(controller.view.copyWith(zoom: .1, pan: Vector2.zero()));
      var now = DateTime(2026);
      await tester
          .pumpWidget(buildTestWidget(controller, gestureClock: () => now));
      await tester.pumpAndSettle();
      final second =
          tester.getCenter(find.byType(FractalRenderer)) + const Offset(60, 0);
      final before = controller.view;
      await tester.tapAt(second);
      const gap = Duration(milliseconds: 80);
      now = now.add(gap);
      await tester.pump(gap);
      final drag = await tester.startGesture(second);
      await drag.moveBy(const Offset(0, -150));
      expect(controller.view.pan.x, -3);
      await drag.moveTo(second);
      expect(controller.view.zoom, before.zoom);
      expect((controller.view.pan - before.pan).length, lessThan(1e-9));
      await drag.up();
      await tester.pumpAndSettle();
    });

    for (final delayBeforeDown in [true, false]) {
      testWidgets(
          'a late drag pans (delay before second down: $delayBeforeDown)',
          (tester) async {
        final controller = FractalController(ModuleRegistry());
        addTearDown(controller.dispose);
        var now = DateTime(2026);
        await tester
            .pumpWidget(buildTestWidget(controller, gestureClock: () => now));
        await tester.pumpAndSettle();
        final center = tester.getCenter(find.byType(FractalRenderer));
        final before = controller.view;
        await tester.tapAt(center);
        final gap = Duration(milliseconds: delayBeforeDown ? 300 : 80);
        now = now.add(gap);
        await tester.pump(gap);
        final drag = await tester.startGesture(center);
        if (!delayBeforeDown) {
          now = now.add(const Duration(milliseconds: 230));
          await tester.pump(const Duration(milliseconds: 230));
        }
        await drag.moveBy(const Offset(0, 100));
        await drag.up();
        await tester.pumpAndSettle();
        expect(controller.view.zoom, before.zoom);
        expect(controller.view.pan, isNot(before.pan));
      });
    }

    testWidgets('two-finger tap still halves the zoom', (tester) async {
      final controller = FractalController(ModuleRegistry());
      addTearDown(controller.dispose);
      var now = DateTime(2026);
      await tester
          .pumpWidget(buildTestWidget(controller, gestureClock: () => now));
      await tester.pumpAndSettle();
      final center = tester.getCenter(find.byType(FractalRenderer));
      final target = controller.view.zoom * 0.5;
      final first = await tester.startGesture(center - const Offset(40, 0));
      final second = await tester.startGesture(center + const Offset(40, 0));
      now = now.add(const Duration(milliseconds: 80));
      await tester.pump(const Duration(milliseconds: 80));
      await second.up();
      await tester.pump(const Duration(milliseconds: 10));
      await first.up();
      await tester.pumpAndSettle();
      expect(controller.view.zoom, closeTo(target, target * 1e-6));
    });
  });

  testWidgets('3D drag clamps pitch before rotation feels off-axis',
      (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final registry = ModuleRegistry();
    final controller = FractalController(registry);
    controller.selectModule(registry.byId('mandelbulb'), animate: false);

    await tester.pumpWidget(buildTestWidget(controller));
    await tester.pumpAndSettle();
    final initialY = controller.view.rotation.y;

    await tester.drag(find.byType(FractalRenderer), const Offset(0, 2000));
    await tester.pump();

    expect(controller.view.rotation.x.abs(),
        lessThanOrEqualTo((67.5 * math.pi / 180.0) + 1e-6));
    expect(controller.view.rotation.y, closeTo(initialY, 0.001));

    // Drain fling/double-tap timers created by the synthetic large drag.
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('3D single-finger orbit scales to each viewport axis',
      (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final registry = ModuleRegistry();
    final controller = FractalController(registry);
    controller.selectModule(registry.byId('mandelbulb'), animate: false);

    await tester.pumpWidget(buildTestWidget(
      controller,
      surfaceSize: const Size(300, 600),
    ));
    await tester.pumpAndSettle();

    final surface = find.byType(FractalRenderer);
    final center = tester.getCenter(surface);
    final size = tester.getSize(surface);
    final startRotation = controller.view.rotation;
    const drag = Offset(30, 20);
    final gesture = await tester.startGesture(center);
    await gesture.moveBy(drag, timeStamp: const Duration(milliseconds: 16));
    await tester.pump();

    final radiansPerPixelX = math.pi / size.width;
    final radiansPerPixelY = math.pi / size.height;
    expect(controller.view.rotation.x,
        closeTo(startRotation.x - drag.dy * radiansPerPixelY, 1e-6));
    expect(controller.view.rotation.y,
        closeTo(startRotation.y - drag.dx * radiansPerPixelX, 1e-6));

    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('double-tap keeps the tapped detail fixed throughout zoom',
      (tester) async {
    final controller = FractalController(ModuleRegistry());
    await tester.pumpWidget(buildTestWidget(controller));
    await tester.pumpAndSettle();
    final surface = find.byType(FractalRenderer);
    final center = tester.getCenter(surface);
    final scale = tester.getSize(surface).shortestSide;
    const offset = Offset(90, -60);
    final initialZoom = controller.view.zoom;
    final world = controller.view.pan +
        Vector2(offset.dx, offset.dy) / (scale * initialZoom);

    await tester.tapAt(center + offset);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(center + offset);
    await tester.pump();
    for (var frame = 0; frame < 13; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      final screenOffset =
          (world - controller.view.pan) * (scale * controller.view.zoom);
      expect(screenOffset.x, closeTo(offset.dx, 0.01),
          reason: 'Horizontal drift at frame $frame');
      expect(screenOffset.y, closeTo(offset.dy, 0.01),
          reason: 'Vertical drift at frame $frame');
    }
    expect(controller.view.zoom, closeTo(initialZoom * 2, 1e-8));
    await tester.pumpAndSettle();
  });

  testWidgets('a new drag takes control from an in-flight tap zoom',
      (tester) async {
    final controller = FractalController(ModuleRegistry());
    var interactionEnds = 0;
    await tester.pumpWidget(buildTestWidget(controller,
        onUserInteractionEnd: () => interactionEnds++));
    await tester.pumpAndSettle();
    final center = tester.getCenter(find.byType(FractalRenderer));
    final initialZoom = controller.view.zoom;
    await tester.tapAt(center);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(center);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 32));
    expect(controller.view.zoom, greaterThan(initialZoom));
    expect(controller.view.zoom, lessThan(initialZoom * 2));

    final drag = await tester.startGesture(center);
    await drag.moveBy(const Offset(40, 25));
    await tester.pump();
    final heldZoom = controller.view.zoom;
    final heldPan = controller.view.pan.clone();
    final endsWhileDragging = interactionEnds;
    await tester.pump(const Duration(milliseconds: 300));
    expect(controller.view.zoom, heldZoom);
    expect(controller.view.pan, heldPan);
    expect(interactionEnds, endsWhileDragging,
        reason: 'Interrupted zoom must not end the active drag');
    await drag.up();
    await tester.pumpAndSettle();
    expect(interactionEnds, greaterThan(endsWhileDragging));
  });

  testWidgets('Module switch stops in-flight zoom animation', (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final registry = ModuleRegistry();
    final controller = FractalController(registry);

    await tester.pumpWidget(buildTestWidget(controller));
    await tester.pumpAndSettle();

    final renderer = find.byType(FractalRenderer);
    await tester.tap(renderer);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(renderer);
    await tester.pump(const Duration(milliseconds: 50));

    controller.selectModule(
      registry.modules.firstWhere((m) => m.id != controller.module.id),
      resetView: true,
    );
    await tester.pump();
    expect(controller.view.zoom, 1.0);

    await tester.pump(const Duration(milliseconds: 300));
    expect(controller.view.zoom, 1.0);
  });

  group('a programmatic view jump in the same module', () {
    GestureDetector scaleDetector(WidgetTester tester) => tester
        .widgetList<GestureDetector>(find.descendant(
            of: find.byType(FractalRenderer),
            matching: find.byType(GestureDetector)))
        .firstWhere((widget) => widget.onScaleUpdate != null);

    testWidgets('stops pinch inertia and ends the interaction once',
        (tester) async {
      final controller = FractalController(ModuleRegistry());
      var ends = 0;
      await tester.pumpWidget(
          buildTestWidget(controller, onUserInteractionEnd: () => ends++));
      await tester.pumpAndSettle();
      final detector = scaleDetector(tester);
      final focal = tester.getCenter(find.byType(FractalRenderer));
      detector
          .onScaleStart!(ScaleStartDetails(focalPoint: focal, pointerCount: 2));
      detector.onScaleUpdate!(
          ScaleUpdateDetails(focalPoint: focal, pointerCount: 2, scale: 2));
      detector.onScaleEnd!(ScaleEndDetails());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(ends, 0, reason: 'inertia is still running');

      controller.resetView();
      final reset = controller.view;
      await tester.pump(const Duration(seconds: 2));

      expect(controller.view.zoom, reset.zoom);
      expect(controller.view.pan.x, reset.pan.x);
      expect(controller.view.pan.y, reset.pan.y);
      expect(ends, 1);
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    });

    testWidgets('stops pan momentum when a saved view is loaded',
        (tester) async {
      final controller = FractalController(ModuleRegistry());
      var ends = 0;
      await tester.pumpWidget(
          buildTestWidget(controller, onUserInteractionEnd: () => ends++));
      await tester.pumpAndSettle();
      final target = controller.view.copyWith(
        pan: Vector2(0.25, -0.5),
        zoom: 4,
      );

      await tester.fling(
          find.byType(FractalRenderer), const Offset(150, 0), 3000);
      await tester.pump(const Duration(milliseconds: 16));

      await controller.loadState(params: controller.params, view: target);
      await tester.pump(const Duration(seconds: 2));

      expect(controller.view.zoom, 4.0);
      expect(controller.view.pan.x, 0.25);
      expect(controller.view.pan.y, -0.5);
      expect(ends, 1);
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    });

    testWidgets('stops a double-tap zoom and ends the interaction once',
        (tester) async {
      final controller = FractalController(ModuleRegistry());
      var ends = 0;
      await tester.pumpWidget(
          buildTestWidget(controller, onUserInteractionEnd: () => ends++));
      await tester.pumpAndSettle();
      final startZoom = controller.view.zoom;
      final renderer = find.byType(FractalRenderer);
      await tester.tap(renderer);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(renderer);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(controller.view.zoom, greaterThan(startZoom),
          reason: 'the double-tap animation is running');

      controller.resetView();
      final resetZoom = controller.view.zoom;
      await tester.pump(const Duration(milliseconds: 300));

      expect(controller.view.zoom, resetZoom);
      expect(ends, 1);
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    });
  });

  testWidgets('Double-tap zoom anchors to tap coordinate', (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final controller = FractalController(ModuleRegistry());

    await tester.pumpWidget(buildTestWidget(controller));
    await tester.pumpAndSettle();

    final initialZoom = controller.view.zoom;
    final initialPan = controller.view.pan.clone();

    final renderer = find.byType(FractalRenderer);
    final topLeft = tester.getTopLeft(renderer);
    final tapPoint = topLeft + const Offset(60, 60);

    await tester.tapAt(tapPoint);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(tapPoint);
    await tester.pumpAndSettle();

    expect(controller.view.zoom, greaterThan(initialZoom));
    expect(controller.view.pan.x, lessThan(initialPan.x));
    expect(controller.view.pan.y, lessThan(initialPan.y));
  });

  testWidgets('Long-press shows context menu', (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final controller = FractalController(ModuleRegistry());

    await tester.pumpWidget(buildTestWidget(controller));
    await tester.pumpAndSettle();

    // Long-press to show context menu
    await tester.longPress(find.byType(FractalRenderer));
    await tester.pumpAndSettle();

    // Verify context menu appears with expected items
    expect(find.text('Reset View'), findsOneWidget);
    expect(find.text('Open Controls'), findsOneWidget);
    expect(find.text('Open Presets'), findsOneWidget);
    expect(find.text('Randomize'), findsOneWidget);
    expect(find.text('Export'), findsOneWidget);
  });

  testWidgets('Right-click (secondary tap) shows context menu', (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final controller = FractalController(ModuleRegistry());

    await tester.pumpWidget(buildTestWidget(controller));
    await tester.pumpAndSettle();

    // Desktop mouse users right-click instead of holding a long-press.
    final center = tester.getCenter(find.byType(FractalRenderer));
    final gesture = await tester.startGesture(
      center,
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.text('Reset View'), findsOneWidget);
    expect(find.text('Open Controls'), findsOneWidget);
    expect(find.text('Open Presets'), findsOneWidget);
    expect(find.text('Randomize'), findsOneWidget);
    expect(find.text('Export'), findsOneWidget);
  });

  testWidgets('Context menu reset option resets view', (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final controller = FractalController(ModuleRegistry());

    await tester.pumpWidget(buildTestWidget(controller));
    await tester.pumpAndSettle();

    // Modify the view
    await tester.drag(find.byType(FractalRenderer), const Offset(40, 20));
    await tester.pump();

    expect(controller.view.pan.x, isNot(0.0));

    // Long-press and select reset
    await tester.longPress(find.byType(FractalRenderer));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Reset View'));
    await tester.pumpAndSettle();

    // Verify view was reset
    expect(controller.view.pan.x, equals(0.0));
    expect(controller.view.pan.y, equals(0.0));
  });

  testWidgets('Context menu randomize option randomizes params',
      (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final registry = ModuleRegistry();
    final controller = FractalController(registry);
    controller.selectModule(registry.byId('julia'), animate: false);
    final initialParams = Map<String, Object>.from(controller.params);

    await tester.pumpWidget(buildTestWidget(controller));
    await tester.pumpAndSettle();

    // Long-press and select randomize
    await tester.longPress(find.byType(FractalRenderer));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Randomize'));
    await tester.pumpAndSettle();

    // Verify at least some params changed (randomization should affect something)
    bool anyChanged = false;
    for (final key in controller.params.keys) {
      if (controller.params[key] != initialParams[key]) {
        anyChanged = true;
        break;
      }
    }
    // Note: There's a small chance randomization produces the same values
    // but this is statistically unlikely with multiple parameters
    expect(anyChanged || controller.params.isEmpty, isTrue);
  });

  testWidgets('Context menu callbacks are invoked', (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final controller = FractalController(ModuleRegistry());
    bool controlsOpened = false;
    bool presetsOpened = false;
    bool exportOpened = false;

    await tester.pumpWidget(buildTestWidget(
      controller,
      onOpenControls: () => controlsOpened = true,
      onOpenPresets: () => presetsOpened = true,
      onOpenExport: () => exportOpened = true,
    ));
    await tester.pumpAndSettle();

    // Test controls callback
    await tester.longPress(find.byType(FractalRenderer));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open Controls'));
    await tester.pumpAndSettle();
    expect(controlsOpened, isTrue);

    // Test presets callback
    await tester.longPress(find.byType(FractalRenderer));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open Presets'));
    await tester.pumpAndSettle();
    expect(presetsOpened, isTrue);

    // Test export callback
    await tester.longPress(find.byType(FractalRenderer));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Export'));
    await tester.pumpAndSettle();
    expect(exportOpened, isTrue);
  });

  testWidgets('Gestures disabled prevents all interactions', (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final controller = FractalController(ModuleRegistry());
    final initialPan = controller.view.pan.clone();

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: controller,
        child: const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: FractalRenderer(gesturesEnabled: false),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Try to drag - should have no effect
    await tester.drag(find.byType(FractalRenderer), const Offset(40, 20));
    await tester.pump();

    expect(controller.view.pan.x, equals(initialPan.x));
    expect(controller.view.pan.y, equals(initialPan.y));
  });

  testWidgets('Pinch-to-zoom is smooth with interpolation', (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final controller = FractalController(ModuleRegistry());
    final zoomValues = <double>[];

    controller.addListener(() {
      zoomValues.add(controller.view.zoom);
    });

    await tester.pumpWidget(buildTestWidget(controller));
    await tester.pumpAndSettle();

    // Perform a gradual pinch
    final center = tester.getCenter(find.byType(FractalRenderer));
    final g1 = await tester.createGesture();
    final g2 = await tester.createGesture();

    await g1.down(center + const Offset(-30, 0));
    await g2.down(center + const Offset(30, 0));
    await tester.pump();

    // Move gradually
    for (int i = 1; i <= 5; i++) {
      await g1.moveTo(center + Offset(-30.0 - i * 8, 0));
      await g2.moveTo(center + Offset(30.0 + i * 8, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }

    await g1.up();
    await g2.up();
    await tester.pump();

    // Verify zoom changed progressively (smooth)
    expect(zoomValues.length, greaterThan(1));
    // Each zoom value should be reasonably close to the previous (no huge jumps)
    for (int i = 1; i < zoomValues.length; i++) {
      final ratio = zoomValues[i] / zoomValues[i - 1];
      expect(ratio, inInclusiveRange(0.5, 2.0)); // No crazy jumps
    }
  });

  testWidgets('Boundary rubber-banding clamps pan at positive edge',
      (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final controller = FractalController(ModuleRegistry());
    await tester.pumpWidget(buildTestWidget(controller));
    await tester.pumpAndSettle();

    // Huge drag should still clamp pan in controller bounds.
    await tester.drag(
      find.byType(FractalRenderer),
      const Offset(5000, 5000),
    );
    await tester.pumpAndSettle();

    expect(controller.view.pan.x, inInclusiveRange(-3.0, 3.0));
    expect(controller.view.pan.y, inInclusiveRange(-3.0, 3.0));
  });

  testWidgets('Boundary rubber-banding clamps pan at negative edge',
      (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final controller = FractalController(ModuleRegistry());
    await tester.pumpWidget(buildTestWidget(controller));
    await tester.pumpAndSettle();

    await tester.drag(
      find.byType(FractalRenderer),
      const Offset(-5000, -5000),
    );
    await tester.pumpAndSettle();

    expect(controller.view.pan.x, inInclusiveRange(-3.0, 3.0));
    expect(controller.view.pan.y, inInclusiveRange(-3.0, 3.0));
  });

  testWidgets('Mouse wheel zoom preserves targets inside controller bounds',
      (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final controller = FractalController(ModuleRegistry());
    await tester.pumpWidget(buildTestWidget(controller));
    await tester.pumpAndSettle();

    final center = tester.getCenter(find.byType(FractalRenderer));
    final targetZoom = 5e11;
    final scrollDeltaY = -math.log(targetZoom / controller.view.zoom) / 0.001;

    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: center,
        scrollDelta: Offset(0, scrollDeltaY),
        kind: PointerDeviceKind.mouse,
      ),
    );
    await tester.pumpAndSettle();

    expect(controller.view.zoom, closeTo(targetZoom, targetZoom * 1e-9));
  });

  testWidgets('Mouse wheel zoom clamps to max and min limits', (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final controller = FractalController(ModuleRegistry());
    await tester.pumpWidget(buildTestWidget(controller));
    await tester.pumpAndSettle();

    final center = tester.getCenter(find.byType(FractalRenderer));

    // Scroll up aggressively to zoom in (should clamp).
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: center,
        scrollDelta: const Offset(0, -100000),
        kind: PointerDeviceKind.mouse,
      ),
    );
    await tester.pumpAndSettle();
    expect(controller.view.zoom, lessThanOrEqualTo(1e12));

    // Scroll down aggressively to zoom out (should clamp).
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: center,
        scrollDelta: const Offset(0, 100000),
        kind: PointerDeviceKind.mouse,
      ),
    );
    await tester.pumpAndSettle();
    expect(controller.view.zoom, greaterThanOrEqualTo(1e-9));
  });

  for (final startZoom in [1e12, 9.9e11]) {
    testWidgets('Off-centre wheel keeps its focal point from $startZoom',
        (tester) async {
      final controller = FractalController(ModuleRegistry());
      controller.updateView(
        controller.view.copyWith(pan: Vector2.zero(), zoom: startZoom),
      );
      await tester.pumpWidget(buildTestWidget(controller));
      await tester.pumpAndSettle();

      const offset = Offset(100, 60);
      final n = offset / 300;
      final center = tester.getCenter(find.byType(FractalRenderer));
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: center + offset,
          scrollDelta: const Offset(0, -100),
          kind: PointerDeviceKind.mouse,
        ),
      );
      await tester.pumpAndSettle();

      final view = controller.view;
      expect(view.zoom, 1e12);
      expect(view.pan.x, closeTo(n.dx / startZoom - n.dx / 1e12, 1e-15));
      expect(view.pan.y, closeTo(n.dy / startZoom - n.dy / 1e12, 1e-15));
    });
  }

  testWidgets('Off-centre pinch-out at maximum zoom does not move pan',
      (tester) async {
    final controller = FractalController(ModuleRegistry());
    controller.updateView(
      controller.view.copyWith(pan: Vector2.zero(), zoom: 1e12),
    );
    await tester.pumpWidget(buildTestWidget(controller));
    await tester.pumpAndSettle();

    final renderer = find.byType(FractalRenderer);
    final detector = tester
        .widgetList<GestureDetector>(find.descendant(
            of: renderer, matching: find.byType(GestureDetector)))
        .firstWhere((widget) => widget.onScaleUpdate != null);
    final focal = tester.getCenter(renderer) + const Offset(100, 60);
    detector
        .onScaleStart!(ScaleStartDetails(focalPoint: focal, pointerCount: 2));
    detector.onScaleUpdate!(
        ScaleUpdateDetails(focalPoint: focal, pointerCount: 2, scale: 2));
    await tester.pump();

    expect(controller.view.zoom, 1e12);
    expect(controller.view.pan.x, closeTo(0, 1e-15));
    expect(controller.view.pan.y, closeTo(0, 1e-15));
    detector.onScaleEnd!(ScaleEndDetails());
    await tester.pumpAndSettle();
  });

  testWidgets('Rapid dual double-tap does not stack duplicate triggers',
      (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final controller = FractalController(ModuleRegistry());
    await tester.pumpWidget(buildTestWidget(controller));
    await tester.pumpAndSettle();

    final before = controller.view.zoom;

    // First double-tap.
    await tester.tap(find.byType(FractalRenderer));
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tap(find.byType(FractalRenderer));
    await tester.pump(const Duration(milliseconds: 40));

    // Immediate second double-tap attempt (should not instantly stack).
    await tester.tap(find.byType(FractalRenderer));
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tap(find.byType(FractalRenderer));
    await tester.pumpAndSettle();

    final after = controller.view.zoom;
    // Guard against duplicate rapid trigger: allow one step; reject multi-step jump.
    expect(after, greaterThan(before));
    expect(after, lessThanOrEqualTo(before * 3.0));
  });

  testWidgets('two-finger drag pans a 3D camera without tilt or zoom',
      (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final registry = ModuleRegistry();
    final controller = FractalController(registry);
    controller.selectModule(registry.byId('mandelbulb'), animate: false);

    await tester.pumpWidget(buildTestWidget(controller));
    await tester.pumpAndSettle();

    final initialPan = controller.view.pan;
    final initialRotation = controller.view.rotation;
    final initialZoom = controller.view.zoom;
    final center = tester.getCenter(find.byType(FractalRenderer));
    final g1 = await tester.createGesture(pointer: 1);
    final g2 = await tester.createGesture(pointer: 2);

    await g1.down(center + const Offset(-40, 0));
    await g2.down(center + const Offset(40, 0));
    await tester.pump();

    const drag = Offset(0, 36);
    await g1.moveTo(center + const Offset(-40, 0) + drag);
    await g2.moveTo(center + const Offset(40, 0) + drag);
    await tester.pump();

    expect(controller.view.pan.y, greaterThan(initialPan.y));
    expect(controller.view.rotation.x, closeTo(initialRotation.x, 1e-6));
    expect(controller.view.rotation.y, closeTo(initialRotation.y, 1e-6));
    expect(controller.view.rotation.z, closeTo(initialRotation.z, 1e-6));
    expect(controller.view.zoom, closeTo(initialZoom, 1e-6));

    await g1.up();
    await g2.up();
    await tester.pumpAndSettle();
  });

  testWidgets('3D horizontal pan follows the rotated camera-right axis',
      (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final registry = ModuleRegistry();
    final controller = FractalController(registry);
    controller.selectModule(registry.byId('mandelbulb'), animate: false);
    controller.updateView(
      controller.view.copyWith(rotation: Vector3(0, 0, math.pi / 2)),
    );

    await tester.pumpWidget(buildTestWidget(controller));
    await tester.pumpAndSettle();

    final initialPan = controller.view.pan;
    final center = tester.getCenter(find.byType(FractalRenderer));
    final g1 = await tester.createGesture(pointer: 11);
    final g2 = await tester.createGesture(pointer: 12);
    await g1.down(center + const Offset(0, -40));
    await g2.down(center + const Offset(0, 40));
    await tester.pump();
    const drag = Offset(36, 0);
    await g1.moveTo(center + const Offset(0, -40) + drag);
    await g2.moveTo(center + const Offset(0, 40) + drag);
    await tester.pump();

    expect(controller.view.pan.x, closeTo(initialPan.x, 1e-6));
    expect(controller.view.pan.y, greaterThan(initialPan.y));

    await g1.up();
    await g2.up();
    await tester.pumpAndSettle();
  });

  testWidgets('3D pan uses shader height for portrait scaling', (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final registry = ModuleRegistry();
    final controller = FractalController(registry);
    controller.selectModule(registry.byId('mandelbulb'), animate: false);
    await tester.pumpWidget(buildTestWidget(
      controller,
      surfaceSize: const Size(300, 600),
    ));
    await tester.pumpAndSettle();

    controller.updateView(
      controller.view.copyWith(
        pan: Vector2.zero(),
        zoom: 1,
        rotation: Vector3.zero(),
      ),
    );
    final initialPan = controller.view.pan;
    final initialZoom = controller.view.zoom;
    final size = tester.getSize(find.byType(FractalRenderer));
    final center = tester.getCenter(find.byType(FractalRenderer));
    final g1 = await tester.createGesture(pointer: 13);
    final g2 = await tester.createGesture(pointer: 14);
    await g1.down(center + const Offset(-40, 0));
    await g2.down(center + const Offset(40, 0));
    await tester.pump();
    const drag = Offset(0, 36);
    await g1.moveTo(center + const Offset(-40, 0) + drag);
    await g2.moveTo(center + const Offset(40, 0) + drag);
    await tester.pump();

    final expectedPanY = 36 * 6 / (size.height * math.max(initialZoom, 0.1));
    expect(controller.view.pan.y, closeTo(initialPan.y + expectedPanY, 1e-6));

    await g1.up();
    await g2.up();
    await tester.pumpAndSettle();
  });

  testWidgets('Mouse wheel zoom-out respects minimum clamp', (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final controller = FractalController(ModuleRegistry());
    await tester.pumpWidget(buildTestWidget(controller));
    await tester.pumpAndSettle();

    final center = tester.getCenter(find.byType(FractalRenderer));

    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: center,
        scrollDelta: const Offset(0, 500000),
        kind: PointerDeviceKind.mouse,
      ),
    );
    await tester.pumpAndSettle();

    expect(controller.view.zoom, inInclusiveRange(1e-9, 1e12));
  });

  testWidgets('Rotation lock prevents two-finger rotation updates',
      (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final controller = FractalController(ModuleRegistry());
    controller.setRotationLocked(true);

    await tester.pumpWidget(buildTestWidget(controller));
    await tester.pumpAndSettle();

    final initialZ = controller.view.rotation.z;
    final center = tester.getCenter(find.byType(FractalRenderer));

    final g1 = await tester.createGesture(pointer: 1);
    final g2 = await tester.createGesture(pointer: 2);

    await g1.down(center + const Offset(-40, 0));
    await g2.down(center + const Offset(40, 0));
    await tester.pump();

    // Twist the two pointers around center to simulate rotation.
    await g1.moveTo(center + const Offset(-20, -25));
    await g2.moveTo(center + const Offset(20, 25));
    await tester.pump();

    await g1.up();
    await g2.up();
    await tester.pumpAndSettle();

    expect(controller.view.rotation.z, equals(initialZ));
  });
}
