// Third-party: mini-copy-dive-inspiration, see THIRD_PARTY_NOTICES.md.
import 'dart:async';
import 'package:fractal_engine_bridge/fractal_engine_bridge.dart'
    show MandelbrotCopy;
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_fractals/features/auto_explore/auto_explore_runtime_state.dart';
import 'package:flutter_fractals/features/auto_explore/auto_explore_zoom_planner.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/core/modules/fractal_module.dart';
import 'package:flutter_fractals/core/services/diagnostics/app_logger_service.dart';
import 'package:vector_math/vector_math_64.dart' show Vector2;

export 'auto_explore_zoom_planner.dart'
    show AutoExploreConfig, AutoExploreFrameSample, AutoExploreSpeed;

/// Alternates between cinematic zoom-in and zoom-out legs. With a frame
/// sampler, 2D playback pans toward detail on the way in and backs out of
/// flat, fading or increasingly one-tone views. Without a sample or on 3D
/// modules, playback is zoom-only. User interaction always takes priority
/// over automatic motion.
class AutoExploreService extends ChangeNotifier {
  static const Cubic _cinematicCurve = Cubic(0.22, 0.0, 0.15, 1.0);
  static const Duration _sampleInterval = Duration(seconds: 1);
  static const Duration _diveTimeout = Duration(minutes: 3);
  // A faint-lines fixture still has variance ~0.00076 (above uniform).
  // A fading gradient retains ~13% of the structured peak's variance.
  static const double _inwardVarianceFloor = 0.001;
  static const double _inwardVarianceRetention = 0.25;
  static const double _inwardDominantValueLimit = 0.90;
  static const double _discoveryMinVariance = 0.02;
  static const double _discoveryImprovement = 1.1;

  final FractalController controller;
  final AutoExploreConfig config;

  /// Supplies a painted frame. A missing or failed read is treated as no frame.
  final FutureOr<AutoExploreFrameSample?> Function()? frameSampler;

  /// Reports a finished dive (or the three-minute fallback). A future holds
  /// motion until the handoff finishes. Before acting asynchronously, recheck
  /// the predicate in case playback was interrupted or the module changed.
  final FutureOr<void> Function(bool Function() isCurrent)? onDiveComplete;

  /// Reports the first unusually detailed frame in each dive, if one qualifies.
  final VoidCallback? onDiscovery;

  /// Computes candidate nuclei using the packaged Rust bridge, if available.
  final Future<List<MandelbrotCopy>> Function()? miniCopyCandidates;

  /// Reads the user's current mini-copy preference when planning a dive.
  final bool Function()? miniCopyEnabled;

  /// Reports that no mini copy could be reached from the current view.
  final VoidCallback? onMiniCopyUnavailable;

  late final AutoExploreZoomPlanner _zoomPlanner = AutoExploreZoomPlanner(
    config: config,
  );

  bool _appVisible = true;
  bool _disposed = false;
  bool _isExploring = false;
  bool _isPaused = false;
  bool _pausedByUserCorrection = false;
  bool _isUserInteracting = false;
  bool _isApplyingMotion = false;
  double _speed = 1.0;

  Timer? _timer;
  Timer? _anim;
  Completer<bool>? _animCompleter;
  int _motionGeneration = 0;
  Stopwatch? _sampleAge;
  Future<AutoExploreFrameSample?>? _sampleInFlight;

  double? _cycleBaseZoom;
  double? _lastCorrectionZoom;
  double? _interactionStartZoom;
  bool _zoomingIn = true;
  bool _finishedInwardLeg = false;
  bool _diveReportingEnabled = true;
  Timer? _diveFallback;
  int _diveGeneration = 0;
  double _bestDiveVariance = 0;
  bool _reportedDiscovery = false;
  late String _lastModuleId;

  AutoExploreService({
    required this.controller,
    this.config = const AutoExploreConfig(),
    this.frameSampler,
    this.onDiveComplete,
    this.onDiscovery,
    this.miniCopyCandidates,
    this.miniCopyEnabled,
    this.onMiniCopyUnavailable,
  }) {
    _lastModuleId = controller.module.id;
    controller.addListener(_handleControllerChanged);
  }

