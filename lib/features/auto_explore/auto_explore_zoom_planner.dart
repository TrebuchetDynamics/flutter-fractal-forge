import 'dart:math';

import 'package:fractal_engine_bridge/fractal_engine_bridge.dart'
    show MandelbrotCopy;
import 'package:flutter_fractals/core/controllers/input/fractal_view_input_bounds.dart';
import 'package:flutter_fractals/features/renderer/policy/precision_ladder_policy.dart';

/// A row-major frame sample with one brightness value in [0, 1] per cell.
class AutoExploreFrameSample {
  static const double uniformVarianceThreshold = 0.0001;
  // Slightly more than one step of 8-bit greyscale (1 / 255).
  static const double _brightnessTolerance = 0.004;
  static const int _regionSize = 4;
  // Summing the same brightness values in a different order can round the
  // variance differently. Treat differences at that scale as ties.
  static const double _varianceTieTolerance = 1e-14;

  final int width;
  final int height;
  final List<double> brightness;

  AutoExploreFrameSample({
    required this.width,
    required this.height,
    required List<double> brightness,
  })  : assert(width > 0 && height > 0),
        assert(brightness.length == width * height),
        brightness = List.unmodifiable(brightness);

  /// Population variance of the brightness values across the entire frame.
  late final double brightnessVariance = _variance(0, 0, width, height);

  /// Largest share of cells within 0.004 of a sampled brightness value.
  late final double dominantValueShare = _dominantValueShare();

  bool get isUniform => brightnessVariance < uniformVarianceThreshold;

  double _dominantValueShare() {
    final sorted = brightness.toList()..sort();
    var low = 0;
    var high = 0;
    var most = 0;
    for (final value in sorted) {
      while (value - sorted[low] > _brightnessTolerance) {
        low++;
      }
      while (high < sorted.length &&
          sorted[high] - value <= _brightnessTolerance) {
        high++;
      }
      most = max(most, high - low);
    }
    return most / sorted.length;
  }

  /// The most detailed region's centre, in shorter-side units from frame centre.
  /// Positive y points down, as in the renderer's 2D gesture mapping.
  ({double x, double y})? detailTarget() {
    if (isUniform) return null;

    var bestScore = -1.0;
    var bestDistance = double.infinity;
    ({double x, double y})? best;
    final scale = min(width, height);
    for (var top = 0; top < height; top += _regionSize) {
      final bottom = min(top + _regionSize, height);
      for (var left = 0; left < width; left += _regionSize) {
        final right = min(left + _regionSize, width);
        final score = _variance(left, top, right, bottom);
        final x = (left + right - width) / 2;
        final y = (top + bottom - height) / 2;
        final distance = x * x + y * y;
        final scoreDelta = score - bestScore;
        if (scoreDelta > _varianceTieTolerance ||
            (scoreDelta.abs() <= _varianceTieTolerance &&
                distance < bestDistance)) {
          bestScore = score;
          bestDistance = distance;
          best = (x: x / scale, y: y / scale);
        }
      }
    }
    return best;
  }

  double _variance(int left, int top, int right, int bottom) {
    var sum = 0.0;
    var sumSquares = 0.0;
    final count = (right - left) * (bottom - top);
    for (var y = top; y < bottom; y++) {
      for (var x = left; x < right; x++) {
        final value = brightness[y * width + x];
        sum += value;
        sumSquares += value * value;
      }
    }
    final mean = sum / count;
    return max(0.0, sumSquares / count - mean * mean);
  }
}

/// Auto-zoom configuration.
class AutoExploreConfig {
  static const double defaultMinZoom = 0.2;
  static const double defaultMaxZoom = 1e12;

  /// Minimum and maximum zoom targets for the auto cycle.
  final double minZoom;
  final double maxZoom;

  /// Peak zoom target starts from: baseZoom * [cycleMaxMultiplier], then gets
  /// clamped by smart precision limits per fractal module.
  final double cycleMaxMultiplier;

  /// Maximum zoom span per leg in log10 decades (e.g. 3.0 => up to 1000x).
  final double maxLegSpanDecades;

  /// Precision headroom under policy threshold to avoid probing unstable edges.
  final double precisionHeadroom;

  /// Duration for each zoom leg (in or out).
  final Duration travelDuration;

