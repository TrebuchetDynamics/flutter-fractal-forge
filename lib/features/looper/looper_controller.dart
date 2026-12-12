import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_fractals/core/models/fractal_parameter.dart';
import 'package:flutter_fractals/core/models/fractal_view_state.dart';
import 'package:flutter_fractals/core/modules/fractal_module.dart';
import 'package:flutter_fractals/core/controllers/params/fractal_param_value_normalizer.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/features/renderer/policy/precision_ladder_policy.dart';
import 'looper_camera_sampler.dart';
import 'package:vector_math/vector_math_64.dart';

@immutable
class LooperPose {
  final double x;
  final double y;
  final double z;
  final double rotationX;
  final double rotationY;
  final double rotationZ;

  const LooperPose({
    required this.x,
    required this.y,
    required this.z,
    required this.rotationX,
    required this.rotationY,
    required this.rotationZ,
  });

  factory LooperPose.fromView(FractalViewState view) {
    final pan = view.pan;
    final rotation = view.rotation;
    return LooperPose(
      x: pan.x,
      y: pan.y,
      z: view.zoom,
      rotationX: rotation.x,
      rotationY: rotation.y,
      rotationZ: rotation.z,
    );
  }

  FractalViewState toView() => FractalViewState(
        pan: Vector2(x, y),
        zoom: z,
        rotation: Vector3(rotationX, rotationY, rotationZ),
      );

  static LooperPose lerp(LooperPose a, LooperPose b, double t) {
    final clamped = t.clamp(0.0, 1.0);
    final eased =
        clamped * clamped * clamped * (clamped * (clamped * 6 - 15) + 10);
    double mix(double start, double end, double amount) =>
        start + (end - start) * amount;
    return LooperPose(
      x: mix(a.x, b.x, eased),
      y: mix(a.y, b.y, eased),
      z: math.exp(mix(math.log(a.z), math.log(b.z), eased)),
      rotationX: mix(a.rotationX, b.rotationX, clamped),
      rotationY: mix(a.rotationY, b.rotationY, clamped),
      rotationZ: mix(a.rotationZ, b.rotationZ, clamped),
    );
  }
}

@immutable
class LooperPoint {
  final FractalViewState view;
  final Map<String, Object> params;

  LooperPoint({
    required this.view,
    required Map<String, Object> params,
  }) : params = Map.unmodifiable(params);

  factory LooperPoint.fromController(FractalController controller) {
    return LooperPoint(view: controller.view, params: controller.params);
  }

  LooperPose get pose => LooperPose.fromView(view);

  PrecisionLadderDecision precisionFor(FractalModule module) =>
      const PrecisionLadderPolicy().decide(
        moduleId: module.id,
        dimension: module.dimension,
        zoom: view.zoom,
        power: (params['power'] as num?)?.toDouble() ?? 2,
      );

  static LooperPoint lerp(
    FractalModule module,
    LooperPoint a,
    LooperPoint b,
    double t,
  ) {
    final clamped = t.clamp(0.0, 1.0);
    return LooperPoint(
      view: LooperPose.lerp(a.pose, b.pose, clamped).toView(),
      params: {
        for (final schema in module.parameters)
          schema.id: _lerpParam(
            schema,
            a.params[schema.id] ?? schema.defaultValue,
            b.params[schema.id] ?? schema.defaultValue,
            clamped,
          ),
      },
    );
  }

  static Object _lerpParam(
    FractalParameter schema,
    Object start,
    Object end,
    double t,
  ) {
    if (schema.type == FractalParamType.float && start is num && end is num) {
      return normalizeFractalParamValue(
        schema,
        start.toDouble() + (end.toDouble() - start.toDouble()) * t,
      );
    }
    if (schema.type == FractalParamType.integer && start is num && end is num) {
      return normalizeFractalParamValue(
        schema,
        (start.toDouble() + (end.toDouble() - start.toDouble()) * t).round(),
      );
    }
    if (schema.type == FractalParamType.enumeration) {
      return _lerpEnumParam(schema, start, end, t);
    }
    if (schema.type == FractalParamType.boolean) {
      return t < 0.5 ? start : end;
    }
    return t < 0.5 ? start : end;
  }