  bool get isExploring => _isExploring;
  bool get isPaused => _isPaused;

  /// Only the quadratic Mandelbrot parameter plane has mini-copy targets.
  /// The renderer can still select any precision backend for that module.
  bool get supportsMiniCopy =>
      miniCopyCandidates != null && controller.module.id == 'mandelbrot';

  bool get _usesMiniCopy => supportsMiniCopy && miniCopyEnabled?.call() == true;

  /// True while user interaction temporarily takes control.
  bool get pausedByUserCorrection => _pausedByUserCorrection;

  /// Whether the service is publishing an automatic camera frame, rather
  /// than the controller notifying about a manual edit during playback.
  bool get isApplyingMotion => _isApplyingMotion;

  /// Test-only: whether a zoom-leg animation future is still unresolved.
  ///
  /// Used to assert that interrupting motion resolves the in-flight
  /// [_animateZoomTo] future instead of leaking a suspended async frame.
  @visibleForTesting
  bool get debugHasPendingAnimation => _animCompleter != null;

  double get speed => _speed;
  set speed(double v) {
    final normalized = AutoExploreSpeed.normalize(v);
    if (_speed == normalized) return;
    _speed = normalized;
    notifyListeners();
  }

  /// Losing visibility makes any armed playback durably paused, including a
  /// gesture yield. Returning to the foreground never restarts motion; only a
  /// visible start/resume can do that.
  void setAppVisible(bool visible) {
    if (_disposed || _appVisible == visible) return;
    _appVisible = visible;
    if (!visible) {
      if (_isExploring && !_isPaused) {
        pause();
      } else {
        _cancelScheduledMotion();
      }
    }
  }

  void start() {
    if (_disposed || !_appVisible) return;
    if (_isExploring && !_isPaused) return;

    _isExploring = true;
    _isPaused = false;
    _pausedByUserCorrection = false;
    _isUserInteracting = false;
    _interactionStartZoom = null;
    _adoptCurrentZoomAsCycleBase();
    _zoomingIn = true;

    _scheduleNext();
    notifyListeners();
  }

  void pause() {
    if (!_isExploring) return;

    _isPaused = true;
    _pausedByUserCorrection = false;
    _isUserInteracting = false;
    _interactionStartZoom = null;
    _cancelScheduledMotion();
    notifyListeners();
  }

  void resume() {
    if (_disposed || !_appVisible) return;
    if (!_isExploring) {
      start();
      return;
    }

    _isPaused = false;
    _pausedByUserCorrection = false;
    _isUserInteracting = false;
    _interactionStartZoom = null;
    _adoptCurrentZoomAsCycleBase();
    _scheduleNext();
    notifyListeners();
  }

  /// Called when user starts a continuous gesture (drag/pinch).
  ///
  /// Auto movement is temporarily suspended so manual pan/zoom is never fought.
  void onUserInteractionStart() {
    if (!_isExploring || _isPaused) return;
    if (_isUserInteracting) return;

    _isUserInteracting = true;
    _pausedByUserCorrection = true;
    _interactionStartZoom = _clampZoom(controller.view.zoom);

    _cancelScheduledMotion();
    notifyListeners();
  }

  /// Called when user ends a continuous gesture.
  ///
  /// The user-selected zoom becomes the new baseline and auto mode continues.
  void onUserInteractionEnd() {
    if (!_runtimeState.canAdoptContinuousInteractionEnd) return;

    final referenceZoom = _interactionStartZoom;
    _isUserInteracting = false;
    _interactionStartZoom = null;

    _adoptUserViewAndContinue(referenceZoom: referenceZoom);
  }

  /// Called for one-shot user corrections (mouse wheel, keyboard, etc).
  void onUserCorrection() {
    if (!AutoExploreUserCorrectionPolicy.shouldAdoptOneShotCorrection(
      _runtimeState,
    )) {
      return;
    }
    _adoptUserViewAndContinue();
  }