  /// Maximum multiplier for duration scaling on very large zoom spans.
  final double maxDurationScale;

  const AutoExploreConfig({
    this.minZoom = defaultMinZoom,
    this.maxZoom = defaultMaxZoom,
    this.cycleMaxMultiplier = 120.0,
    this.maxLegSpanDecades = 3.2,
    this.precisionHeadroom = 0.92,
    this.travelDuration = const Duration(milliseconds: 9000),
    this.maxDurationScale = 4.0,
  });
}

/// Speed bounds used by auto-explore playback.
///
/// Dart's [double.clamp] treats NaN as the upper bound. For playback speed,
/// invalid telemetry or UI state should fall back to neutral 1.0x instead of
/// silently selecting the fastest supported speed.
class AutoExploreSpeed {
  static const double min = 0.5;
  static const double neutral = 1.0;
  static const double max = 3.0;

  const AutoExploreSpeed._();

  static const int sliderDivisions = 25;

  static double normalize(double speed) {
    if (!speed.isFinite) return neutral;
    return speed.clamp(min, max);
  }
}

/// Relative epsilon used to ignore tiny user zoom corrections.
///
/// Values at or above 1.0 invert the lower comparison bound and make zoom-out
/// corrections undetectable. Keep normalization explicit so correction replay
/// tests can distinguish real deadbands from malformed inputs.
class AutoExploreRelativeEpsilon {
  static const double defaultValue = 1e-4;

  const AutoExploreRelativeEpsilon._();

  static double normalize(double epsilon) {
    if (!epsilon.isFinite || epsilon < 0.0 || epsilon >= 1.0) {
      return defaultValue;
    }
    return epsilon;
  }
}

/// Direction inferred from a user zoom correction.
class AutoExploreCorrectionDecision {
  static const double defaultRelativeEpsilon =
      AutoExploreRelativeEpsilon.defaultValue;

  /// Null means the correction is inside the deadband and should preserve the
  /// current auto-explore direction.
  final bool? zoomingInOverride;

  const AutoExploreCorrectionDecision._(this.zoomingInOverride);

  bool get changedDirection => zoomingInOverride != null;

  bool resolve({required bool currentZoomingIn}) =>
      zoomingInOverride ?? currentZoomingIn;

  factory AutoExploreCorrectionDecision.fromZooms({
    required double currentZoom,
    required double previousZoom,
    double relativeEpsilon = defaultRelativeEpsilon,
  }) {
    if (!_isUsableZoomSample(currentZoom) ||
        !_isUsableZoomSample(previousZoom)) {
      return const AutoExploreCorrectionDecision._(null);
    }

    final epsilon = AutoExploreRelativeEpsilon.normalize(relativeEpsilon);
    if (currentZoom > previousZoom * (1.0 + epsilon)) {
      return const AutoExploreCorrectionDecision._(true);
    }
    if (currentZoom < previousZoom * (1.0 - epsilon)) {
      return const AutoExploreCorrectionDecision._(false);
    }
    return const AutoExploreCorrectionDecision._(null);
  }

  static bool _isUsableZoomSample(double zoom) => zoom.isFinite && zoom > 0.0;
}

/// Replayable result of adopting a user-selected zoom into auto-explore.
///
/// The service stores several state fields while timers are active. Keeping the
/// zoom comparison and direction decision pure makes the hidden fallback order
/// testable: prefer the interaction-start zoom, otherwise the last correction
/// sample, otherwise the current zoom.
class AutoExploreZoomAdoption {
  final double currentZoom;
  final double previousZoom;
  final bool zoomingIn;
  final AutoExploreCorrectionDecision correctionDecision;

  const AutoExploreZoomAdoption({
    required this.currentZoom,
    required this.previousZoom,
    required this.zoomingIn,
    required this.correctionDecision,
  });

  factory AutoExploreZoomAdoption.fromSamples({
    required AutoExploreZoomBounds bounds,
    required double currentZoom,
    required double? referenceZoom,
    required double? lastCorrectionZoom,
    required bool wasZoomingIn,
  }) {
    final current = bounds.clamp(currentZoom);
    final previous = bounds.clamp(
      referenceZoom ?? lastCorrectionZoom ?? current,
    );
    final decision = AutoExploreCorrectionDecision.fromZooms(
      currentZoom: current,
      previousZoom: previous,
    );

    return AutoExploreZoomAdoption(
      currentZoom: current,
      previousZoom: previous,
      zoomingIn: decision.resolve(currentZoomingIn: wasZoomingIn),
      correctionDecision: decision,
    );
  }
}