  static Object _lerpEnumParam(
    FractalParameter schema,
    Object start,
    Object end,
    double t,
  ) {
    if (start is num && end is num) {
      final mixed = start.toDouble() + (end.toDouble() - start.toDouble()) * t;
      Object best = schema.defaultValue;
      var bestDistance = double.infinity;
      for (final option in schema.options) {
        final value = option.value;
        if (value is! num) continue;
        final distance = (value.toDouble() - mixed).abs();
        if (distance < bestDistance) {
          best = value;
          bestDistance = distance;
        }
      }
      return normalizeFractalParamValue(schema, best);
    }
    return normalizeFractalParamValue(schema, t < 0.5 ? start : end);
  }
}

/// The camera path and seam used to play a loop.
enum LooperKind { keyframes, seamlessZoom }

class LooperPlan {
  static const Duration maxDuration = Duration(seconds: 15);
  static const Duration minDuration = Duration(seconds: 1);
  static const int exportFps = 8;

  /// The default and maximum lengths of the seam, as a percent of the period.
  static const int defaultCrossfadePercent = 15;
  static const int maxCrossfadePercent = 30;

  final FractalModule module;
  final List<LooperPoint> points;
  final Duration duration;
  final LooperKind kind;
  final int crossfadePercent;

  LooperPlan({
    required this.module,
    required List<LooperPoint> points,
    required Duration duration,
    this.kind = LooperKind.keyframes,
    int crossfadePercent = defaultCrossfadePercent,
  })  : crossfadePercent = crossfadePercent.clamp(0, maxCrossfadePercent),
        points = List.unmodifiable(points),
        duration = cappedDuration(duration);

  LooperPose get a => points.first.pose;
  LooperPose get b => points[1].pose;

  int get _baseFrameCount =>
      (duration.inMilliseconds * exportFps / 1000).round().clamp(2, 120);

  int get frameCount =>
      kind == LooperKind.seamlessZoom ? _seamlessPhases.length : _baseFrameCount;

  late final List<double> _seamlessPhases = _buildSeamlessPhases();

  List<double> _buildSeamlessPhases() {
    final steps = _baseFrameCount - 1;
    final fadeSteps = steps * crossfadePercent / 100;
    // Subdivide only near the seam when the usual export cadence would miss
    // most of a short fade. Keep at least 40 ms between samples so even the
    // half-duration GIF endpoint has a delay most players will honor (20 ms).
    final maxSplit = math.max(1, duration.inMilliseconds ~/ (40 * steps));
    final split =
        fadeSteps == 0 ? 1 : (3 / fadeSteps).ceil().clamp(1, maxSplit);
    final firstFine = steps - fadeSteps.ceil();
    return [
      for (var i = 0; i < firstFine; i++) i / steps,
      for (var i = 0; i <= (steps - firstFine) * split; i++)
        (firstFine + i / split) / steps,
    ];
  }

  LooperPose poseAtFrame(int frameIndex) => stateAtFrame(frameIndex).pose;

  LooperPoint stateAtFrame(int frameIndex) =>
      stateAtPhase(phaseAtFrame(frameIndex));

  /// Seamless zoom includes the composited endpoint; classic loops omit the
  /// duplicate start frame and let playback supply the wrap as before.
  double phaseAtFrame(int frameIndex) {
    final count = frameCount;
    final index = frameIndex.clamp(0, count - 1);
    return kind == LooperKind.seamlessZoom
        ? _seamlessPhases[index]
        : index / count;
  }

  /// Start-raster opacity in the last part of the seamless dive. Zero percent
  /// preserves the raw B endpoint for exact self-similar views.
  double startOpacityAtPhase(double phase) {
    if (kind != LooperKind.seamlessZoom || crossfadePercent == 0) return 0;
    final length = crossfadePercent / 100;
    if (phase >= 1) return 1;
    final t = ((phase - (1 - length)) / length).clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }

  /// Places A's parent shape at the same screen scale and position as B's
  /// copy during the fade. Apply the inverse A→B similarity to the diving
  /// camera, so both layers continue the zoom at the same rate up to the seam.
  LooperPoint alignedStart(FractalViewState diveView) {
    final start = points[0];
    final end = points[1].view;
    if (diveView == end) return start;
    final scale = start.view.zoom / end.zoom;
    return LooperPoint(
      view: start.view.copyWith(
        zoom: diveView.zoom * scale,
        pan: start.view.pan + (diveView.pan - end.pan) / scale,
      ),
      params: start.params,
    );
  }

  LooperPoint stateAtPhase(double phase) {
    if (points.length < 2) return points.first;
    if (kind == LooperKind.seamlessZoom) {
      if (phase <= 0) return points.first;
      if (phase >= 1) return points[1];
      final start = points[0];
      final end = points[1];
      final ratio = start.view.zoom / end.view.zoom;
      final zoom = math.exp(math.log(start.view.zoom) * (1 - phase) +
          math.log(end.view.zoom) * phase);
      // Solve camera pan in inverse zoom, not time: the same world anchor
      // projects to the same pixel at every sample. For concentric keys this
      // is B's center. For offset keys a nearby anchor is necessary to keep
      // the exact saved A and B compositions (B itself ends at screen center).
      final amount =
          ratio == 1 ? phase : (1 - start.view.zoom / zoom) / (1 - ratio);
      final interpolated = LooperPoint.lerp(module, start, end, phase);
      return LooperPoint(
        view: interpolated.view.copyWith(
          zoom: zoom,
          pan: start.view.pan + (end.view.pan - start.view.pan) * amount,
        ),
        params: interpolated.params,
      );
    }
    final wrapped = phase % 1.0;
    final scaled = wrapped * points.length;
    final index = scaled.floor().clamp(0, points.length - 1);
    final next = (index + 1) % points.length;
    return LooperPoint.lerp(
        module, points[index], points[next], scaled - index);
  }

  static Duration cappedDuration(Duration value) {
    if (value < minDuration) return minDuration;
    if (value > maxDuration) return maxDuration;
    return value;
  }
}

class LooperController extends ChangeNotifier {
  final FractalController controller;
  final bool Function()? exportIsBusy;

  /// Called before preview playback starts, so the owner can pause any other
  /// motion driver. Only one driver may write the camera at a time.
  final VoidCallback? onWillPlay;
  final List<LooperPoint> _points = [];
  Duration _duration = const Duration(seconds: 6);
  LooperKind _kind = LooperKind.keyframes;
  int _crossfadePercent = LooperPlan.defaultCrossfadePercent;
  double _previewStartOpacity = 0;
  Timer? _timer;
  late String _moduleId;

  LooperController({
    required this.controller,
    this.exportIsBusy,
    this.onWillPlay,
  }) {
    _moduleId = controller.module.id;
    controller.addListener(_resetIfModuleChanged);
  }

  List<LooperPoint> get points => List.unmodifiable(_points);
  LooperPose? get a => _points.isEmpty ? null : _points[0].pose;
  LooperPose? get b => _points.length < 2 ? null : _points[1].pose;
  Duration get duration => _duration;
  bool get isPlaying => _timer != null;

  /// The selected camera path. Extra keyframes are retained for classic loops.
  LooperKind get kind => _kind;

  /// Percent of the period spent blending back to A.
  int get crossfadePercent => _crossfadePercent;

  /// Blend weight of the pinned start raster in the current preview frame.
  double get previewStartOpacity => _previewStartOpacity;

  /// The seamless path is a camera move in a shader-backed plane.
  bool get supportsSeamlessZoom =>
      controller.module.dimension == FractalDimension.twoD &&
      controller.module.shaderAsset.isNotEmpty &&
      _points.take(2).every((point) => point.view.trajectory == null);

  bool get seamlessKeyframesNeedCpu => _points.take(2).any(
      (point) => point.precisionFor(controller.module).usesCpuRenderer);

