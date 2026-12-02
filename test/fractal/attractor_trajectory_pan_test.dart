import 'dart:ui';

import 'package:flutter_fractals/core/models/fractal_view_state.dart';
import 'package:flutter_fractals/core/modules/attractor_trajectory.dart';
import 'package:flutter_fractals/features/renderer/widgets/canvas/attractor_trajectory_canvas.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart';

void main() {
  const size = Size(400, 300);
  final center = size.center(Offset.zero);
  final initial = FractalViewState.initial();
  final trajectory = AttractorTrajectoryModel.generate(
    OrbitTrajectorySettings.defaultsForOrNull('lorenz_2d')!,
  );

  Rect paintBounds(FractalViewState view) {
    final canvas = _PathRecordingCanvas();
    AttractorTrajectoryPainter(
      trajectory: trajectory,
      view: view,
      colorScheme: 0,
      transparentBackground: false,
      glowEnabled: false,
      glowSigma: 1,
      glowIntensity: 0,
      kaleidoscopeEnabled: false,
      kaleidoscopeSectors: 8,
      kaleidoscopeMirror: true,
      kaleidoscopeRotation: 0,
      kaleidoscopeMirrorMode: 0,
    ).paint(canvas, size);
    return canvas.paths
        .map((path) => path.getBounds())
        .reduce((extent, bounds) => extent.expandToInclude(bounds));
  }

  for (final (direction, drag) in [
    ('right', const Offset(100, 0)),
    ('down', const Offset(0, 100)),
  ]) {
    test('dragging $direction moves the trajectory by 100 screen pixels', () {
      final view = initial.copyWith(zoom: 2);
      final pixelsPerUnit = size.shortestSide * view.zoom;
      final dragged = view.copyWith(
        pan: Vector2(-drag.dx / pixelsPerUnit, -drag.dy / pixelsPerUnit),
      );
      _expectBounds(paintBounds(dragged), paintBounds(view).shift(drag));
    });
  }

  test('zooming to 2x scales the trajectory around an off-center focal point',
      () {
    const focal = Offset(275, 100);
    const targetZoom = 2.0;
    final delta = focal - center;
    final n = Vector2(delta.dx, delta.dy) / size.shortestSide;
    final zoomed = initial.copyWith(
      zoom: targetZoom,
      pan: initial.pan + n / initial.zoom - n / targetZoom,
    );
    final before = paintBounds(initial);
    _expectBounds(
      paintBounds(zoomed),
      Rect.fromPoints(
        focal + (before.topLeft - focal) * 2,
        focal + (before.bottomRight - focal) * 2,
      ),
    );
  });

  test('the default trajectory is centered and fits at 84 percent', () {
    final bounds = paintBounds(initial);
    expect(bounds.center.dx, closeTo(center.dx, 1));
    expect(bounds.center.dy, closeTo(center.dy, 1));
    expect(bounds.height, closeTo(size.height * 0.84, 1));
    expect(bounds.width, lessThanOrEqualTo(size.width * 0.84 + 1));
  });
}

void _expectBounds(Rect actual, Rect expected) {
  expect(actual.left, closeTo(expected.left, 1), reason: 'left edge');
  expect(actual.top, closeTo(expected.top, 1), reason: 'top edge');
  expect(actual.right, closeTo(expected.right, 1), reason: 'right edge');
  expect(actual.bottom, closeTo(expected.bottom, 1), reason: 'bottom edge');
}

class _PathRecordingCanvas implements Canvas {
  final paths = <Path>[];

  @override
  void drawPath(Path path, Paint paint) => paths.add(path);

  @override
  dynamic noSuchMethod(Invocation invocation) {}
}