/// Precision headroom used to keep auto-explore below renderer fallback edges.
///
/// Values above 1.0 would push candidates past the module precision threshold;
/// non-finite values must not rely on [double.clamp] because NaN clamps to the
/// upper bound and would silently promote targets to max zoom.
class AutoExplorePrecisionHeadroom {
  static const double neutral = 1.0;

  const AutoExplorePrecisionHeadroom._();

  static double normalize(double headroom) {
    if (!headroom.isFinite || headroom <= 0.0) return neutral;
    return headroom.clamp(0.0, neutral);
  }
}

/// Cycle shape used by auto-explore target planning.
///
/// Invalid multipliers or span limits can otherwise turn zoom-out floors into
/// max zooms or collapse peak candidates into NaN/minimum zooms. Keeping the
/// cycle shape explicit makes candidate planning replayable from config alone.
class AutoExploreCycleShape {
  final double cycleMaxMultiplier;
  final double maxLegSpanDecades;

  const AutoExploreCycleShape({
    required this.cycleMaxMultiplier,
    required this.maxLegSpanDecades,
  });

  factory AutoExploreCycleShape.fromConfig(AutoExploreConfig config) {
    return AutoExploreCycleShape(
      cycleMaxMultiplier: _finiteAtLeastNeutralOrDefault(
        config.cycleMaxMultiplier,
        const AutoExploreConfig().cycleMaxMultiplier,
      ),
      maxLegSpanDecades: _finiteNonNegativeOrDefault(
        config.maxLegSpanDecades,
        const AutoExploreConfig().maxLegSpanDecades,
      ),
    );
  }

  double get maxLegSpanRatio => pow(10.0, maxLegSpanDecades).toDouble();

  static double _finiteAtLeastNeutralOrDefault(double value, double fallback) {
    return value.isFinite && value >= 1.0 ? value : fallback;
  }

  static double _finiteNonNegativeOrDefault(double value, double fallback) {
    return value.isFinite && value >= 0.0 ? value : fallback;
  }
}

/// Duration scaling used by auto-explore zoom legs.
///
/// Invalid scale factors can otherwise flow into [double.round], where NaN or
/// infinity throws instead of producing a replayable fallback duration.
class AutoExploreDurationScale {
  static const double neutral = 1.0;

  const AutoExploreDurationScale._();

  static double normalize(double scale) {
    if (!scale.isFinite || scale < neutral) return neutral;
    return scale;
  }
}

/// Converts a zoom span into a normalized duration scale.
///
/// A leg reaches the configured maximum duration scale after this many log10
/// decades. Keeping the threshold named makes the cinematic timing assumption
/// replayable instead of burying `1.6` in duration planning.
class AutoExploreZoomSpanScale {
  static const double maxScaleSpanDecades = 1.6;

  const AutoExploreZoomSpanScale._();

  static double normalized(double spanDecades) {
    if (!spanDecades.isFinite || spanDecades <= 0.0) return 0.0;
    return (spanDecades / maxScaleSpanDecades).clamp(0.0, 1.0);
  }
}

/// Converts zoom-span scaling into a positive, finite leg duration.
///
/// This keeps duration planning replayable even when a finite-but-huge config
/// value overflows during multiplication before [double.round].
class AutoExploreLegDuration {
  // Dart Duration stores microseconds in a signed 64-bit field. Millisecond
  // candidates above this can overflow into negative durations after the
  // milliseconds-to-microseconds conversion.
  static const int _maxSafeDurationMilliseconds = 9223372036854;

  const AutoExploreLegDuration._();

  static int milliseconds({
    required Duration baseDuration,
    required double scale,
    required double speed,
  }) {
    final safeBaseMs = _safeBaseMilliseconds(baseDuration.inMilliseconds);
    if (safeBaseMs <= 0) return 1;

    final scaledMs = _finitePositiveRoundOrFallback(
      safeBaseMs * scale,
      fallback: safeBaseMs,
    );
    return max(
      1,
      _finitePositiveRoundOrFallback(
        scaledMs / AutoExploreSpeed.normalize(speed),
        fallback: safeBaseMs,
      ),
    );
  }

