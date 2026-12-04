part of '../fractal_renderer.dart';

/// Mixin that handles all gesture input for the fractal renderer.
///
/// Provides pan, zoom, rotate, double-tap, two-finger-tap, fling, and
/// context-menu gestures. Apply alongside `TickerProviderStateMixin`.
mixin _GestureHandlerMixin on State<FractalRenderer> {
  // Gesture tuning constants
  static const double _kMinZoom = RendererGestureViewBounds.minZoom;
  static const double _kMaxZoom = RendererGestureViewBounds.maxZoom;
  static const double _kPanMin = RendererGestureViewBounds.minPan;
  static const double _kPanMax = RendererGestureViewBounds.maxPan;
  static const double _kRubberBandStrength =
      RendererGestureViewBounds.defaultRubberBandStrength;
  static const double _kTiltMaxRadians = 67.5 * math.pi / 180.0;
  // Raised from 0.06 → 0.12 rad: fingers are never perfectly parallel during
  // pinch, so the old threshold triggered accidental rotation too easily.
  static const double _kIntentionalRotationThreshold = 0.12;
  static const int _kRawDoubleTapMaxGapMs = 280;
  static const double _kRawDoubleTapMaxDistancePx = 28.0;

  // Momentum controllers for smooth deceleration
  late AnimationController _zoomMomentumController;
  late AnimationController _panMomentumController;
  double _zoomVelocity = 0.0;
  Duration _zoomMomentumElapsed = Duration.zero;
  Offset _zoomMomentumFocal = Offset.zero;
  Offset _panVelocity = Offset.zero;
  Duration _panMomentumElapsed = Duration.zero;
  double _lastScale = 1.0;
  double _lastRotation = 0.0;

  // Gesture anchors so interactions feel 1:1 with fingers.
  double _dragSensitivity = RendererSettingsService.defaultDragSensitivity;
  double _startZoom = 1.0;
  Vector2 _startPan = Vector2.zero();
  Offset _startFocalPoint = Offset.zero;
  Offset _panStartFocalPoint = Offset.zero;
  Offset? _primaryPointerDownLocal;
  int _lastScalePointerCount = 0;
  bool _singlePanDeltaAccepted = false;
  double _startRotationZ = 0.0;

  // Raw pointer tracking for tap and wheel gestures.
  final Map<int, Offset> _activePointers = <int, Offset>{};
  final Map<int, Offset> _twoFingerTapDownPositions = <int, Offset>{};
  DateTime? _twoFingerTapStartedAt;
  bool _twoFingerTapCandidate = false;
  Vector2 _twoFingerStartPan = Vector2.zero();
  double _twoFingerStartZoom = 1.0;
  bool _rotationGestureActive = false;
  Offset? _doubleTapDownLocal;
  DateTime? _lastRawTapAt;
  Offset? _lastRawTapPos;
  bool _rawTapCandidate = false;
  bool _doubleTapDragActive = false;
  DateTime? _lastDoubleTapTriggeredAt;
  bool _deferUserInteractionEndToAnimation = false;
  bool _gestureEndPending = false;
  Offset _fluidPointerLocal = Offset.zero;
  Offset _fluidSecondaryPointer = Offset.zero;
  Offset _fluidPointerVelocity = Offset.zero;
  bool _fluidPointerActive = false;
  bool _fluidSecondaryActive = false;

  // Velocity history for Google Maps-style fling
  static const int _velHistorySize = 5;
  final List<({Offset pos, int ms})> _velHistory = [];

  AnimationController? _zoomAnimation;

  void _stopGestureAnimations() {
    _zoomMomentumController.stop();
    _panMomentumController.stop();
    _zoomAnimation?.stop();
    _zoomVelocity = 0.0;
    _panVelocity = Offset.zero;
    _deferUserInteractionEndToAnimation = false;
    _gestureEndPending = false;
  }

  /// Stops gesture motion after a programmatic view jump in the same module.
  ///
  /// Unlike a module change, auto-explore does not reset its interaction
  /// state here, so an interaction end still owed by momentum or a double-tap
  /// animation must be delivered now.
  void _stopGestureAnimationsForViewJump() {
    final endOwed = _gestureEndPending || _deferUserInteractionEndToAnimation;
    _stopGestureAnimations();
    if (endOwed) _notifyUserInteractionEnd();
  }

  @override
  void initState() {
    super.initState();

    // Momentum controllers for smooth deceleration.
    // Cast to TickerProvider — the using class always mixes in
    // TickerProviderStateMixin, but we can't express that in the on-clause
    // without triggering a conflicting-generic-interfaces error.
    final vsync = this as TickerProvider;
    _zoomMomentumController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: vsync,
    )
      ..addListener(_applyZoomMomentum)
      ..addStatusListener(_onMomentumStatusChanged);

    _panMomentumController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: vsync,
    )
      ..addListener(_applyPanMomentum)
      ..addStatusListener(_onMomentumStatusChanged);
  }

  @override
  void dispose() {
    _zoomMomentumController.removeListener(_applyZoomMomentum);
    _panMomentumController.removeListener(_applyPanMomentum);

    _zoomMomentumController.dispose();
    _panMomentumController.dispose();
    _zoomAnimation?.dispose();

    super.dispose();
  }

  void _applyZoomMomentum() {
    if (!mounted) return;
    if (!_zoomMomentumController.isAnimating &&
        _zoomMomentumController.status != AnimationStatus.completed) return;

    final elapsed = _zoomMomentumController.lastElapsedDuration ??
        (_zoomMomentumController.status == AnimationStatus.completed
            ? _zoomMomentumController.duration!
            : Duration.zero);
    final step = RendererZoomMomentum.advance(
      _zoomVelocity,
      elapsed - _zoomMomentumElapsed,
    );
    _zoomMomentumElapsed = elapsed;
    _zoomVelocity = step.velocity;
    if (step.logZoomDelta == 0) {
      if (_zoomVelocity != 0) return;
      _zoomMomentumController.stop();
      _completeGestureEndIfIdle();
      return;
    }

    final controller = context.read<FractalController>();
    final view = controller.view;
    final targetZoom = (view.zoom * math.pow(2, step.logZoomDelta))
        .clamp(_kMinZoom, _kMaxZoom)
        .toDouble();
    if (controller.module.dimension == FractalDimension.threeD) {
      // 3D pinch controls camera distance, not a point in the complex plane.
      controller.updateView(view.copyWith(zoom: targetZoom),
          adaptIterationsForZoom: true);
    } else {
      _applyZoomAroundFocal(
          controller: controller,
          targetZoom: targetZoom,
          focalPoint: _zoomMomentumFocal);
    }
    if (_zoomVelocity == 0 ||
        targetZoom == _kMinZoom ||
        targetZoom == _kMaxZoom) {
      _zoomMomentumController.stop();
      _zoomVelocity = 0;
      _completeGestureEndIfIdle();
    }
  }

  void _onMomentumStatusChanged(AnimationStatus _) {
    _completeGestureEndIfIdle();
  }

  void _completeGestureEndIfIdle() {
    if (!_gestureEndPending ||
        _zoomMomentumController.isAnimating ||
        _panMomentumController.isAnimating) {
      return;
    }
    _gestureEndPending = false;
    _notifyUserInteractionEnd();
  }

  void _notifyUserInteractionEnd() {
    if (widget.onUserInteractionEnd != null) {
      widget.onUserInteractionEnd!.call();
    } else {
      widget.onUserInteraction?.call();
    }
  }

  void _applyPanMomentum() {
    if (!mounted) return;
    if (!_panMomentumController.isAnimating &&
        _panMomentumController.status != AnimationStatus.completed) return;

    final controller = context.read<FractalController>();
    final view = controller.view;
    final module = controller.module;

    // Integrate elapsed time, including the final tick at the animation limit.
    // The controller clears elapsed time before its completion notification.
    final elapsed = _panMomentumController.lastElapsedDuration ??
        (_panMomentumController.status == AnimationStatus.completed
            ? _panMomentumController.duration!
            : Duration.zero);
    final step = RendererPanMomentum.advance(
      _panVelocity,
      elapsed - _panMomentumElapsed,
    );
    _panMomentumElapsed = elapsed;
    _panVelocity = step.velocity;
    if (step.displacement == Offset.zero) {
      if (_panVelocity != Offset.zero) return;
      _panMomentumController.stop();
      _completeGestureEndIfIdle();
      return;
    }

    // Scale fling travel without changing the physical velocity threshold or
    // decay, using the same sensitivity captured for the drag.
    final displacement = step.displacement * _dragSensitivity;
    if (module.dimension == FractalDimension.threeD) {
      final renderBox = context.findRenderObject() as RenderBox?;
      final size = renderBox?.size;
      final scalePx = (size == null)
          ? 1.0
          : math.max(1.0, math.min(size.width, size.height));
      final radiansPerPixelX = math.pi / math.max(1.0, size?.width ?? scalePx);
      final radiansPerPixelY = math.pi / math.max(1.0, size?.height ?? scalePx);
      controller.updateView(
        view.copyWith(
          rotation: _bounded3DRotation(
            view.rotation +
                Vector3(
                    -displacement.dy * radiansPerPixelY,
                    module.horizontalOrbitSign *
                        displacement.dx *
                        radiansPerPixelX,
                    0),
          ),
        ),
      );
    } else {
      // Map pixel velocity to world coordinates through the SAME transform the
      // interactive drag uses (_screenDeltaToWorldDelta), so fling momentum
      // continues in the direction the finger released.
      final renderBox = context.findRenderObject() as RenderBox?;
      final size = renderBox?.size;
      final scalePx = (size == null)
          ? 1.0
          : math.max(1.0, math.min(size.width, size.height));
      final worldDelta = _screenDeltaToWorldDelta(
        deltaPx: displacement,
        scalePx: scalePx,
        rotationZ: _screenMappingRotationZFor2d(view.rotation.z),
        zoom: view.zoom,
      );
      final nextPan = Vector2(
        view.pan.x - worldDelta.x,
        view.pan.y - worldDelta.y,
      );
      final boundedPan = Vector2(
        _rubberBand(nextPan.x, _kPanMin, _kPanMax),
        _rubberBand(nextPan.y, _kPanMin, _kPanMax),
      );
      if (boundedPan.x != nextPan.x || boundedPan.y != nextPan.y) {
        _panVelocity *= 0.5;
      }
      controller.updateView(view.copyWith(pan: boundedPan));
    }
    if (_panVelocity == Offset.zero) {
      _panMomentumController.stop();
      _completeGestureEndIfIdle();
    }
  }

  void _onScaleStart(ScaleStartDetails details) {
    if (widget.onUserInteractionStart != null) {
      widget.onUserInteractionStart!.call();
    } else {
      widget.onUserInteraction?.call();
    }

    _gestureEndPending = false;
    _zoomMomentumController.stop();
    _panMomentumController.stop();
    _zoomAnimation?.stop();

    _lastScale = 1.0;
    _lastRotation = 0.0;

    _zoomVelocity = 0.0;
    _panVelocity = Offset.zero;
    _velHistory.clear();

    final controller = context.read<FractalController>();
    final renderBox = context.findRenderObject() as RenderBox?;
    final localFocal = (renderBox != null)
        ? renderBox.globalToLocal(details.focalPoint)
        : details.focalPoint;

    final settings = context.read<RendererSettingsService?>();
    _dragSensitivity = settings?.dragSensitivity ??
        RendererSettingsService.defaultDragSensitivity;
    _startZoom = controller.view.zoom;
    _startPan = controller.view.pan;
    _startFocalPoint = localFocal;
    _panStartFocalPoint = details.pointerCount == 1
        ? (_primaryPointerDownLocal ?? localFocal)
        : localFocal;
    _lastScalePointerCount = details.pointerCount;
    _singlePanDeltaAccepted = false;
    _doubleTapDragActive = false;
    _startRotationZ = controller.view.rotation.z;
    _rotationGestureActive = false;
    _deferUserInteractionEndToAnimation = false;

    final previousTap = _lastRawTapPos;
    final previousTapAt = _lastRawTapAt;
    final drag = localFocal - _panStartFocalPoint;
    // An accepted drag must start within the tap window, so its earlier
    // pointer-down is also within the window. Plain taps keep their existing
    // timing path; only a nearby vertical drag needs this clock read.
    if (details.pointerCount == 1 &&
        _rawTapCandidate &&
        previousTap != null &&
        previousTapAt != null &&
        drag.dy.abs() > drag.dx.abs() &&
        settings?.doubleTapZoomEnabled != false &&
        (_panStartFocalPoint - previousTap).distance <=
            _kRawDoubleTapMaxDistancePx &&
        widget.gestureClock().difference(previousTapAt).inMilliseconds <=
            _kRawDoubleTapMaxGapMs) {
      _rawTapCandidate = false;
      _doubleTapDragActive = true;
      // Acceptance by the gesture arena can deliver start before the first
      // scale update, so apply the already-traveled distance now.
      _updateDoubleTapDragZoom(controller, localFocal);
    } else if (details.pointerCount == 1) {
      if (drag != Offset.zero) _rawTapCandidate = false;
      AppLogger.instance.debug('gesture', 'pan_start', data: {
        'x': localFocal.dx.toStringAsFixed(1),
        'y': localFocal.dy.toStringAsFixed(1),
      });
    } else {
      AppLogger.instance.debug('gesture', 'zoom_start', data: {
        'scale': _startZoom.toStringAsExponential(3),
        'pointers': details.pointerCount,
      });
    }
  }

  double _rubberBand(double value, double min, double max,
      {double strength = _kRubberBandStrength}) {
    return RendererGestureViewBounds.rubberBand(
      value,
      min,
      max,
      strength: strength,
    );
  }

  Offset _normalizedPoint(Offset p, Size size, double scalePx) {
    return (p - Offset(size.width / 2, size.height / 2)) / scalePx;
  }

  Vector2 _rotateInv2d(Offset value, double angle) {
    final cosA = math.cos(angle);
    final sinA = math.sin(angle);
    return Vector2(
      value.dx * cosA + value.dy * sinA,
      -value.dx * sinA + value.dy * cosA,
    );
  }

  Vector3 _bounded3DRotation(Vector3 rotation) {
    return Vector3(
      rotation.x.clamp(-_kTiltMaxRadians, _kTiltMaxRadians).toDouble(),
      rotation.y,
      rotation.z,
    );
  }

  double _screenMappingRotationZFor2d(double _) {
    // 2D FragmentShaders currently sample FlutterFragCoord directly; view.rotZ
    // is stored for deep links/UI, but it does not rotate the rendered image.
    // Keep pan math aligned with what users see on screen.
    return 0.0;
  }

  Vector2 _screenDeltaToWorldDelta({
    required Offset deltaPx,
    required double scalePx,
    required double rotationZ,
    required double zoom,
  }) {
    final rawDx = deltaPx.dx / scalePx;
    final rawDy = deltaPx.dy / scalePx;
    final cosR = math.cos(rotationZ);
    final sinR = math.sin(rotationZ);
    final safeZoom = math.max(1e-9, zoom);
    return Vector2(
      (rawDx * cosR + rawDy * sinR) / safeZoom,
      (-rawDx * sinR + rawDy * cosR) / safeZoom,
    );
  }

  Vector2 _screenDeltaTo3DCameraTarget({
    required Offset deltaPx,
    required double scalePx,
    required double zoom,
    required Vector3 rotation,
  }) {
    final x = rotation.x;
    final y = rotation.y;
    final z = rotation.z;
    final cx = math.cos(x);
    final sx = math.sin(x);
    final cy = math.cos(y);
    final sy = math.sin(y);
    final cz = math.cos(z);
    final sz = math.sin(z);

    // Match the shared raymarch shader rotation matrix's camera-right and
    // camera-up columns, then move the target opposite the finger so the
    // fractal follows the drag. Camera distance scales inversely with zoom.
    final worldUnitsPerPixel = 6.0 / (scalePx * math.max(zoom, 0.1));
    final targetRight = -deltaPx.dx * worldUnitsPerPixel;
    final targetUp = deltaPx.dy * worldUnitsPerPixel;
    // GLSL mat3 constructors are column-major: these are the XY components
    // of gRotation * cameraRight and gRotation * cameraUp, respectively.
    final rightX = cy * cz;
    final rightY = sx * sy * cz - cx * sz;
    final upX = cy * sz;
    final upY = sx * sy * sz + cx * cz;

    return Vector2(
      rightX * targetRight + upX * targetUp,
      rightY * targetRight + upY * targetUp,
    );
  }

  void _applyZoomAroundFocal({
    required FractalController controller,
    required double targetZoom,
    required Offset focalPoint,
    double? explicitRotationZ,
    ({Vector2 pan, double zoom})? origin,
  }) {
    final view = controller.view;
    final renderBox = context.findRenderObject() as RenderBox?;
    final size = renderBox?.size;
    // Use the stored zoom for focal math; leave NaN handling to the controller.
    final zoom =
        targetZoom.isNaN ? targetZoom : targetZoom.clamp(_kMinZoom, _kMaxZoom);

    var nextPan = view.pan;
    if (size != null) {
      final scalePx = math.max(1.0, math.min(size.width, size.height));
      final n = _normalizedPoint(focalPoint, size, scalePx);
      final rawRotationZ = explicitRotationZ ?? view.rotation.z;
      final rotationZ = controller.module.dimension == FractalDimension.threeD
          ? rawRotationZ
          : _screenMappingRotationZFor2d(rawRotationZ);
      final oldWorldDelta =
          _rotateInv2d(n, rotationZ) / (origin?.zoom ?? view.zoom);
      final newWorldDelta = _rotateInv2d(n, rotationZ) / zoom;
      final originPan = origin?.pan ?? view.pan;
      final worldX = originPan.x + oldWorldDelta.x;
      final worldY = originPan.y + oldWorldDelta.y;
      nextPan = Vector2(
        _rubberBand(worldX - newWorldDelta.x, _kPanMin, _kPanMax),
        _rubberBand(worldY - newWorldDelta.y, _kPanMin, _kPanMax),
      );
    }

    controller.updateView(
      view.copyWith(pan: nextPan, zoom: zoom),
      adaptIterationsForZoom: true,
    );
  }

  void _updateDoubleTapDragZoom(
      FractalController controller, Offset localFocal) {
    // One zoom octave per 100 logical pixels, anchored at the second down.
    final dy = localFocal.dy - _panStartFocalPoint.dy;
    // Anchor using the zoom the controller will actually display, including
    // any stricter module floor.
    final targetZoom = FractalViewInputBounds.normalizeZoom(
      candidate: _startZoom * math.pow(2, dy / 100),
      currentZoom: controller.view.zoom,
      moduleId: controller.module.id,
    );
    if (targetZoom == controller.view.zoom) return;
    _applyZoomAroundFocal(
      controller: controller,
      targetZoom: targetZoom,
      focalPoint: _panStartFocalPoint,
      // Keep the original anchor even if a previous update hit a pan limit.
      origin: (pan: _startPan, zoom: _startZoom),
    );
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    final controller = context.read<FractalController>();
    final view = controller.view;
    final module = controller.module;
    final rotationLocked = controller.rotationLocked;

    // Try to map screen pixels to fractal "world" units based on the shader's
    // coordinate transform:
    //   uv = (frag - 0.5*res)/scale
    //   c  = uv/zoom + center
    final renderBox = context.findRenderObject() as RenderBox?;
    final size = renderBox?.size;
    final scalePx =
        (size == null) ? 1.0 : math.max(1.0, math.min(size.width, size.height));
    final cameraScalePx = (size == null) ? 1.0 : math.max(1.0, size.height);
    final localFocal = (renderBox != null)
        ? renderBox.globalToLocal(details.focalPoint)
        : details.focalPoint;

    // --- 1 finger: double-tap drag, pan (2D), or rotate (3D) ---
    if (details.pointerCount == 1) {
      if (_doubleTapDragActive) {
        _updateDoubleTapDragZoom(controller, localFocal);
        return;
      }
      var panDelta = details.focalPointDelta;
      if (_lastScalePointerCount != 1) {
        // A lifted pinch finger moves the focal point discontinuously. Ignore
        // that handoff frame, then resume incremental one-finger movement.
        panDelta = Offset.zero;
        _singlePanDeltaAccepted = true;
        _panStartFocalPoint = localFocal;
      } else if (!_singlePanDeltaAccepted) {
        // ScaleGestureRecognizer starts only after touch slop. Its first update
        // reports a zero delta, so recover the accepted distance from the raw
        // pointer-down position instead of making every drag feel sticky.
        panDelta = localFocal - _panStartFocalPoint;
        _rawTapCandidate = false;
        _singlePanDeltaAccepted = true;
      }

      panDelta *= _dragSensitivity;
      if (module.dimension == FractalDimension.threeD) {
        if (!rotationLocked) {
          final radiansPerPixelX =
              math.pi / math.max(1.0, size?.width ?? scalePx);
          final radiansPerPixelY =
              math.pi / math.max(1.0, size?.height ?? scalePx);
          // Respect each shader's camera convention in both drag and fling.
          controller.updateView(
            view.copyWith(
              rotation: _bounded3DRotation(
                view.rotation +
                    Vector3(
                        -panDelta.dy * radiansPerPixelY,
                        module.horizontalOrbitSign *
                            panDelta.dx *
                            radiansPerPixelX,
                        0),
              ),
            ),
          );
        }
      } else {
        // Use incremental deltas to avoid large jumps after pinch→pan handoff.
        final worldDelta = _screenDeltaToWorldDelta(
          deltaPx: panDelta,
          scalePx: scalePx,
          rotationZ: _screenMappingRotationZFor2d(view.rotation.z),
          zoom: view.zoom,
        );
        controller.updateView(
          view.copyWith(
            pan: Vector2(
              _rubberBand(view.pan.x - worldDelta.x, _kPanMin, _kPanMax),
              _rubberBand(view.pan.y - worldDelta.y, _kPanMin, _kPanMax),
            ),
          ),
        );
      }

      _lastScalePointerCount = details.pointerCount;

      // Track velocity history for Google Maps fling.
      final now = details.sourceTimeStamp?.inMilliseconds ??
          widget.gestureClock().millisecondsSinceEpoch;
      _velHistory.add((pos: localFocal, ms: now));
      if (_velHistory.length > _velHistorySize) _velHistory.removeAt(0);

      return;
    }

    // --- 2+ fingers: pinch zoom + camera pan + optional twist ---
    _zoomMomentumFocal = localFocal;
    var gestureScale = details.scale;
    var gestureStartPan = _startPan;
    var gestureStartZoom = _startZoom;
    var gestureStartFocalPoint = _startFocalPoint;
    var gestureFocalPoint = localFocal;
    if (module.dimension == FractalDimension.threeD &&
        details.pointerCount == 2 &&
        _twoFingerTapDownPositions.length == 2 &&
        _activePointers.length == 2) {
      final startPointers = _twoFingerTapDownPositions.values.toList();
      final currentPointers = _activePointers.values.toList();
      final startSpan = (startPointers[0] - startPointers[1]).distance;
      if (startSpan > 0) {
        gestureScale =
            (currentPointers[0] - currentPointers[1]).distance / startSpan;
        gestureStartPan = _twoFingerStartPan;
        gestureStartZoom = _twoFingerStartZoom;
        gestureStartFocalPoint = (startPointers[0] + startPointers[1]) / 2;
        gestureFocalPoint = (currentPointers[0] + currentPointers[1]) / 2;
      }
    }
    final targetZoom = gestureStartZoom * gestureScale;
    final newZoom =
        targetZoom.isNaN ? targetZoom : targetZoom.clamp(_kMinZoom, _kMaxZoom);

    var nextPan = view.pan;
    var nextRotation = view.rotation;

    if (!rotationLocked &&
        !_rotationGestureActive &&
        details.rotation.abs() > _kIntentionalRotationThreshold) {
      _rotationGestureActive = true;
    }
    final effectiveRotationDelta =
        (!rotationLocked && _rotationGestureActive) ? details.rotation : 0.0;
    final newRotationZ = _startRotationZ + effectiveRotationDelta;

    if (size != null && module.dimension == FractalDimension.threeD) {
      final targetDelta = _screenDeltaTo3DCameraTarget(
        deltaPx: gestureFocalPoint - gestureStartFocalPoint,
        scalePx: cameraScalePx,
        zoom: gestureStartZoom,
        rotation: nextRotation,
      );
      nextPan = Vector2(
        _rubberBand(gestureStartPan.x + targetDelta.x, _kPanMin, _kPanMax),
        _rubberBand(gestureStartPan.y + targetDelta.y, _kPanMin, _kPanMax),
      );
    } else if (size != null) {
      // Keep the world point under the midpoint fixed while zooming/rotating.
      final startN = _normalizedPoint(_startFocalPoint, size, scalePx);
      final curN = _normalizedPoint(localFocal, size, scalePx);

      final startRotationZ = _screenMappingRotationZFor2d(_startRotationZ);
      final currentRotationZ = _screenMappingRotationZFor2d(newRotationZ);
      final worldAtStart =
          _rotateInv2d(startN, startRotationZ) / _startZoom + _startPan;
      final newCenter =
          worldAtStart - (_rotateInv2d(curN, currentRotationZ) / newZoom);

      nextPan = Vector2(
        _rubberBand(newCenter.x, _kPanMin, _kPanMax),
        _rubberBand(newCenter.y, _kPanMin, _kPanMax),
      );
      nextRotation = Vector3(nextRotation.x, nextRotation.y, newRotationZ);
    } else if (!rotationLocked &&
        module.dimension == FractalDimension.threeD &&
        details.rotation != 0.0) {
      final rotationDelta = details.rotation - _lastRotation;
      nextRotation = nextRotation + Vector3(0, 0, rotationDelta);
      _lastRotation = details.rotation;
    }

    _lastScalePointerCount = details.pointerCount;
    controller.updateView(
      view.copyWith(pan: nextPan, zoom: newZoom, rotation: nextRotation),
      adaptIterationsForZoom: true,
    );

    // Track zoom velocity in zoom levels per ms (logarithmic)
    final scaleChange = gestureScale / _lastScale;
    if (scaleChange > 0) {
      final zoomLevelChange = math.log(scaleChange) / math.ln2; // log2(scale)
      _zoomVelocity = zoomLevelChange / 16; // per frame, convert to per-ms
    }
    _lastScale = gestureScale;
  }

  void _onScaleEnd(ScaleEndDetails details) {
    if (_doubleTapDragActive) {
      _doubleTapDragActive = false;
      // The legacy correction callback already ran at start unless an
      // explicit start callback was supplied. No fling follows this drag.
      if (widget.onUserInteractionEnd != null ||
          widget.onUserInteractionStart != null) {
        _notifyUserInteractionEnd();
      }
      return;
    }
    final controller = context.read<FractalController>();
    if (_activePointers.isEmpty || _activePointers.length == 1) {
      // Pan end: log final position and delta from start
      final endFocal =
          _velHistory.isNotEmpty ? _velHistory.last.pos : _startFocalPoint;
      final dx = endFocal.dx - _panStartFocalPoint.dx;
      final dy = endFocal.dy - _panStartFocalPoint.dy;
      AppLogger.instance.debug('gesture', 'pan_end', data: {
        'x': endFocal.dx.toStringAsFixed(1),
        'y': endFocal.dy.toStringAsFixed(1),
        'dx': dx.toStringAsFixed(1),
        'dy': dy.toStringAsFixed(1),
      });
    } else {
      // Zoom end: log final scale and zoom level
      AppLogger.instance.debug('gesture', 'zoom_end', data: {
        'zoom': controller.view.zoom.toStringAsExponential(3),
        'scale': _lastScale.toStringAsFixed(3),
      });
    }

    // Google Maps fling: compute velocity from history buffer
    // Spec: fling threshold = 0.3 px/ms = ~5 px/frame at 60fps
    if (_velHistory.length >= 2) {
      final newest = _velHistory.last;
      final oldest = _velHistory.first;
      final dt = (newest.ms - oldest.ms).toDouble();
      if (dt > 0) {
        final vx = (newest.pos.dx - oldest.pos.dx) / dt * 16; // px/frame
        final vy = (newest.pos.dy - oldest.pos.dy) / dt * 16;
        _panVelocity = Offset(vx, vy);
        // Only fling if fast enough: 5 px/frame (equiv to 0.3 px/ms)
        if (_panVelocity.distance > 5.0) {
          _panMomentumElapsed = Duration.zero;
          _panMomentumController.duration = const Duration(seconds: 2);
          _panMomentumController.forward(from: 0);
        }
      }
    }
    _velHistory.clear();

    // Zoom momentum - spec threshold 0.01 zoom levels/ms
    if (_zoomVelocity.abs() > 0.01) {
      _zoomMomentumElapsed = Duration.zero;
      _zoomMomentumController.duration = const Duration(seconds: 2);
      _zoomMomentumController.forward(from: 0);
    }

    if (!_deferUserInteractionEndToAnimation) {
      if (_zoomMomentumController.isAnimating ||
          _panMomentumController.isAnimating) {
        _gestureEndPending = true;
      } else {
        _notifyUserInteractionEnd();
      }
    }
  }

  void _onDoubleTap([Offset? tapPosition]) {
    // Stop any momentum so it doesn't fight the animation.
    _zoomMomentumController.stop();
    _panMomentumController.stop();

    final controller = context.read<FractalController>();
    final view = controller.view;
    final currentZoom = view.zoom;
    final targetZoom = (currentZoom * 2.0).clamp(_kMinZoom, _kMaxZoom);

    // Compute target pan once so the tapped world-point stays fixed on screen.
    // world_point = pan + rotated(n) / zoom  (must be equal before and after)
    // => targetPan = pan + rotated(n) * (1/currentZoom - 1/targetZoom)
    Vector2 targetPan = view.pan;
    if (tapPosition != null) {
      final renderBox = context.findRenderObject() as RenderBox?;
      final size = renderBox?.size;
      if (size != null) {
        final scalePx = math.max(1.0, math.min(size.width, size.height));
        final n = _normalizedPoint(tapPosition, size, scalePx);
        final rotationZ = controller.module.dimension == FractalDimension.threeD
            ? view.rotation.z
            : _screenMappingRotationZFor2d(view.rotation.z);
        final rotated = _rotateInv2d(n, rotationZ);
        targetPan = Vector2(
          _rubberBand(
              view.pan.x + rotated.x / currentZoom - rotated.x / targetZoom,
              _kPanMin,
              _kPanMax),
          _rubberBand(
              view.pan.y + rotated.y / currentZoom - rotated.y / targetZoom,
              _kPanMin,
              _kPanMax),
        );
      }
    }

    AppLogger.instance.debug('gesture', 'double_tap', data: {
      if (tapPosition != null) 'x': tapPosition.dx.toStringAsFixed(1),
      if (tapPosition != null) 'y': tapPosition.dy.toStringAsFixed(1),
      'zoom': currentZoom.toStringAsExponential(3),
      'targetZoom': targetZoom,
      'targetPan': '$targetPan',
    });

    _deferUserInteractionEndToAnimation = true;
    if (widget.onUserInteractionStart != null) {
      widget.onUserInteractionStart!.call();
    } else {
      widget.onUserInteraction?.call();
    }
    _animatePanZoomTo(
      startPan: view.pan,
      targetPan: targetPan,
      fromZoom: currentZoom,
      toZoom: targetZoom,
      onCompleted: () {
        // A later continuous gesture (which clears this flag in _onScaleStart)
        // or a newer deferred animation now owns the interaction end. Suppress
        // this stale completion so auto-explore doesn't resume mid-gesture and
        // fight the user's drag/pinch.
        if (!_deferUserInteractionEndToAnimation) return;
        _deferUserInteractionEndToAnimation = false;
        if (widget.onUserInteractionEnd != null) {
          widget.onUserInteractionEnd!.call();
        } else {
          widget.onUserInteraction?.call();
        }
      },
    );
    HapticFeedback.mediumImpact();
  }

  void _onDoubleTapDown(TapDownDetails details) {
    final renderBox = context.findRenderObject() as RenderBox?;
    _doubleTapDownLocal = (renderBox != null)
        ? renderBox.globalToLocal(details.globalPosition)
        : details.localPosition;
  }

  void _triggerDoubleTapAt(Offset? localPosition) {
    if (context.read<RendererSettingsService?>()?.doubleTapZoomEnabled ==
        false) {
      return;
    }
    final now = widget.gestureClock();
    final last = _lastDoubleTapTriggeredAt;
    if (last != null && now.difference(last).inMilliseconds < 120) {
      return;
    }
    _lastDoubleTapTriggeredAt = now;
    _onDoubleTap(localPosition);
  }

  void _onDoubleTapGesture() {
    AppLogger.instance.debug('gesture', 'double_tap_detector',
        data: {'local': '$_doubleTapDownLocal'});
    _triggerDoubleTapAt(_doubleTapDownLocal);
    _doubleTapDownLocal = null;
  }

  void _updateFluidSecondaryPointer(int primaryPointer) {
    MapEntry<int, Offset>? secondary;
    for (final entry in _activePointers.entries) {
      if (entry.key != primaryPointer) {
        secondary = entry;
        break;
      }
    }
    if (secondary == null) {
      _fluidSecondaryActive = false;
      return;
    }
    _fluidSecondaryPointer = secondary.value;
    _fluidSecondaryActive = true;
  }

  void _onPointerDown(PointerDownEvent event) {
    if (_activePointers.isEmpty) {
      _primaryPointerDownLocal = event.localPosition;
      _rawTapCandidate = true;
    }
    _activePointers[event.pointer] = event.localPosition;
    _fluidPointerLocal = event.localPosition;
    _fluidPointerVelocity = Offset.zero;
    _fluidPointerActive = true;
    _updateFluidSecondaryPointer(event.pointer);

    if (_activePointers.length > 1) {
      _rawTapCandidate = false;
      _lastRawTapAt = null;
      _lastRawTapPos = null;
    }

    if (_activePointers.length == 2) {
      _twoFingerTapCandidate = true;
      _twoFingerTapStartedAt = widget.gestureClock();
      _twoFingerTapDownPositions
        ..clear()
        ..addAll(_activePointers);
      final controller = context.read<FractalController>();
      _twoFingerStartPan = controller.view.pan;
      _twoFingerStartZoom = controller.view.zoom;
    } else if (_activePointers.length > 2) {
      _twoFingerTapCandidate = false;
    }
  }

  void _onPointerMove(PointerMoveEvent event) {
    _activePointers[event.pointer] = event.localPosition;
    _fluidPointerVelocity = event.localPosition - _fluidPointerLocal;
    _fluidPointerLocal = event.localPosition;
    _fluidPointerActive = true;
    _updateFluidSecondaryPointer(event.pointer);
    if (!_twoFingerTapCandidate) return;

    final origin = _twoFingerTapDownPositions[event.pointer];
    if (origin != null && (event.localPosition - origin).distance > 18.0) {
      _twoFingerTapCandidate = false;
    }
  }

  void _onPointerHover(PointerHoverEvent event) {
    _fluidPointerVelocity = event.localPosition - _fluidPointerLocal;
    _fluidPointerLocal = event.localPosition;
    _fluidPointerActive = true;
  }

  void _onPointerUp(PointerEvent event) {
    _fluidPointerVelocity = event.localPosition - _fluidPointerLocal;
    _fluidPointerLocal = event.localPosition;
    _fluidPointerActive = _activePointers.length > 1;
    _updateFluidSecondaryPointer(event.pointer);
    // Check two-finger tap FIRST (before removing pointer)
    // This prevents single-finger logic from running when second finger lifts
    final twoFingerTap = RendererTwoFingerTapDecision.evaluate(
      isPointerUp: event is PointerUpEvent,
      candidate: _twoFingerTapCandidate,
      activePointerCount: _activePointers.length,
      elapsed: _twoFingerTapStartedAt == null
          ? null
          : widget.gestureClock().difference(_twoFingerTapStartedAt!),
      activePositions: _activePointers.values,
    );
    final midpoint = twoFingerTap.midpoint;
    if (midpoint != null) {
      final controller = context.read<FractalController>();
      final zoom = controller.view.zoom;
      _deferUserInteractionEndToAnimation = true;
      if (widget.onUserInteractionStart != null) {
        widget.onUserInteractionStart!.call();
      } else {
        widget.onUserInteraction?.call();
      }
      _animateZoomTo(
        zoom,
        (zoom * 0.5).clamp(_kMinZoom, _kMaxZoom),
        focalPoint: midpoint,
        onCompleted: () {
          // See _triggerDoubleTapAt: ignore a stale deferred end once a later
          // gesture or animation has taken ownership, so auto-explore never
          // resumes in the middle of an ongoing gesture.
          if (!_deferUserInteractionEndToAnimation) return;
          _deferUserInteractionEndToAnimation = false;
          if (widget.onUserInteractionEnd != null) {
            widget.onUserInteractionEnd!.call();
          } else {
            widget.onUserInteraction?.call();
          }
        },
      );
      HapticFeedback.lightImpact();
    }

    // Preserve raw release timing. Only taps, not continuous drags or
    // multi-touch sequences, can seed or finish the next raw double tap.
    if (_activePointers.length == 1 && event is PointerUpEvent) {
      final now = widget.gestureClock();
      if (_rawTapCandidate) {
        final prevAt = _lastRawTapAt;
        final prevPos = _lastRawTapPos;
        final doubleTapped = prevAt != null &&
            prevPos != null &&
            now.difference(prevAt).inMilliseconds <= _kRawDoubleTapMaxGapMs &&
            (event.localPosition - prevPos).distance <=
                _kRawDoubleTapMaxDistancePx;
        if (doubleTapped) _triggerDoubleTapAt(event.localPosition);
        _lastRawTapAt = doubleTapped ? null : now;
        _lastRawTapPos = doubleTapped ? null : event.localPosition;
      }
    }

    _activePointers.remove(event.pointer);
    if (_activePointers.isEmpty) {
      if (!_rawTapCandidate || event is PointerCancelEvent) {
        _lastRawTapAt = null;
        _lastRawTapPos = null;
      }
      _primaryPointerDownLocal = null;
      _fluidSecondaryActive = false;
    } else {
      if (_activePointers.length == 1) {
        // If a pinch ends with one finger still down, its current location is
        // the origin for the next one-finger gesture—not its pre-pinch down.
        _primaryPointerDownLocal = _activePointers.values.single;
      }
      _updateFluidSecondaryPointer(_activePointers.keys.first);
    }
    if (_activePointers.length < 2) {
      _twoFingerTapCandidate = false;
      _twoFingerTapDownPositions.clear();
      _twoFingerTapStartedAt = null;
    }
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final controller = context.read<FractalController>();
    final factor = math.exp(-event.scrollDelta.dy * 0.001);
    final targetZoom = controller.view.zoom * factor;
    _applyZoomAroundFocal(
      controller: controller,
      targetZoom: targetZoom,
      focalPoint: event.localPosition,
    );
    widget.onUserInteraction?.call();
  }

  void _animateZoomTo(
    double from,
    double to, {
    Offset? focalPoint,
    VoidCallback? onCompleted,
  }) {
    final controller = context.read<FractalController>();

    _zoomAnimation?.dispose();
    _zoomAnimation = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this as TickerProvider,
    );

    final tween = Tween<double>(begin: from, end: to);
    final curve =
        CurvedAnimation(parent: _zoomAnimation!, curve: Curves.easeOutCubic);
    _zoomAnimation!.addListener(() {
      final zoom = tween.transform(curve.value);
      if (focalPoint == null) {
        controller.updateView(
          controller.view.copyWith(zoom: zoom),
          adaptIterationsForZoom: true,
        );
      } else {
        _applyZoomAroundFocal(
          controller: controller,
          targetZoom: zoom,
          focalPoint: focalPoint,
        );
      }
    });
    if (onCompleted != null) {
      _zoomAnimation!.addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          onCompleted();
        }
      });
    }

    unawaited(_zoomAnimation!.forward());
  }

  /// Animates pan and zoom simultaneously from start values to target values.
  /// Simpler and more reliable than the incremental focal-point approach for
  /// gestures where the target is known up-front (e.g. double-tap).
  void _animatePanZoomTo({
    required Vector2 startPan,
    required Vector2 targetPan,
    required double fromZoom,
    required double toZoom,
    VoidCallback? onCompleted,
  }) {
    final controller = context.read<FractalController>();

    _zoomAnimation?.dispose();
    _zoomAnimation = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this as TickerProvider,
    );

    final curve =
        CurvedAnimation(parent: _zoomAnimation!, curve: Curves.easeOutCubic);
    _zoomAnimation!.addListener(() {
      final t = curve.value;
      final zoom = fromZoom + (toZoom - fromZoom) * t;
      // Screen position depends on inverse zoom. Interpolating pan with the
      // same t as zoom makes the tapped detail drift between the endpoints.
      final panT = t * toZoom / zoom;
      controller.updateView(
        controller.view.copyWith(
          pan: Vector2(
            startPan.x + (targetPan.x - startPan.x) * panT,
            startPan.y + (targetPan.y - startPan.y) * panT,
          ),
          zoom: zoom,
        ),
        adaptIterationsForZoom: true,
      );
    });
    if (onCompleted != null) {
      _zoomAnimation!.addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          onCompleted();
        }
      });
    }

    unawaited(_zoomAnimation!.forward());
  }

  void _onLongPress(LongPressStartDetails details) {
    HapticFeedback.heavyImpact();
    AppLogger.instance.debug('gesture', 'long_press', data: {
      'x': details.localPosition.dx.toStringAsFixed(1),
      'y': details.localPosition.dy.toStringAsFixed(1),
    });
    _showContextMenu(details.globalPosition);
  }

  /// Desktop mouse equivalent of [_onLongPress]: right-click opens the same
  /// context menu, matching the conventional desktop affordance instead of
  /// requiring a click-and-hold.
  void _onSecondaryTap(TapUpDetails details) {
    AppLogger.instance.debug('gesture', 'secondary_tap', data: {
      'x': details.localPosition.dx.toStringAsFixed(1),
      'y': details.localPosition.dy.toStringAsFixed(1),
    });
    _showContextMenu(details.globalPosition);
  }

  /// Called when user taps the left (Mandelbrot) panel of the julia_dual module.
  /// Converts screen position to Mandelbrot complex coords and updates Julia seed.
  void _onJuliaDualTap(Offset localPos, FractalController controller) {
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null) return;
    final size = renderBox.size;

    // Only respond to taps on the left (Mandelbrot) panel.
    if (localPos.dx >= size.width * 0.5) return;

    final view = controller.view;
    // Mirror the dual-panel shader's coordinate mapping exactly:
    //   halfW = uResolution.x * 0.5
    //   scale = min(halfW, uResolution.y)
    //   uv    = (fragCoord - vec2(halfW*0.5, uResolution.y*0.5)) / scale
    final halfW = size.width * 0.5;
    final scale = halfW < size.height ? halfW : size.height;
    final uvX = (localPos.dx - halfW * 0.5) / scale;
    final uvY = (localPos.dy - size.height * 0.5) / scale;

    // Apply zoom and pan to get fractal coordinates.
    final fracX = uvX / view.zoom + view.pan.x;
    final fracY = uvY / view.zoom + view.pan.y;

    controller.updateParam('juliaCReal', fracX.clamp(-2.0, 2.0));
    controller.updateParam('juliaCImag', fracY.clamp(-2.0, 2.0));
  }

  void _showContextMenu(Offset position) {
    final controller = context.read<FractalController>();
    final l10n = AppLocalizations.of(context);
    if (l10n == null) return;

    showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        position.dx,
        position.dy,
        position.dx + 1,
        position.dy + 1,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      items: [
        PopupMenuItem<String>(
          value: 'reset',
          child: Row(
            children: [
              const Icon(Icons.refresh_rounded, size: 20),
              const SizedBox(width: 12),
              Text(l10n.contextMenuResetView),
            ],
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem<String>(
          value: 'controls',
          child: Row(
            children: [
              const Icon(Icons.tune_rounded, size: 20),
              const SizedBox(width: 12),
              Text(l10n.contextMenuOpenControls),
            ],
          ),
        ),
        PopupMenuItem<String>(
          value: 'presets',
          child: Row(
            children: [
              const Icon(Icons.bookmark_rounded, size: 20),
              const SizedBox(width: 12),
              Text(l10n.contextMenuOpenPresets),
            ],
          ),
        ),
        PopupMenuItem<String>(
          value: 'randomize',
          child: Row(
            children: [
              const Icon(Icons.shuffle_rounded, size: 20),
              const SizedBox(width: 12),
              Text(l10n.contextMenuRandomize),
            ],
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem<String>(
          value: 'export',
          child: Row(
            children: [
              const Icon(Icons.download_rounded, size: 20),
              const SizedBox(width: 12),
              Text(l10n.contextMenuExport),
            ],
          ),
        ),
      ],
    ).then((value) {
      if (!mounted || value == null) return;

      switch (value) {
        case 'reset':
          (widget.onResetView ?? controller.resetView)();
          HapticFeedback.mediumImpact();
          break;
        case 'controls':
          widget.onOpenControls?.call();
          break;
        case 'presets':
          widget.onOpenPresets?.call();
          break;
        case 'randomize':
          controller.randomizeParams();
          HapticFeedback.mediumImpact();
          break;
        case 'export':
          widget.onOpenExport?.call();
          break;
      }
    });
  }
}
