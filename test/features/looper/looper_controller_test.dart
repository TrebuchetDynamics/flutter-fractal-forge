import 'dart:math' as math;

import 'package:flutter_fractals/core/models/fractal_view_state.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/features/looper/looper_controller.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const a = LooperPose(
    x: 0,
    y: 0,
    z: 1,
    rotationX: 0,
    rotationY: 0,
    rotationZ: 0,
  );
  const b = LooperPose(
    x: 2,
    y: -2,
    z: 100,
    rotationX: 1,
    rotationY: 2,
    rotationZ: 3,
  );

  test('duration is capped to 15 seconds', () {
    final plan = _plan(a, b, const Duration(seconds: 99));

    expect(plan.duration, const Duration(seconds: 15));
    expect(plan.frameCount, 120);
  });

  test('poses move A to B and back', () {
    final plan = _plan(a, b, const Duration(seconds: 2));

    expect(plan.poseAtFrame(0).x, 0);
    expect(plan.poseAtFrame(plan.frameCount ~/ 2).x, closeTo(2, 0.3));
    expect(plan.poseAtFrame(plan.frameCount - 1).x, isNot(0));
  });

  test('export frames sample the full loop without duplicating A', () {
    final plan = _plan(a, b, const Duration(seconds: 2));
    final last = plan.poseAtFrame(plan.frameCount - 1);
    final expectedLast = plan
        .stateAtPhase(
          (plan.frameCount - 1) / plan.frameCount,
        )
        .pose;

    expect(last.x, closeTo(expectedLast.x, 1e-12));
    expect(last.x, isNot(0),
        reason: 'playback wraps to A; storing A twice pauses the loop seam');
  });

  test('camera eases into and out of waypoints', () {
    final plan = _plan(a, b, const Duration(seconds: 2));
    final beforeB = plan.stateAtPhase(0.495).pose;
    final afterB = plan.stateAtPhase(0.505).pose;

    expect((b.x - beforeB.x).abs(), lessThan(0.001));
    expect((afterB.x - b.x).abs(), lessThan(0.001));
    expect((math.log(b.z) - math.log(beforeB.z)).abs(), lessThan(0.001));
  });

  group('seamless zoom', () {
    LooperPlan seamless(Vector2 startPan, Vector2 endPan,
        {int crossfadePercent = 15}) {
      return LooperPlan(
        module: ModuleRegistry().byId('mandelbrot'),
        points: [
          LooperPoint(
              view: FractalViewState(
                  pan: startPan, zoom: 1, rotation: Vector3.zero()),
              params: {}),
          LooperPoint(
              view: FractalViewState(
                  pan: endPan, zoom: 1e6, rotation: Vector3.zero()),
              params: {}),
        ],
        duration: const Duration(seconds: 10),
        kind: LooperKind.seamlessZoom,
        crossfadePercent: crossfadePercent,
      );
    }

    test('geometric dive lasts the full timeline and never zooms out', () {
      final plan = seamless(Vector2.zero(), Vector2.zero());
      expect(plan.stateAtPhase(0.5).view.zoom / 1e3, closeTo(1, 1e-9));
      var previousZoom = 0.0;
      for (var sample = 0; sample <= 100; sample++) {
        final zoom = plan.stateAtPhase(sample / 100).view.zoom;
        expect(zoom, greaterThanOrEqualTo(previousZoom));
        previousZoom = zoom;
      }
      expect(previousZoom, 1e6);
      expect(plan.phaseAtFrame(plan.frameCount - 1), 1);
    });

    test('the fade layer is registered to the diving copy at every sample', () {
      final plan = seamless(Vector2(-0.63, -0.1), Vector2(-1.7549, 0.08));
      final a = plan.points.first;
      final b = plan.points.last;
      final copyScale = a.view.zoom / b.view.zoom;
      for (var i = 85; i <= 100; i++) {
        final dive = plan.stateAtPhase(i / 100).view;
        final overlay = plan.alignedStart(dive).view;
        // An off-centre feature in A and its corresponding point near B
        // should project onto the same pixel throughout the crossfade.
        final parentFeature = a.view.pan + Vector2(0.25, -0.125);
        final copyFeature =
            b.view.pan + (parentFeature - a.view.pan) * copyScale;
        final delta =
            (parentFeature - overlay.pan) * overlay.zoom -
            (copyFeature - dive.pan) * dive.zoom;
        expect(delta.length * 1080, lessThan(0.5));
        if (i < 100) expect(overlay.zoom, lessThan(a.view.zoom));
      }
      expect(plan.alignedStart(b.view), same(a));
    });

    test('the dive keeps its zoom anchor fixed at 1080 px', () {
      final start = Vector2(-0.6, -0.25);
      const end = -1.7549;
      for (final endPan in [start, Vector2(end, 0.03125)]) {
        final plan = seamless(start, endPan);
        final anchor = endPan + (endPan - start) / (plan.b.z / plan.a.z - 1);
        final startProjection = (anchor - start) * (1080 * plan.a.z);
        for (var sample = 0; sample <= 100; sample++) {
          final view = plan.stateAtPhase(sample / 100).view;
          final projected = (anchor - view.pan) * (1080 * view.zoom);
          expect((projected - startProjection).length, lessThan(0.5));
        }
        expect(plan.stateAtFrame(0), same(plan.points.first));
        expect(plan.stateAtFrame(plan.frameCount - 1), same(plan.points[1]));
      }
    });

    test('default blend is constrained to the last 15%; zero keeps B', () {
      final plan = seamless(Vector2.zero(), Vector2.zero());
      expect(plan.startOpacityAtPhase(0.85), 0);
      expect(plan.startOpacityAtPhase(0.925), closeTo(0.5, 1e-12));
      expect(plan.startOpacityAtPhase(1), 1);
      final exact =
          seamless(Vector2.zero(), Vector2.zero(), crossfadePercent: 0);
      expect(exact.startOpacityAtPhase(1), 0);
      expect(exact.stateAtFrame(exact.frameCount - 1).view.zoom, 1e6);
    });
  });

  test('resets saved poses and preview when fractal changes', () {
    final registry = ModuleRegistry();
    final fractal = FractalController(registry);
    final looper = LooperController(controller: fractal);
    addTearDown(() {
      looper.dispose();
      fractal.dispose();
    });

    looper.setAFromCurrent();
    fractal.updateZoom(2);
    looper.setBFromCurrent();
    looper.play();

    final next = registry.modules.firstWhere((m) => m.id != fractal.module.id);
    fractal.selectModule(next, animate: false);

    expect(looper.a, isNull);
    expect(looper.b, isNull);
    expect(looper.canLoop, isFalse);
    expect(looper.isPlaying, isFalse);
  });

  group('capturing a point stops an active preview', () {
    late FractalController fractal;
    late LooperController looper;

    setUp(() {
      fractal = FractalController(ModuleRegistry());
      looper = LooperController(controller: fractal);
      looper.setAFromCurrent();
      fractal.updateZoom(2);
      looper.setBFromCurrent();
      looper.play();
      expect(looper.isPlaying, isTrue);
    });

    tearDown(() {
      looper.dispose();
      fractal.dispose();
    });

    for (final (name, edit) in <(String, void Function(LooperController))>[
      ('Set A', (l) => l.setAFromCurrent()),
      ('Set B', (l) => l.setBFromCurrent()),
      (
        'Update C',
        (l) {
          l.addPointFromCurrent();
          l.play();
          l.setPointFromCurrent(2);
        }
      ),
      ('Add', (l) => l.addPointFromCurrent()),
    ]) {
      test(name, () {
        edit(looper);

        expect(looper.isPlaying, isFalse);
      });
    }
  });
}

LooperPlan _plan(LooperPose a, LooperPose b, Duration duration) {
  final module = ModuleRegistry().modules.first;
  return LooperPlan(
    module: module,
    points: [_point(a), _point(b)],
    duration: duration,
  );
}

LooperPoint _point(LooperPose pose) => LooperPoint(
      view: FractalViewState(
        pan: Vector2(pose.x, pose.y),
        zoom: pose.z,
        rotation: Vector3(pose.rotationX, pose.rotationY, pose.rotationZ),
      ),
      params: const {},
    );