  static int _safeBaseMilliseconds(int baseMs) {
    if (baseMs <= 0) return 1;
    return min(baseMs, _maxSafeDurationMilliseconds);
  }

  static int _finitePositiveRoundOrFallback(
    double value, {
    required int fallback,
  }) {
    if (!value.isFinite ||
        value <= 0.0 ||
        value > _maxSafeDurationMilliseconds) {
      return fallback;
    }
    return value.round();
  }
}

/// Replayable progress for one auto-explore animation frame.
///
/// Timer-driven service code counts frames imperatively. Keeping the frame to
/// [0, 1] progress conversion pure makes off-by-one and overrun behavior
/// testable without relying on wall-clock timer order.
class AutoExploreFrameProgress {
  final int frame;
  final int totalFrames;

  const AutoExploreFrameProgress({
    required this.frame,
    required this.totalFrames,
  }) : assert(totalFrames > 0, 'totalFrames must be positive');

  double get raw {
    if (frame <= 0) return 0.0;
    return (frame / totalFrames).clamp(0.0, 1.0);
  }

  bool get reachedEnd => raw >= 1.0;
}

/// Replayable frame timing for one auto-explore zoom animation.
///
/// The service animates with a fixed frame cadence; exposing the sanitized
/// start/end zooms, duration, and frame count keeps timer-driven behavior
/// characterizable without relying on wall-clock order in service tests.
class AutoExploreFrameTiming {
  final Duration duration;
  final Duration frameInterval;

  const AutoExploreFrameTiming({
    required this.duration,
    required this.frameInterval,
  }) : assert(frameInterval > Duration.zero, 'frameInterval must be positive');

  int get totalFrames {
    final frameMicros = frameInterval.inMicroseconds;
    if (frameMicros <= 0) return 1;
    return max(1, (duration.inMicroseconds / frameMicros).round());
  }
}

class AutoExploreElapsedProgress {
  final Duration elapsed;
  final Duration duration;

  const AutoExploreElapsedProgress({
    required this.elapsed,
    required this.duration,
  });

  double get raw {
    final durationMicros = duration.inMicroseconds;
    if (durationMicros <= 0) return 1.0;
    final elapsedMicros = elapsed.inMicroseconds;
    if (elapsedMicros <= 0) return 0.0;
    return (elapsedMicros / durationMicros).clamp(0.0, 1.0);
  }

  bool get reachedEnd => raw >= 1.0;
}

/// Replayable frame timing and zoom endpoints for one auto-explore animation.
class AutoExploreZoomAnimationPlan {
  static const Duration defaultFrameInterval = Duration(milliseconds: 16);

  final double startZoom;
  final double endZoom;
  final Duration duration;
  final Duration frameInterval;

  const AutoExploreZoomAnimationPlan({
    required this.startZoom,
    required this.endZoom,
    required this.duration,
    this.frameInterval = defaultFrameInterval,
  }) : assert(frameInterval > Duration.zero, 'frameInterval must be positive');

  AutoExploreFrameTiming get frameTiming => AutoExploreFrameTiming(
        duration: duration,
        frameInterval: frameInterval,
      );

  int get totalFrames => frameTiming.totalFrames;

  AutoExploreFrameProgress progressForFrame(int frame) {
    return AutoExploreFrameProgress(
      frame: frame,
      totalFrames: totalFrames,
    );
  }

  AutoExploreElapsedProgress progressForElapsed(Duration elapsed) {
    return AutoExploreElapsedProgress(
      elapsed: elapsed,
      duration: duration,
    );
  }

  double interpolate(double t) {
    return AutoExploreZoomInterpolation.interpolate(
      startZoom: startZoom,
      endZoom: endZoom,
      t: t,
    );
  }
}

/// Zoom bounds used by auto-explore planning.
///
/// Dart's [double.clamp] treats NaN as the upper bound, which would turn a
/// corrupted/uninitialized zoom reading into an extreme deep-zoom target.
/// Keep sanitization explicit so candidate planning remains replayable.
class AutoExploreZoomBounds {
  final double minZoom;
  final double maxZoom;

  const AutoExploreZoomBounds({
    required this.minZoom,
    required this.maxZoom,
  });

