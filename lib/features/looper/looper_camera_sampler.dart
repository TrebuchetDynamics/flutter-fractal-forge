import 'dart:math' as math;

import 'package:flutter_fractals/core/controllers/input/fractal_view_input_bounds.dart';
import 'package:flutter_fractals/core/models/fractal_view_state.dart';
import 'package:flutter_fractals/core/modules/fractal_module.dart';
import 'package:vector_math/vector_math_64.dart';

/// Pure, bounded camera sampling. Never mutates a viewer or retries a sample.
///
/// Draw order is zoom, x, y, then (3D only) the two tilts.
FractalViewState? sampleLooperCamera({
  required FractalModule module,
  required FractalViewState anchor,
  required math.Random random,
}) {
  final view = anchor;
  if (view.trajectory != null ||
      !view.zoom.isFinite ||
      view.zoom < FractalViewInputBounds.minZoomForModule(module.id) ||
      view.zoom > FractalViewInputBounds.maxZoom ||
      view.pan.x < FractalViewInputBounds.minPan ||
      view.pan.x > FractalViewInputBounds.maxPan ||
      view.pan.y < FractalViewInputBounds.minPan ||
      view.pan.y > FractalViewInputBounds.maxPan ||
      !view.pan.x.isFinite ||
      !view.pan.y.isFinite ||
      !view.rotation.x.isFinite ||
      !view.rotation.y.isFinite ||
      !view.rotation.z.isFinite) {
    return null;
  }

  final rng = random;
  // x, y and zoom move on every module; 3D modules also tilt. The ranges are
  // wide enough to read as a new view but keep the anchor's subject in frame:
  // pan up to half a screen side and zoom between 0.5x and 2x.
  final zoomFactor = math.exp(math.log(looperMinZoomFactor) +
      rng.nextDouble() *
          (math.log(looperMaxZoomFactor) - math.log(looperMinZoomFactor)));
  final zoom = FractalViewInputBounds.normalizeZoom(
    candidate: view.zoom * zoomFactor,
    currentZoom: view.zoom,
    moduleId: module.id,
  );
  final jitter =
      math.min(looperMaxPanJitter / view.zoom, looperMaxPanJitterCap);
  final x = FractalViewInputBounds.normalizePanComponent(
    candidate: view.pan.x + (rng.nextDouble() * 2 - 1) * jitter,
    current: view.pan.x,
  );
  final y = FractalViewInputBounds.normalizePanComponent(
    candidate: view.pan.y + (rng.nextDouble() * 2 - 1) * jitter,
    current: view.pan.y,
  );
  var rotation = view.rotation.clone();
  if (module.dimension == FractalDimension.threeD) {
    rotation = Vector3(
      rotation.x + (rng.nextDouble() * 2 - 1) * looperMaxTilt,
      rotation.y + (rng.nextDouble() * 2 - 1) * looperMaxTilt,
      rotation.z,
    );
  }

  return view.copyWith(zoom: zoom, pan: Vector2(x, y), rotation: rotation);
}

/// Sampling bounds, shared with tests.
const double looperMinZoomFactor = 0.5;
const double looperMaxZoomFactor = 2.0;
const double looperMaxPanJitter = 0.5;
const double looperMaxPanJitterCap = 0.75;
const double looperMaxTilt = math.pi / 6;
