import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_fractals/core/services/diagnostics/app_logger_service.dart';
import 'package:vector_math/vector_math_64.dart';

import 'attractor_trajectory_settings.dart';
import 'deep_point.dart';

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

/// Restores a saved camera without enabling deep navigation yet.
///
/// When both saved coordinates are valid, use their nearest finite binary64
/// values and the optional [deepZoom] (already range-checked by the link codec).
/// Ignore incomplete or invalid deep data together, leaving the legacy view
/// usable. JSON values may be non-strings; those are invalid too.
FractalViewState restoreSavedView({
  required String moduleId,
  required double panX,
  required double panY,
  required double zoom,
  Object? deepX,
  Object? deepY,
  double? deepZoom,
}) {
  if (deepX != null || deepY != null) {
    final x = _parseSavedCoordinate(deepX);
    final y = _parseSavedCoordinate(deepY);
    if (x != null && y != null) {
      panX = x;
      panY = y;
      zoom = deepZoom ?? zoom;
    } else {
      AppLogger.instance.warn(
        'storage',
        'Ignored invalid saved deep centre; using legacy view',
        data: {'moduleId': moduleId},
      );
    }
  }
  return FractalViewState(
    pan: Vector2(panX, panY),
    zoom: zoom,
    rotation: Vector3.zero(),
  );
}

double? _parseSavedCoordinate(Object? text) {
  if (text is! String || text.trim() != text) return null;
  // Parse directly to binary64 to avoid rounding first on a guessed binary
  // grid: the persisted decimal contains no grid-size metadata.
  final value = double.tryParse(text);
  return value != null && value.isFinite ? value : null;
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
  final Vector2 _pan;

  /// The 2D centre in the complex plane, or a local offset from [deepAnchor]
  /// when one is set. Positive X moves right, positive Y moves down.
  /// Returns a defensive copy because [Vector2] is mutable.
  Vector2 get pan => Vector2.copy(_pan);

  /// An optional exact 2D anchor; the effective centre is this anchor plus [pan].
  final DeepPoint? deepAnchor;

  /// The current zoom/magnification level.
  ///
  /// - Values > 1.0 zoom in (magnify)
  /// - Values < 1.0 zoom out (shrink)
  /// - Value of 1.0 is the default view
  ///
  /// Controller updates currently clamp this to `1e-9` through `1e12`.
  /// An exact [deepAnchor] changes the centre's precision, not the zoom limit.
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
  /// The supplied vector instances are copied because [Vector2] and [Vector3]
  /// are mutable.
  FractalViewState({
    required Vector2 pan,
    required this.zoom,
    required Vector3 rotation,
    this.trajectory,
    this.deepAnchor,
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
        deepAnchor = null,
        _rotation = Vector3.zero();

  /// Returns the exact 2D centre with at least [bits] fractional bits.
  DeepPoint effectiveCenter(int bits) {
    RangeError.checkNotNegative(bits, 'bits');
    final anchor = deepAnchor;
    if (anchor == null) return DeepPoint.fromDouble(_pan.x, _pan.y, bits);
    return anchor
        .withBits(math.max(bits, anchor.bits))
        .translate(_pan.x, _pan.y);
  }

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
  /// Unspecified fields retain their original values. Set [clearDeepAnchor]
  /// to remove the anchor, even if a replacement [deepAnchor] is supplied.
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
    DeepPoint? deepAnchor,
    bool clearDeepAnchor = false,
  }) {
    return FractalViewState(
      pan: pan ?? _pan,
      zoom: zoom ?? this.zoom,
      rotation: rotation ?? _rotation,
      trajectory: clearTrajectory ? null : trajectory ?? this.trajectory,
      deepAnchor: clearDeepAnchor ? null : deepAnchor ?? this.deepAnchor,
    );
  }

  /// Unanchored views keep identity equality, as before deep anchors.
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      deepAnchor != null &&
          other is FractalViewState &&
          deepAnchor == other.deepAnchor &&
          _pan == other._pan &&
          zoom == other.zoom &&
          _rotation == other._rotation &&
          trajectory == other.trajectory;

  @override
  int get hashCode => deepAnchor == null
      ? identityHashCode(this)
      : Object.hash(_pan, zoom, _rotation, trajectory, deepAnchor);

  @override
  String toString() => 'FractalViewState(pan: $_pan, zoom: $zoom, '
      'rotation: $_rotation, trajectory: $trajectory, deepAnchor: $deepAnchor)';
}