  factory AutoExploreZoomBounds.fromConfig(AutoExploreConfig config) {
    final configuredMin = _positiveFiniteOrDefault(
      config.minZoom,
      AutoExploreConfig.defaultMinZoom,
    );
    final configuredMax = _positiveFiniteOrDefault(
      config.maxZoom,
      AutoExploreConfig.defaultMaxZoom,
    );

    return AutoExploreZoomBounds(
      minZoom: min(configuredMin, configuredMax),
      maxZoom: max(configuredMin, configuredMax),
    );
  }

  static double _positiveFiniteOrDefault(double value, double fallback) {
    return value.isFinite && value > 0.0 ? value : fallback;
  }

  double clamp(double zoom) {
    if (zoom.isNaN) return minZoom;
    return zoom.clamp(minZoom, maxZoom);
  }
}

/// Replayable zoom-span math for positive, finite zoom endpoints.
///
/// Computing the ratio before taking the logarithm can overflow for valid deep
/// zoom bounds (for example `1e308 / 0.2`). Use log-space subtraction so huge
/// but finite legs still scale duration instead of looking like malformed data.
class AutoExploreZoomSpan {
  const AutoExploreZoomSpan._();

  static double decades({
    required double startZoom,
    required double endZoom,
  }) {
    final low = min(startZoom, endZoom);
    final high = max(startZoom, endZoom);
    if (low <= 0.0 || high <= low) return 0.0;

    final span = (log(high) - log(low)) / ln10;
    return span.isFinite && span > 0.0 ? span : 0.0;
  }
}

/// Sanitized zoom leg used for replayable duration/interpolation math.
class AutoExploreZoomLeg {
  final double startZoom;
  final double endZoom;

  const AutoExploreZoomLeg({
    required this.startZoom,
    required this.endZoom,
  });

  factory AutoExploreZoomLeg.fromBounds({
    required AutoExploreZoomBounds bounds,
    required double startZoom,
    required double endZoom,
  }) {
    return AutoExploreZoomLeg(
      startZoom: bounds.clamp(startZoom),
      endZoom: bounds.clamp(endZoom),
    );
  }

  double get spanDecades => AutoExploreZoomSpan.decades(
        startZoom: startZoom,
        endZoom: endZoom,
      );

  double interpolate(double t) {
    return AutoExploreZoomInterpolation.interpolate(
      startZoom: startZoom,
      endZoom: endZoom,
      t: t,
    );
  }
}

/// Numerically stable geometric interpolation for positive zoom legs.
class AutoExploreZoomInterpolation {
  const AutoExploreZoomInterpolation._();

  static double interpolate({
    required double startZoom,
    required double endZoom,
    required double t,
  }) {
    final progress = t.isNaN ? 0.0 : t.clamp(0.0, 1.0);
    if (progress <= 0.0) return startZoom;
    if (progress >= 1.0) return endZoom;

    final interpolated = exp(
      log(startZoom) + (log(endZoom) - log(startZoom)) * progress,
    );
    if (interpolated.isFinite) return interpolated;
    return progress < 0.5 ? startZoom : endZoom;
  }
}

/// Replayable peak candidate data for one auto-explore cycle step.
class AutoExplorePeakZoomCandidates {
  final double baseZoom;
  final double minProgressZoom;
  final double configuredPeakZoom;
  final double spanLimitedPeakZoom;
  final double hardMaxZoom;

  const AutoExplorePeakZoomCandidates({
    required this.baseZoom,
    required this.minProgressZoom,
    required this.configuredPeakZoom,
    required this.spanLimitedPeakZoom,
    required this.hardMaxZoom,
  });

  double get desiredPeakZoom => min(configuredPeakZoom, spanLimitedPeakZoom);

  /// The 1.25x progress nudge is a preference, not permission to violate the
  /// configured per-leg span cap or module precision hard maximum.
  double get cappedMinimumProgressZoom => min(minProgressZoom, desiredPeakZoom);

  /// Desired peak after applying the renderer precision hard maximum.
  double get precisionCappedDesiredZoom => min(desiredPeakZoom, hardMaxZoom);

  /// True when the progress nudge had to yield to the configured span cap.
  bool get minimumProgressCappedBySpan => minProgressZoom > desiredPeakZoom;