  void _adoptUserViewAndContinue({double? referenceZoom}) {
    if (!_isExploring) return;

    final adoption = _adoptedZoom(referenceZoom: referenceZoom);
    _zoomingIn = adoption.zoomingIn;

    _cycleBaseZoom = adoption.currentZoom;
    _lastCorrectionZoom = adoption.currentZoom;
    _pausedByUserCorrection = false;

    // Restart leg planning from the user-selected zoom immediately.
    _cancelScheduledMotion();
    if (!_isPaused && !_isUserInteracting) {
      _scheduleNext();
    }

    notifyListeners();
  }

  void toggle() {
    switch (_runtimeState.toggleTransition) {
      case AutoExploreToggleTransition.start:
        return start();
      case AutoExploreToggleTransition.resume:
        return resume();
      case AutoExploreToggleTransition.pause:
        return pause();
    }
  }

  void stop() {
    _transitionToStopped(notify: true);
  }

  void _transitionToStopped({required bool notify}) {
    _isExploring = false;
    _isPaused = false;
    _pausedByUserCorrection = false;
    _isUserInteracting = false;
    _interactionStartZoom = null;
    _cancelScheduledMotion();
    _cycleBaseZoom = null;
    _lastCorrectionZoom = null;
    _zoomingIn = true;
    _resetDiscovery();
    if (notify) notifyListeners();
  }

  void _handleControllerChanged() {
    final moduleId = controller.module.id;
    if (moduleId == _lastModuleId) return;

    _lastModuleId = moduleId;
    _resetDiscovery();
    _pausedByUserCorrection = false;
    _isUserInteracting = false;
    _interactionStartZoom = null;
    _zoomingIn = true;
    _adoptCurrentZoomAsCycleBase();
    _cancelScheduledMotion();

    if (_isExploring && !_isPaused) {
      _scheduleNext();
    }
    notifyListeners();
  }

  void _cancelScheduledMotion({bool interruptDive = true}) {
    if (interruptDive) {
      _diveGeneration++;
      _finishedInwardLeg = false;
      _diveFallback?.cancel();
      _diveFallback = null;
    }
    _motionGeneration++;
    _timer?.cancel();
    _timer = null;
    _anim?.cancel();
    _anim = null;
    // Cancelling the periodic timer stops it from ever ticking again, so the
    // in-flight _animateZoomTo() future would otherwise hang forever (its
    // completer only fires from inside the timer callback). Resolve it as "not
    // reached" so the awaiting _scheduleNext continuation unwinds instead of
    // leaking a suspended async frame on every interrupted leg.
    final pending = _animCompleter;
    _animCompleter = null;
    if (pending != null && !pending.isCompleted) {
      pending.complete(false);
    }
  }

  double _clampZoom(double z) => _zoomPlanner.clampZoom(z);

  AutoExploreRuntimeState get _runtimeState => AutoExploreRuntimeState(
        isExploring: _isExploring,
        isPaused: _isPaused,
        isUserInteracting: _isUserInteracting,
        pausedByUserCorrection: _pausedByUserCorrection,
      );

  AutoExploreZoomAdoption _adoptedZoom({double? referenceZoom}) {
    return AutoExploreZoomAdoption.fromSamples(
      bounds: AutoExploreZoomBounds.fromConfig(config),
      currentZoom: controller.view.zoom,
      referenceZoom: referenceZoom,
      lastCorrectionZoom: _lastCorrectionZoom,
      wasZoomingIn: _zoomingIn,
    );
  }

  void _adoptCurrentZoomAsCycleBase() {
    final currentZoom = _clampZoom(controller.view.zoom);
    _cycleBaseZoom = currentZoom;
    _lastCorrectionZoom = currentZoom;
  }

  double _nextTargetZoom() {
    final current = _clampZoom(controller.view.zoom);
    _cycleBaseZoom ??= current;

    // Direction is flipped only after a leg actually reaches its target.
    // This prevents user pan interruptions from resuming in the opposite
    // direction (the reported "reverse" behavior).
    return _zoomPlanner.nextTargetZoom(
      currentZoom: current,
      cycleBaseZoom: _cycleBaseZoom,
      zoomingIn: _zoomingIn,
      moduleId: controller.module.id,
    );
  }