  bool get canLoop =>
      _points.length >= 2 &&
      (_kind == LooperKind.keyframes ||
          (supportsSeamlessZoom &&
              !seamlessKeyframesNeedCpu &&
              _points[1].view.zoom > _points[0].view.zoom));

  /// Selects a path without replacing the captured points.
  void setKind(LooperKind value) {
    if (_kind == value) return;
    _stopPreviewForEdit();
    _kind = value;
    notifyListeners();
  }

  /// Sets the length of the fade, or zero to leave the seam untouched.
  void setCrossfadePercent(int value) {
    final clamped = value.clamp(0, LooperPlan.maxCrossfadePercent);
    if (_crossfadePercent == clamped) return;
    _stopPreviewForEdit();
    _crossfadePercent = clamped;
    notifyListeners();
  }

  /// Whether all saved keyframes have the same camera and parameters.
  bool get hasIdenticalKeyframes {
    if (!canLoop) return false;
    final first = _points.first;
    final pose = first.pose;
    return _points.skip(1).every((point) {
      final other = point.pose;
      return _sameValue(pose.x, other.x) &&
          _sameValue(pose.y, other.y) &&
          _sameValue(pose.z, other.z) &&
          _sameValue(pose.rotationX, other.rotationX) &&
          _sameValue(pose.rotationY, other.rotationY) &&
          _sameValue(pose.rotationZ, other.rotationZ) &&
          first.params.length == point.params.length &&
          first.params.entries.every(
              (entry) => _sameValue(entry.value, point.params[entry.key]));
    });
  }

  static bool _sameValue(Object a, Object? b) {
    if (a == b) return true;
    return a is num &&
        b is num &&
        a.isFinite &&
        b.isFinite &&
        (a - b).abs() <= 1e-9 * math.max(a.abs(), b.abs());
  }

  LooperPlan? get plan {
    if (!canLoop) return null;
    return LooperPlan(
      module: controller.module,
      points:
          _kind == LooperKind.seamlessZoom ? _points.sublist(0, 2) : _points,
      duration: _duration,
      kind: _kind,
      crossfadePercent: _crossfadePercent,
    );
  }

  static String labelForIndex(int index) {
    if (index >= 0 && index < 26) return String.fromCharCode(65 + index);
    return '${index + 1}';
  }

  void addPointFromCurrent() {
    _stopPreviewForEdit();
    _points.add(LooperPoint.fromController(controller));
    notifyListeners();
  }

  bool _isExporting = false;
  bool get isExporting => _isExporting;
  bool _disposed = false;

  bool get hasTrajectoryPoints =>
      controller.view.trajectory != null ||
      _points.any((point) => point.view.trajectory != null);

  bool get canRandomizePoints =>
      !_isExporting && !(exportIsBusy?.call() ?? false) && !hasTrajectoryPoints;

  void setExporting(bool value) {
    if (_disposed || _isExporting == value) return;
    _isExporting = value;
    notifyListeners();
  }

  bool randomizePoint(int index, {math.Random? random}) {
    // Only A/B may be created this way; optional points require explicit Add.
    if (!canRandomizePoints ||
        index < 0 ||
        index > _points.length ||
        (index == _points.length && index > 1)) return false;
    final anchor = index < _points.length
        ? _points[index]
        : _points.isEmpty
            ? LooperPoint.fromController(controller)
            : _points.last;
    return _commitRandomPoint(index, anchor, random ?? math.Random());
  }

  bool addRandomPoint({math.Random? random}) {
    if (!canRandomizePoints || !canLoop) return false;
    return _commitRandomPoint(
        _points.length, _points.last, random ?? math.Random());
  }

  bool _commitRandomPoint(int index, LooperPoint anchor, math.Random random) {
    final sampled = sampleLooperCamera(
        module: controller.module, anchor: anchor.view, random: random);
    if (sampled == null) return false;
    final before = anchor.pose;
    final after = LooperPose.fromView(sampled);
    if (before.x == after.x &&
        before.y == after.y &&
        before.z == after.z &&
        before.rotationX == after.rotationX &&
        before.rotationY == after.rotationY &&
        before.rotationZ == after.rotationZ) return false;

    // Commit once. Rejected/no-change samples never stop an active preview.
    _stopPreviewForEdit();
    _savePoint(index, LooperPoint(view: sampled, params: anchor.params));
    return true;
  }