  /// True when renderer precision, not cycle shape, decides the final peak.
  bool get precisionLimited =>
      hardMaxZoom < desiredPeakZoom || hardMaxZoom < cappedMinimumProgressZoom;

  double get resolvedPeakZoom => min(
        max(cappedMinimumProgressZoom, precisionCappedDesiredZoom),
        hardMaxZoom,
      );
}

/// Replayable floor candidate data for one auto-explore cycle step.
///
/// Zoom-out floors are constrained by the same per-leg span cap as zoom-in
/// peaks. Because a floor moves toward lower zoom values, the span-limited
/// candidate is the highest allowed floor, not the lowest.
class AutoExploreFloorZoomCandidates {
  final double baseZoom;
  final double configuredFloorZoom;
  final double spanLimitedFloorZoom;

  const AutoExploreFloorZoomCandidates({
    required this.baseZoom,
    required this.configuredFloorZoom,
    required this.spanLimitedFloorZoom,
  });

  double get resolvedFloorZoom =>
      max(configuredFloorZoom, spanLimitedFloorZoom);

  /// True when the contextual cycle floor had to yield to the per-leg span cap.
  bool get floorCappedBySpan => configuredFloorZoom < spanLimitedFloorZoom;
}

/// Replayable target range for one auto-explore cycle step.
class AutoExploreZoomTargetRange {
  static const double collapseEpsilon = 1e-9;

  final double peakZoom;
  final double floorZoom;

  const AutoExploreZoomTargetRange({
    required this.peakZoom,
    required this.floorZoom,
  }) : assert(floorZoom <= peakZoom, 'floorZoom must not exceed peakZoom');

  /// Builds a target range that stays ordered after precision caps are applied.
  ///
  /// The floor candidate is derived from the cycle base, while the peak can be
  /// lowered by a module precision hard max. Without this normalization a base
  /// above the hard max makes zoom-in target a lower value than zoom-out.
  factory AutoExploreZoomTargetRange.fromCandidates({
    required double peakZoom,
    required double floorZoom,
  }) {
    return AutoExploreZoomTargetRangeResolution.fromCandidates(
      peakZoom: peakZoom,
      floorZoom: floorZoom,
    ).range;
  }

  bool get isCollapsed => (peakZoom - floorZoom).abs() < collapseEpsilon;

  double targetZoom({required bool zoomingIn}) {
    if (isCollapsed) {
      // Collapsed plans must remain inside the resolved target range. Returning
      // the cycle base can bypass a precision hard-max when floor and peak both
      // collapse below the current/base zoom.
      return min(peakZoom, floorZoom);
    }
    return zoomingIn ? peakZoom : floorZoom;
  }
}

/// Replayable ordering step for target-range candidates.
///
/// Target selection derives the peak and floor from different assumptions: the
/// peak may be lowered by module precision, while the floor comes from the cycle
/// base. This value exposes when the floor candidate had to yield to the
/// precision-capped peak instead of silently relying on `min(floor, peak)`.
class AutoExploreZoomTargetRangeResolution {
  final double requestedPeakZoom;
  final double requestedFloorZoom;
  final AutoExploreZoomTargetRange range;

  const AutoExploreZoomTargetRangeResolution({
    required this.requestedPeakZoom,
    required this.requestedFloorZoom,
    required this.range,
  });

  factory AutoExploreZoomTargetRangeResolution.fromCandidates({
    required double peakZoom,
    required double floorZoom,
  }) {
    return AutoExploreZoomTargetRangeResolution(
      requestedPeakZoom: peakZoom,
      requestedFloorZoom: floorZoom,
      range: AutoExploreZoomTargetRange(
        peakZoom: peakZoom,
        floorZoom: min(floorZoom, peakZoom),
      ),
    );
  }

  bool get floorCappedByPeak => requestedFloorZoom > range.floorZoom;
}

/// Sanitized inputs used for one replayable auto-explore target decision.
///
/// This exposes the hidden fallback order used by the service: current zoom is
/// sanitized first, then a missing cycle base adopts that sanitized current
/// value. A malformed non-null cycle base is still sanitized independently.
class AutoExploreZoomPlanInputs {
  final double currentZoom;
  final double baseZoom;

  const AutoExploreZoomPlanInputs({
    required this.currentZoom,
    required this.baseZoom,
  });

