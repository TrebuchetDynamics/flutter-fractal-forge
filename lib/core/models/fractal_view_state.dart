import 'dart:math' as math;
import 'dart:ui';

import 'package:vector_math/vector_math_64.dart';
import 'attractor_trajectory_settings.dart';

/// Fits non-empty plane [bounds] in a non-empty [viewport] with 10% padding.
/// The 2D shader maps the viewport's shorter side to `1 / zoom` plane units.
FractalViewState fitPlaneBounds(Rect bounds, Size viewport) {
  final shortSide = viewport.shortestSide;
  final zoom = math.min(viewport.width / (shortSide * bounds.width),
      viewport.height / (shortSide * bounds.height));
  return FractalViewState(
    pan: Vector2(bounds.center.dx, bounds.center.dy),
    zoom: zoom / 1.1,
    rotation: Vector3.zero(),
  );
}

/// Represents the view/camera state for fractal rendering.
///
/// This class captures the user's navigation state within a fractal:
/// - For 2D fractals: pan offset and zoom level
/// - For 3D fractals: rotation angles and zoom level
///
/// [FractalViewState] is designed to be stored in presets and serialized,
/// allowing users to save and restore specific viewpoints.
///
/// {@category Models}
///
/// Example:
/// ```dart
/// final view = FractalViewState(
///   pan: Vector2(-0.5, 0.2),  // Offset from center
///   zoom: 3.0,                 // 3x magnification
///   rotation: Vector3.zero(), // No rotation (for 2D)
/// );
/// ```
class FractalViewState {
  /// The 2D pan offset from the fractal center.
  ///
  /// For 2D fractals, this determines which part of the complex plane
  /// is visible. Positive X moves right, positive Y moves down.
  ///
  /// Typical range: -3.0 to 3.0 for each axis.
  final Vector2 _pan;

  /// Returns a defensive copy because [Vector2] is mutable.
  Vector2 get pan => Vector2.copy(_pan);

  /// The current zoom/magnification level.
  ///
  /// - Values > 1.0 zoom in (magnify)
  /// - Values < 1.0 zoom out (shrink)
  /// - Value of 1.0 is the default view
  ///
  /// In controller updates, this is typically clamped to [1e-9, 1e12]
  /// to allow deep-zoom workflows.
  final double zoom;

  /// Explicit finite trajectory representation, or null for the legacy portrait.
  final OrbitTrajectorySettings? trajectory;

  /// The 3D rotation angles in radians.
  ///
  /// For 3D fractals like Mandelbulb, this controls the camera orientation:
  /// - x: Rotation around the X axis (pitch)
  /// - y: Rotation around the Y axis (yaw)
  /// - z: Rotation around the Z axis (roll)
  ///
  /// For 2D fractals, this is typically [Vector3.zero()].
  final Vector3 _rotation;

  /// Returns a defensive copy because [Vector3] is mutable.
  Vector3 get rotation => Vector3.copy(_rotation);

  /// Creates a [FractalViewState] with specific view parameters.
  ///
  /// All parameters are required to define a complete view state. The supplied
  /// vector instances are copied because [Vector2] and [Vector3] are mutable.
  FractalViewState({
    required Vector2 pan,
    required this.zoom,
    required Vector3 rotation,
    this.trajectory,
  })  : _pan = Vector2.copy(pan),
        _rotation = Vector3.copy(rotation);

  /// Creates the initial/default view state.
  ///
  /// Centers the view with no pan offset, 1x zoom, and no rotation.
  /// This is the starting point when a fractal is first loaded.
  FractalViewState.initial()
      : _pan = Vector2.zero(),
        zoom = 1.0,
        trajectory = null,
        _rotation = Vector3.zero();

  /// Compensates for the narrower horizontal field of a height-scaled 3D
  /// shader in portrait, without changing the recorded camera orientation.
  FractalViewState fitRayMarchedPortrait(Size viewport) {
    if (viewport.isEmpty ||
        !viewport.isFinite ||
        viewport.width >= viewport.height) {
      return this;
    }
    return copyWith(zoom: zoom * viewport.width / viewport.height);
  }

  /// Creates a copy of this view state with the given fields replaced.
  ///
  /// Unspecified fields retain their original values.
  ///
  /// Example:
  /// ```dart
  /// final zoomed = view.copyWith(zoom: view.zoom * 2);
  /// ```
  FractalViewState copyWith({
    Vector2? pan,
    double? zoom,
    Vector3? rotation,
    OrbitTrajectorySettings? trajectory,
    bool clearTrajectory = false,
  }) {
    return FractalViewState(
      pan: pan ?? _pan,
      zoom: zoom ?? this.zoom,
      rotation: rotation ?? _rotation,
      trajectory: clearTrajectory ? null : trajectory ?? this.trajectory,
    );
  }
}