  void setPointFromCurrent(int index) {
    if (index < 0 || index > _points.length) return;
    _stopPreviewForEdit();
    _savePoint(index, LooperPoint.fromController(controller));
  }

  void _savePoint(int index, LooperPoint point) {
    if (index == _points.length) {
      _points.add(point);
    } else {
      _points[index] = point;
    }
    notifyListeners();
  }

  void removePoint(int index) {
    if (index < 0 || index >= _points.length) return;
    _points.removeAt(index);
    if (isPlaying && hasIdenticalKeyframes) _stopPreviewForEdit();
    notifyListeners();
  }

  void setAFromCurrent() => setPointFromCurrent(0);

  void setBFromCurrent() => setPointFromCurrent(1);

  /// Uses the finder’s framing for B, keeping the fractal parameters of A.
  void setBFromMiniCopy(
      {required double x, required double y, required double zoom}) {
    if (_kind != LooperKind.seamlessZoom || _points.isEmpty) return;
    final start = _points.first;
    if (zoom <= start.view.zoom) return;
    _stopPreviewForEdit();
    _savePoint(
        1,
        LooperPoint(
          view: start.view.copyWith(pan: Vector2(x, y), zoom: zoom),
          params: start.params,
        ));
  }

  /// Replaces the loop for the current module without starting playback.
  void loadPlan(List<LooperPoint> points, Duration duration) {
    _stopPreviewForEdit();
    final module = controller.module;
    _moduleId = module.id;
    final linkedParams = controller.params;
    _points
      ..clear()
      ..addAll(points.map((point) => LooperPoint(
            view: point.view,
            params: {
              for (final schema in module.parameters)
                schema.id: normalizeFractalParamValue(
                  schema,
                  point.params[schema.id] ??
                      linkedParams[schema.id] ??
                      schema.defaultValue,
                ),
            },
          )));
    _duration = LooperPlan.cappedDuration(duration);
    _kind = LooperKind.keyframes;
    notifyListeners();
  }

  void setDuration(Duration duration) {
    _duration = LooperPlan.cappedDuration(duration);
    notifyListeners();
  }

  void togglePreview() => isPlaying ? stop() : play();

  void play() {
    if (!canLoop || isPlaying) return;
    onWillPlay?.call();
    _timer = Timer.periodic(const Duration(milliseconds: 33), _tick);
    notifyListeners();
  }

  /// A captured point is the frame on screen when the user taps. Stop the
  /// preview so it does not keep animating over the edited plan. The caller
  /// notifies listeners once, after the edit.
  void _stopPreviewForEdit() {
    _timer?.cancel();
    _timer = null;
    _previewStartOpacity = 0;
  }

  void stop() {
    _stopPreviewForEdit();
    notifyListeners();
  }

  void _resetIfModuleChanged() {
    final moduleId = controller.module.id;
    if (_moduleId == moduleId) return;
    _moduleId = moduleId;
    _points.clear();
    _kind = LooperKind.keyframes;
    _stopPreviewForEdit();
    notifyListeners();
  }

  void _tick(Timer timer) {
    final plan = this.plan;
    if (plan == null) return;

    // Timer.tick includes missed intervals, without coupling preview to the
    // adjustable wall clock. Preview and export sample the same stored plan.
    final elapsed = timer.tick * 33;
    final durationMs = plan.duration.inMilliseconds;
    final phase = (elapsed % durationMs) / durationMs;
    _previewStartOpacity = plan.startOpacityAtPhase(phase);
    final point = plan.stateAtPhase(phase);
    controller.loadState(
      params: point.params,
      view: point.view,
      transparentBackground: controller.transparentBackground,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    controller.removeListener(_resetIfModuleChanged);
    stop();
    super.dispose();
  }
}