  factory AutoExploreZoomPlanInputs.fromBounds({
    required AutoExploreZoomBounds bounds,
    required double currentZoom,
    required double? cycleBaseZoom,
  }) {
    final current = bounds.clamp(currentZoom);
    return AutoExploreZoomPlanInputs(
      currentZoom: current,
      baseZoom: bounds.clamp(cycleBaseZoom ?? current),
    );
  }
}

/// Replayable target-selection data for one auto-explore cycle step.
class AutoExploreZoomTargetPlan {
  final AutoExploreZoomPlanInputs inputs;
  final AutoExplorePeakZoomCandidates peakCandidates;
  final double peakZoom;
  final double floorZoom;
  final bool zoomingIn;

  const AutoExploreZoomTargetPlan({
    required this.inputs,
    required this.peakCandidates,
    required this.peakZoom,
    required this.floorZoom,
    required this.zoomingIn,
  }) : assert(floorZoom <= peakZoom, 'floorZoom must not exceed peakZoom');

  double get currentZoom => inputs.currentZoom;
  double get baseZoom => inputs.baseZoom;

  AutoExploreZoomTargetRange get targetRange =>
      AutoExploreZoomTargetRange.fromCandidates(
        peakZoom: peakZoom,
        floorZoom: floorZoom,
      );

  bool get isCollapsed => targetRange.isCollapsed;

  bool get respectsPrecisionHardMax => peakZoom <= peakCandidates.hardMaxZoom;

  double get targetZoom => targetRange.targetZoom(zoomingIn: zoomingIn);
}

/// Pure zoom-planning logic for [AutoExploreService].
///
/// Keeping target selection side-effect free makes the precision assumptions
/// replayable in tests without constructing timers or a renderer controller.
class AutoExploreZoomPlanner {
  final AutoExploreConfig config;
  final PrecisionLadderPolicy precisionPolicy;

  const AutoExploreZoomPlanner({
    required this.config,
    this.precisionPolicy = const PrecisionLadderPolicy(),
  });

  AutoExploreZoomBounds get _bounds => AutoExploreZoomBounds.fromConfig(config);
  AutoExploreCycleShape get _cycleShape =>
      AutoExploreCycleShape.fromConfig(config);

  double clampZoom(double zoom) => _bounds.clamp(zoom);

  double _precisionLimit(String moduleId) =>
      precisionPolicy.gpuRenderableCeilingZoom(moduleId) *
      AutoExplorePrecisionHeadroom.normalize(config.precisionHeadroom);

  double hardMaxZoomFor(String moduleId) =>
      _bounds.clamp(_precisionLimit(moduleId));

  /// Picks the first copy that can be reached by zooming in without exceeding
  /// the Mandelbrot renderer's precision headroom or the camera's zoom bounds.
  ({double x, double y, double zoom})? planMiniCopy(
    Iterable<MandelbrotCopy> candidates, {
    required double currentZoom,
  }) {
    final bounds = _bounds;
    final hardMax = min(
      min(bounds.maxZoom, FractalViewInputBounds.maxZoom),
      _precisionLimit('mandelbrot'),
    );
    for (final copy in candidates) {
      // One shorter viewport side covers 1 / zoom in the Mandelbrot shaders.
      final zoom = 0.60 / copy.size;
      if (zoom.isFinite &&
          zoom > currentZoom &&
          zoom >= bounds.minZoom &&
          zoom <= hardMax) {
        return (x: copy.x, y: copy.y, zoom: zoom);
      }
    }
    return null;
  }

  AutoExplorePeakZoomCandidates peakZoomCandidates({
    required double baseZoom,
    required String moduleId,
  }) {
    final base = clampZoom(baseZoom);
    final hardMax = hardMaxZoomFor(moduleId);
    final cycleShape = _cycleShape;
    final maxSpanRatio = cycleShape.maxLegSpanRatio;

    return AutoExplorePeakZoomCandidates(
      baseZoom: base,
      minProgressZoom: clampZoom(base * 1.25),
      configuredPeakZoom: clampZoom(base * cycleShape.cycleMaxMultiplier),
      spanLimitedPeakZoom: clampZoom(base * maxSpanRatio),
      hardMaxZoom: hardMax,
    );
  }