  Duration get _sampleDelay {
    final elapsed = _sampleAge?.elapsed;
    if (elapsed == null || elapsed >= _sampleInterval) return Duration.zero;
    // Round up to the timer's millisecond resolution.
    return Duration(
      milliseconds: ((_sampleInterval - elapsed).inMicroseconds + 999) ~/ 1000,
    );
  }

  Future<AutoExploreFrameSample?> _readFrame() async {
    final dive = _diveGeneration;
    final read = Future<AutoExploreFrameSample?>.sync(frameSampler!)
        .onError<Object>((error, _) {
      AppLogger.instance.debug('auto_explore', 'Frame sample unavailable',
          data: {'error': error.toString()});
      return null;
    });
    _sampleInFlight = read;
    try {
      final sample = await read;
      // A read at the end of the inward leg may finish on the way out.
      // It still belongs to this dive, but cannot steer the next leg.
      if (sample != null && dive == _diveGeneration) {
        _considerDiscovery(sample);
      }
      return sample;
    } finally {
      // Measure from completion: the callback can defer the GPU read until
      // the next painted frame. A new leg still has to respect the cooldown.
      _sampleAge = Stopwatch()..start();
      _sampleInFlight = null;
    }
  }

  void _considerDiscovery(AutoExploreFrameSample sample) {
    if (onDiscovery == null || _reportedDiscovery) return;
    final variance = sample.brightnessVariance;
    final previousBest = _bestDiveVariance;
    if (variance > previousBest) _bestDiveVariance = variance;
    if (variance >= _discoveryMinVariance &&
        variance >= previousBest * _discoveryImprovement) {
      _reportedDiscovery = true;
      try {
        onDiscovery!();
      } catch (error) {
        // Discovery is advisory; a notification failure must not stop motion.
        AppLogger.instance.warn('auto_explore', 'Discovery notification failed',
            data: {'error': error.toString()});
      }
    }
  }

  void _resetDiscovery() {
    _bestDiveVariance = 0;
    _reportedDiscovery = false;
  }

  /// Enables dive notifications without changing the current zoom leg.
  /// Opting in mid-run starts a fresh fallback window.
  set diveReportingEnabled(bool enabled) {
    if (_disposed || _diveReportingEnabled == enabled) return;
    _diveReportingEnabled = enabled;
    if (enabled) {
      _armDiveFallback();
    } else {
      _diveFallback?.cancel();
      _diveFallback = null;
    }
  }

  void _armDiveFallback() {
    if (!_usesMiniCopy &&
        _diveReportingEnabled &&
        onDiveComplete != null &&
        _runtimeState.canScheduleZoomLeg) {
      // Keep an expired timer until a real dive finishes or playback is
      // interrupted, so a stalled view reports the fallback only once.
      _diveFallback ??= Timer(_diveTimeout, _reportDiveComplete);
    }
  }

  /// Returns true if the consumer is holding the current module's motion.
  bool _reportDiveComplete({bool stopIfUnchanged = false}) {
    _finishedInwardLeg = false;
    _resetDiscovery();
    final generation = ++_diveGeneration;
    if (!_diveReportingEnabled) return false;
    bool isCurrent() =>
        generation == _diveGeneration && _runtimeState.canScheduleZoomLeg;
    final handoff = onDiveComplete?.call(isCurrent);
    if (handoff is! Future<void>) return false;
    if (!isCurrent()) {
      // An instant switch can already have scheduled the next module's legs.
      unawaited(handoff);
      return false;
    }
    _cancelScheduledMotion(interruptDive: false);
    unawaited(handoff.whenComplete(() {
      if (!isCurrent()) return;
      if (stopIfUnchanged) {
        stop();
      } else {
        _scheduleNext();
      }
    }));
    return true;
  }