  double computePeakZoom({
    required double baseZoom,
    required String moduleId,
  }) {
    return peakZoomCandidates(
      baseZoom: baseZoom,
      moduleId: moduleId,
    ).resolvedPeakZoom;
  }

  AutoExploreFloorZoomCandidates floorZoomCandidates(double baseZoom) {
    final bounds = _bounds;
    final base = bounds.clamp(baseZoom);
    final cycleShape = _cycleShape;
    final configuredFloor = base / cycleShape.cycleMaxMultiplier;
    final spanLimitedFloor = base / cycleShape.maxLegSpanRatio;

    return AutoExploreFloorZoomCandidates(
      baseZoom: base,
      configuredFloorZoom: bounds.clamp(max(bounds.minZoom, configuredFloor)),
      spanLimitedFloorZoom: bounds.clamp(max(bounds.minZoom, spanLimitedFloor)),
    );
  }

  double computeFloorZoom(double baseZoom) {
    return floorZoomCandidates(baseZoom).resolvedFloorZoom;
  }

  AutoExploreZoomPlanInputs planInputs({
    required double currentZoom,
    required double? cycleBaseZoom,
  }) {
    return AutoExploreZoomPlanInputs.fromBounds(
      bounds: _bounds,
      currentZoom: currentZoom,
      cycleBaseZoom: cycleBaseZoom,
    );
  }

  AutoExploreZoomTargetPlan planNextTarget({
    required double currentZoom,
    required double? cycleBaseZoom,
    required bool zoomingIn,
    required String moduleId,
  }) {
    final inputs = planInputs(
      currentZoom: currentZoom,
      cycleBaseZoom: cycleBaseZoom,
    );
    final peakCandidates = peakZoomCandidates(
      baseZoom: inputs.baseZoom,
      moduleId: moduleId,
    );
    final rangeResolution = AutoExploreZoomTargetRangeResolution.fromCandidates(
      peakZoom: peakCandidates.resolvedPeakZoom,
      floorZoom: computeFloorZoom(inputs.baseZoom),
    );

    return AutoExploreZoomTargetPlan(
      inputs: inputs,
      peakCandidates: peakCandidates,
      peakZoom: rangeResolution.range.peakZoom,
      floorZoom: rangeResolution.range.floorZoom,
      zoomingIn: zoomingIn,
    );
  }

  double nextTargetZoom({
    required double currentZoom,
    required double? cycleBaseZoom,
    required bool zoomingIn,
    required String moduleId,
  }) {
    return planNextTarget(
      currentZoom: currentZoom,
      cycleBaseZoom: cycleBaseZoom,
      zoomingIn: zoomingIn,
      moduleId: moduleId,
    ).targetZoom;
  }

  AutoExploreZoomAnimationPlan animationPlanForZoomLeg({
    required double startZoom,
    required double endZoom,
    required double speed,
  }) {
    final leg = AutoExploreZoomLeg.fromBounds(
      bounds: _bounds,
      startZoom: startZoom,
      endZoom: endZoom,
    );
    final effectiveSpeed = _effectiveSpeed(speed);

    final durationScale = AutoExploreDurationScale.normalize(
      config.maxDurationScale,
    );
    final normalized = AutoExploreZoomSpanScale.normalized(leg.spanDecades);
    final scale = 1.0 + normalized * (durationScale - 1.0);

    return AutoExploreZoomAnimationPlan(
      startZoom: leg.startZoom,
      endZoom: leg.endZoom,
      duration: Duration(
        milliseconds: AutoExploreLegDuration.milliseconds(
          baseDuration: config.travelDuration,
          scale: scale,
          speed: effectiveSpeed,
        ),
      ),
    );
  }

  Duration durationForZoomLeg({
    required double startZoom,
    required double endZoom,
    required double speed,
  }) {
    return animationPlanForZoomLeg(
      startZoom: startZoom,
      endZoom: endZoom,
      speed: speed,
    ).duration;
  }

  double _effectiveSpeed(double speed) => AutoExploreSpeed.normalize(speed);

  double interpolateZoom(double start, double end, double t) {
    final leg = AutoExploreZoomLeg.fromBounds(
      bounds: _bounds,
      startZoom: start,
      endZoom: end,
    );
    return leg.interpolate(t);
  }
}