  void _scheduleNext({bool retrySample = false}) {
    _timer?.cancel();
    _timer = null;
    if (!_runtimeState.canScheduleZoomLeg) return;

    final generation = _motionGeneration;
    bool ownsMotion() =>
        generation == _motionGeneration && _runtimeState.canScheduleZoomLeg;

    if (_usesMiniCopy) {
      _diveFallback?.cancel();
      _diveFallback = null;
      _timer = Timer(Duration.zero, () => _diveToMiniCopy(ownsMotion));
      return;
    }
    _armDiveFallback();

    final seekDetail = _zoomingIn &&
        frameSampler != null &&
        controller.module.dimension == FractalDimension.twoD;
    final delay = seekDetail
        ? (retrySample ? _sampleInterval : _sampleDelay)
        : Duration.zero;
    _timer = Timer(delay, () async {
      if (!ownsMotion()) return;

      ({double x, double y})? target;
      AutoExploreFrameSample? initialSample;
      if (seekDetail) {
        // A cancelled leg may still have a GPU read in flight. Wait for the
        // slot, but never plan motion from that leg's result.
        final pending = _sampleInFlight;
        if (pending != null) {
          await pending;
          if (ownsMotion()) _scheduleNext();
          return;
        }
        initialSample = await _readFrame();
        if (!ownsMotion()) return;
        if (initialSample != null) {
          target = initialSample.detailTarget();
          if (target == null) _zoomingIn = false;
        }
      }

      final targetZoom = _nextTargetZoom();
      if (seekDetail && !_zoomingIn && targetZoom >= controller.view.zoom) {
        // Already at or below the floor. Stay still and sample again instead
        // of pulling a flat view inward to the planner's minimum zoom.
        _zoomingIn = true;
        _scheduleNext(retrySample: true);
        return;
      }
      final reachedTarget = await _animateZoomTo(
        targetZoom,
        detailTarget: target,
        initialSample: initialSample,
        monitorDetail:
            seekDetail && _zoomingIn && targetZoom > controller.view.zoom,
      );

      // Cancellation may replan motion before this continuation resumes, even
      // when the old leg had already reached its target.
      if (!ownsMotion()) return;
      if (reachedTarget) {
        _zoomingIn = !_zoomingIn;
        if (!_zoomingIn) {
          _finishedInwardLeg = true;
        } else if (_finishedInwardLeg) {
          _diveFallback?.cancel();
          _diveFallback = null;
          if (_reportDiveComplete()) return;
        }
      }
      if (ownsMotion()) _scheduleNext();
    });
  }

  Future<void> _diveToMiniCopy(bool Function() ownsMotion) async {
    if (!ownsMotion()) return;
    List<MandelbrotCopy> candidates;
    try {
      candidates = await miniCopyCandidates!();
    } catch (error) {
      AppLogger.instance.warn(
          'auto_explore', 'Mini copy candidates unavailable',
          data: {'error': error.toString()});
      candidates = const [];
    }
    if (!ownsMotion()) return;
    final target = _zoomPlanner.planMiniCopy(
      candidates,
      currentZoom: controller.view.zoom,
    );
    if (target == null) {
      stop();
      onMiniCopyUnavailable?.call();
      return;
    }
    final reached = await _animateZoomTo(
      target.zoom,
      detailTarget: null,
      initialSample: null,
      monitorDetail: false,
      nucleus: Vector2(target.x, target.y),
    );
    if (!ownsMotion() || !reached) return;
    // One inward leg is the entire mini-copy dive. Leave its framing intact
    // unless the existing tour handoff takes over.
    if (!_reportDiveComplete(stopIfUnchanged: true) && ownsMotion()) stop();
  }

  Future<bool> _animateZoomTo(
    double targetZoom, {
    required ({double x, double y})? detailTarget,
    required AutoExploreFrameSample? initialSample,
    required bool monitorDetail,
    Vector2? nucleus,
  }) async {
    _anim?.cancel();
    _anim = null;

    final initialSpeed = _speed;
    final plan = _zoomPlanner.animationPlanForZoomLeg(
      startZoom: controller.view.zoom,
      endZoom: targetZoom,
      speed: initialSpeed,
    );
    final startView = controller.view;
    // The 2D renderer uses the unrotated screen axes, just like gesture pan.
    final worldDelta = nucleus != null
        ? nucleus - startView.pan
        : monitorDetail && detailTarget != null
            ? Vector2(detailTarget.x, detailTarget.y) / startView.zoom
            : null;
    final stopwatch = Stopwatch()..start();
    var previousElapsedMicros = 0;
    var scaledElapsedMicros = 0.0;

    final completer = Completer<bool>();
    _animCompleter = completer;
    _anim = Timer.periodic(plan.frameInterval, (timer) {
      if (_runtimeState.shouldInterruptAnimation) {
        timer.cancel();
        _anim = null;
        _animCompleter = null;
        if (!completer.isCompleted) completer.complete(false);
        return;
      }

      final elapsedMicros = stopwatch.elapsedMicroseconds;
      // Apply live speed changes to subsequent frames without restarting the
      // easing curve or rescaling progress already travelled at another speed.
      scaledElapsedMicros +=
          (elapsedMicros - previousElapsedMicros) * (_speed / initialSpeed);
      previousElapsedMicros = elapsedMicros;
      final progress = plan.progressForElapsed(
        Duration(microseconds: scaledElapsedMicros.round()),
      );
      final eased = _cinematicCurve.transform(progress.raw);

      final zoom = progress.reachedEnd ? plan.endZoom : plan.interpolate(eased);
      // Ease the target's screen offset to zero as we zoom, so it doesn't
      // first drift off screen while the world-space viewport shrinks.
      final pan = worldDelta == null
          ? null
          : startView.pan +
              worldDelta * (1 - (1 - eased) * startView.zoom / zoom);
      _isApplyingMotion = true;
      try {
        controller.updateView(
          controller.view.copyWith(
            pan: progress.reachedEnd ? nucleus ?? pan : pan,
            zoom: zoom,
          ),
          adaptIterationsForZoom: true,
        );
      } finally {
        _isApplyingMotion = false;
      }
      _lastCorrectionZoom = _clampZoom(controller.view.zoom);

      if (progress.reachedEnd) {
        timer.cancel();
        _anim = null;
        _animCompleter = null;
        if (!completer.isCompleted) completer.complete(true);
      }
    });

    if (!monitorDetail) return completer.future;

    Timer? detailCheck;
    var bestVariance = initialSample?.brightnessVariance ?? 0.0;
    // Without a baseline sample, don't suppress the dominance check.
    var leastDominantShare = initialSample?.dominantValueShare ?? 0.0;
    final generation = _motionGeneration;
    bool ownsLeg() =>
        generation == _motionGeneration && identical(_animCompleter, completer);
    void scheduleDetailCheck() {
      detailCheck = Timer(_sampleInterval, () async {
        if (!ownsLeg()) return;
        final sample = await _readFrame();
        if (!ownsLeg()) return;
        if (sample != null) {
          final variance = sample.brightnessVariance;
          final dominantShare = sample.dominantValueShare;
          // A structured patch can sit on an extensive solid background.
          // Don't turn based on dominance alone if it hasn't grown.
          if (variance < _inwardVarianceFloor ||
              variance < bestVariance * _inwardVarianceRetention ||
              (dominantShare >= _inwardDominantValueLimit &&
                  dominantShare > leastDominantShare)) {
            _cancelScheduledMotion(interruptDive: false);
            // A deliberate early turn still ends the inward leg. Report the
            // dive after backing out, without changing the legacy fallback
            // for uniform frames.
            if (!sample.isUniform) _finishedInwardLeg = true;
            _zoomingIn = false;
            _scheduleNext();
            return;
          }
          if (variance > bestVariance) bestVariance = variance;
          if (dominantShare < leastDominantShare) {
            leastDominantShare = dominantShare;
          }
        }
        scheduleDetailCheck();
      });
    }

    scheduleDetailCheck();
    try {
      return await completer.future;
    } finally {
      detailCheck?.cancel();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    controller.removeListener(_handleControllerChanged);
    _transitionToStopped(notify: false);
    super.dispose();
  }
}
