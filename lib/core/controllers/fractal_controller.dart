import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_fractals/core/models/fractal_parameter.dart';
import 'package:flutter_fractals/core/models/fractal_preset.dart';
import 'package:flutter_fractals/core/models/fractal_view_state.dart';
import 'package:flutter_fractals/core/models/number_wall_model.dart';
import 'package:flutter_fractals/core/modules/fractals/number_wall_frame.dart';
import 'package:flutter_fractals/core/modules/fractals/langton_ant_frame.dart';
import 'package:flutter_fractals/core/modules/fractal_module.dart';
import 'package:flutter_fractals/core/modules/burning_ship_degrees.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/core/services/diagnostics/test_logger.dart';
import 'package:flutter_fractals/core/controllers/state/fractal_controller_snapshots.dart';
import 'package:flutter_fractals/core/controllers/input/fractal_effect_input_bounds.dart';
import 'package:flutter_fractals/core/controllers/state/fractal_kaleidoscope_state.dart';
import 'package:flutter_fractals/core/controllers/params/fractal_param_randomizer.dart';
import 'package:flutter_fractals/core/controllers/params/fractal_param_value_normalizer.dart';
import 'package:flutter_fractals/core/controllers/input/fractal_view_input_bounds.dart';
import 'package:flutter_fractals/core/services/platform/runtime_mode_service.dart';
import 'package:flutter_fractals/core/services/storage/preset_store.dart';
import 'package:vector_math/vector_math_64.dart';

/// Manages the state of fractal rendering and user interactions.
///
/// [FractalController] is the central state manager for the fractal viewer.
/// It handles:
/// - **Module selection**: Switching between fractal types
/// - **Parameter updates**: Modifying fractal settings with validation
/// - **View transformations**: Pan, zoom, and rotation
/// - **Preset management**: Applying and randomizing configurations
///
/// This controller uses [ChangeNotifier] for reactive updates and is
/// typically provided via the Provider package.
///
/// {@category State Management}
///
/// Example usage:
/// ```dart
/// final controller = FractalController(registry);
///
/// // Switch fractal type
/// controller.selectModule(registry.byId('julia'));
///
/// // Update a parameter
/// controller.updateParam('iterations', 150);
///
/// // Apply a preset
/// controller.applyPreset(myPreset);
///
/// // Reset to defaults
/// controller.resetSession();
/// ```
class FractalController extends ChangeNotifier {
  static const _curated2DPilotIds = {'mandelbrot', 'burning_ship', 'newton_z3'};

  // Whole-shape framing, independent of the curated opening presets.
  static const _wholeShapeBounds = {
    'mandelbrot': Rect.fromLTRB(-2.5, -1.25, 1, 1.25),
  };

  /// Plane bounds for framing a whole set, when defined for [moduleId].
  static Rect? wholeShapeBoundsFor(String moduleId) =>
      _wholeShapeBounds[moduleId];

  bool _notificationsSuppressed = false;

  void runWithoutNotifications(VoidCallback mutation) {
    final wasSuppressed = _notificationsSuppressed;
    _notificationsSuppressed = true;
    try {
      mutation();
    } finally {
      _notificationsSuppressed = wasSuppressed;
    }
  }

  @override
  void notifyListeners() {
    if (!_notificationsSuppressed) super.notifyListeners();
  }

  static const bool _adaptiveIterationsEnabled = bool.fromEnvironment(
    'ADAPTIVE_ITERATIONS',
    defaultValue: true,
  );
  static const int _adaptiveIterationsMinStep = 8;
  static const double _adaptiveZoomEpsilon = 1.01;

  // Test mode detection - skip timer-based animations in automated tests.
  bool get _isTest => RuntimeModeService.isAutomatedTest;

  /// The module registry containing all available fractal types.
  final ModuleRegistry registry;

  final TestLogger? _logger;
  late FractalModule _module;
  Map<String, Object> _params = {};
  FractalViewState _view = FractalViewState.initial();
  int _viewJumpRevision = 0;
  bool _transparentBackground = false;
  bool _rotationLocked = false;
  bool _glowEnabled = false;
  double _glowSigma = 1.0; // blur radius multiplier: 1.0 = standard
  double _glowIntensity = 0.35; // opacity of glow layer
  bool _fluidModeEnabled = false;
  double _fluidStrength = 1.0;

  // Animation state
  bool _isMorphing = false;
  double _morphProgress = 1.0;
  String? _previousModuleId;
  Timer? _morphTimer;
  Timer? _paramLerpTimer;
  // Mutable target of the running parameter animation; null when idle.
  Map<String, Object>? _paramLerpTarget;
  double _lastAdaptiveZoom = 1.0;
  int _numberWallIngressGeneration = 0;
  NumberWallFrame? _numberWallFrame;
  NumberWallFrame? _numberWallRandomizeUndo;
  bool get canUndoNumberWallRandomization =>
      _module.id == 'number_wall' && _numberWallRandomizeUndo != null;
  Map<String, Object>? _numberWallCandidateParams;
  NumberWallGrid? get numberWallGrid => _numberWallFrame?.grid;
  bool _numberWallPending = false;
  bool get numberWallPending => _numberWallPending;
  NumberWallPrimeStatus? _numberWallStatus;
  NumberWallPrimeStatus? get numberWallStatus => _numberWallStatus;

  /// Invalidate work when the view is reset, hidden, navigated away or frozen.
  void cancelNumberWallRequest() {
    _numberWallIngressGeneration++;
    _numberWallCandidateParams = null;
    if (!_numberWallPending) return;
    _numberWallPending = false;
    _numberWallStatus = NumberWallPrimeStatus.cancelled;
    notifyListeners();
  }

  // Publish cancellation with the edit's final notification, not an
  // intermediate old-state notification. Commit callbacks run after pending
  // clears, so replayed visual flags cannot cancel their own certified frame.
  void _cancelPendingNumberWallRequestForEdit() {
    if (_numberWallPending) {
      runWithoutNotifications(cancelNumberWallRequest);
    }
  }

  /// Creates a new [FractalController] with the given [registry].
  ///
  /// Optionally accepts a [logger] for test instrumentation.
  /// Initializes with the first module in the registry.
  FractalController(this.registry, {TestLogger? logger}) : _logger = logger {
    _module = registry.modules.first;
    _applyPreset(_module.defaultPreset);
    _applyKaleidoscopeModulePolicy(_module.id);
    _lastAdaptiveZoom = _view.zoom;
  }

  /// Whether a module morph transition is in progress.
  bool get isMorphing => _isMorphing;

  /// Progress of the current morph transition (0.0 to 1.0).
  double get morphProgress => _morphProgress;

  /// The previous module ID during a morph transition.
  String? get previousModuleId => _previousModuleId;

  /// The currently selected fractal module.
  ///
  /// Determines which fractal type is being rendered and
  /// what parameters are available.
  FractalModule get module => _module;

  /// Current parameter values keyed by parameter ID.
  ///
  /// These are passed to the shader each frame via [FractalRenderState].
  /// Public reads receive a read-only snapshot; use [updateParam] to mutate.
  Map<String, Object> get params => snapshotFractalControllerParams(_params);

  /// Increases when the view jumps to a new target that is not a gesture
  /// step: reset, preset view or loaded state. Renderers stop leftover
  /// gesture motion when it changes, so the target is not overwritten.
  int get viewJumpRevision => _viewJumpRevision;

  /// Current view state (pan, zoom, rotation).
  ///
  /// Updated by gesture handlers and preset application.
  /// Public reads receive cloned vectors; use view update methods to mutate.
  FractalViewState get view => snapshotFractalControllerView(_view);

  /// Whether the fractal should render with a transparent background.
  ///
  /// Used for transparent PNG export.
  bool get transparentBackground => _transparentBackground;

  /// Whether gesture-based rotation is locked.
  bool get rotationLocked => _rotationLocked;

  bool get glowEnabled => _glowEnabled;
  double get glowSigma => _glowSigma;
  double get glowIntensity => _glowIntensity;
  bool get fluidModeEnabled => _fluidModeEnabled;
  double get fluidStrength => _fluidStrength;

  // Kaleidoscope state
  bool _kaleidoscopeEnabled = false;
  int _kaleidoscopeSectors = 8;
  bool _kaleidoscopeMirror = true;
  double _kaleidoscopeRotation = 0.0;
  int _kaleidoscopeMirrorMode =
      0; // 0=alternado, 1=doble, 2=triple, 3=sin espejo
  FractalKaleidoscopeState? _kaleidoscopeRestoreAfterForcedModule;

  bool get kaleidoscopeEnabled => _kaleidoscopeEnabled;
  int get kaleidoscopeSectors => _kaleidoscopeSectors;
  bool get kaleidoscopeMirror => _kaleidoscopeMirror;
  double get kaleidoscopeRotation => _kaleidoscopeRotation;
  int get kaleidoscopeMirrorMode => _kaleidoscopeMirrorMode;

  void setKaleidoscopeEnabled(bool enabled) {
    // Force enabled for kaleidoscope modules.
    if (FractalKaleidoscopeModulePolicy.isForcedModuleId(_module.id)) {
      enabled = true;
    }
    if (_kaleidoscopeEnabled != enabled) {
      _cancelPendingNumberWallRequestForEdit();
      _kaleidoscopeEnabled = enabled;
      notifyListeners();
      _logChange('stateChange', 'kaleidoscopeEnabled',
          enabled ? 'Kaleidoscope enabled' : 'Kaleidoscope disabled',
          metadata: {'enabled': enabled});
    }
  }

  void setKaleidoscopeSectors(int sectors) {
    // Preserve the controls' even-sector contract. Reflections affect artwork
    // inside each sector; the renderer keeps destination wedges fixed.
    final clamped = sectors.clamp(4, 16);
    final even = clamped - (clamped % 2);
    if (_kaleidoscopeSectors != even) {
      _cancelPendingNumberWallRequestForEdit();
      _kaleidoscopeSectors = even;
      notifyListeners();
      _logChange(
          'stateChange', 'kaleidoscopeSectors', 'Kaleidoscope sectors updated',
          metadata: {'sectors': even});
    }
  }

  void setKaleidoscopeMirror(bool mirror) {
    if (_kaleidoscopeMirror != mirror) {
      _cancelPendingNumberWallRequestForEdit();
      _kaleidoscopeMirror = mirror;
      notifyListeners();
      _logChange(
          'stateChange', 'kaleidoscopeMirror', 'Kaleidoscope mirror updated',
          metadata: {'mirror': mirror});
    }
  }

  void setKaleidoscopeMirrorMode(int mode) {
    final clamped = mode.clamp(0, 3);
    if (_kaleidoscopeMirrorMode != clamped) {
      _cancelPendingNumberWallRequestForEdit();
      _kaleidoscopeMirrorMode = clamped;
      notifyListeners();
      _logChange('stateChange', 'kaleidoscopeMirrorMode',
          'Kaleidoscope mirror mode updated',
          metadata: {'mode': clamped});
    }
  }

  void setKaleidoscopeRotation(double rotation) {
    final normalized = FractalEffectInputBounds.normalizeKaleidoscopeRotation(
      candidate: rotation,
      current: _kaleidoscopeRotation,
    );
    if (_kaleidoscopeRotation != normalized) {
      _cancelPendingNumberWallRequestForEdit();
      _kaleidoscopeRotation = normalized;
      notifyListeners();
      _logChange('stateChange', 'kaleidoscopeRotation',
          'Kaleidoscope rotation updated',
          metadata: {'rotation': normalized});
    }
  }

  FractalKaleidoscopeState get _kaleidoscopeState => FractalKaleidoscopeState(
        enabled: _kaleidoscopeEnabled,
        sectors: _kaleidoscopeSectors,
        mirror: _kaleidoscopeMirror,
        rotation: _kaleidoscopeRotation,
        mirrorMode: _kaleidoscopeMirrorMode,
      );

  void _setKaleidoscopeState(FractalKaleidoscopeState state) {
    _kaleidoscopeEnabled = state.enabled;
    _kaleidoscopeSectors = state.sectors;
    _kaleidoscopeMirror = state.mirror;
    _kaleidoscopeRotation = state.rotation;
    _kaleidoscopeMirrorMode = state.mirrorMode;
  }

  void _applyKaleidoscopeModulePolicy(String moduleId) {
    final transition = FractalKaleidoscopeModulePolicy.transitionForModule(
      moduleId: moduleId,
      current: _kaleidoscopeState,
      restoreAfterForcedModule: _kaleidoscopeRestoreAfterForcedModule,
    );
    _setKaleidoscopeState(transition.effective);
    _kaleidoscopeRestoreAfterForcedModule = transition.restoreAfterForcedModule;
  }

  /// Switches to a different fractal module.
  ///
  /// The [module] must be a valid module from the registry.
  /// Applies the module's default preset after switching. Values in
  /// [initialParams] replace preset values before listeners are notified, so a
  /// renderer never observes a partially configured module.
  /// Triggers a smooth morph transition animation.
  ///
  /// No-op if [module] is already the current module, unless [resetView] is true.
  void selectModule(
    FractalModule module, {
    bool animate = true,
    bool resetView = false,
    Map<String, Object> initialParams = const {},
  }) {
    if (burningShipDegrees[module.id] case final power?) {
      _paramLerpTimer?.cancel();
      cancelNumberWallRequest();
      final previousId = _module.id;
      _numberWallStatus = null;
      runWithoutNotifications(() => _commitLoadedState(
            module: registry.byId('burning_ship'),
            params: {
              ...module.defaultPreset.params,
              'power': power,
              ...initialParams
            },
            view: burningShipDegreeView(module.id, module.defaultPreset.view),
            transparentBackground: _transparentBackground,
            animateModule: false,
          ));
      if (animate && previousId != _module.id) {
        _startMorphTransition(previousId);
      }
      notifyListeners();
      return;
    }
    cancelNumberWallRequest();
    _paramLerpTimer?.cancel();
    if (module.id == 'number_wall') {
      if (_module.id != module.id && initialParams.isEmpty) {
        _module = module;
        _numberWallFrame = null;
        _applyPreset(module.defaultPreset);
      }
      unawaited(loadState(
        module: module,
        params: {...module.defaultPreset.params, ...initialParams},
        view: resetView ? module.defaultPreset.view : _view,
        transparentBackground: _transparentBackground,
        animateModule: false,
      ));
      return;
    }
    _numberWallStatus = null;
    _numberWallRandomizeUndo = null;
    if (_module.id == module.id) {
      if (resetView) {
        this.resetView();
      }
      return;
    }

    _paramLerpTimer?.cancel();
    _numberWallIngressGeneration++;
    final previousId = _module.id;
    _module = module;
    _applyPreset(module.defaultPreset, paramOverrides: initialParams);
    if (resetView) {
      _resetViewState();
    }

    if (animate) {
      _startMorphTransition(previousId);
    }

    _applyKaleidoscopeModulePolicy(module.id);

    notifyListeners();
    _logChange('stateChange', 'moduleSwitch', 'Switched to ${module.id}');
  }

  /// Starts a morph transition animation between fractal types.
  void _startMorphTransition(String fromModuleId) {
    // Skip timer-based animations in test mode
    if (_isTest) {
      _morphProgress = 1.0;
      _isMorphing = false;
      return;
    }

    _previousModuleId = fromModuleId;
    _isMorphing = true;
    _morphProgress = 0.0;

    HapticFeedback.lightImpact();

    _morphTimer?.cancel();

    const duration = Duration(milliseconds: 600);
    const fps = 60;
    final steps = (duration.inMilliseconds / (1000 / fps)).round();
    var step = 0;

    _morphTimer = Timer.periodic(
      Duration(milliseconds: 1000 ~/ fps),
      (timer) {
        step++;
        // Use ease-out cubic curve
        final t = step / steps;
        _morphProgress = 1.0 - pow(1.0 - t, 3);
        notifyListeners();

        if (step >= steps) {
          timer.cancel();
          _morphProgress = 1.0;
          _isMorphing = false;
          _previousModuleId = null;
          notifyListeners();
        }
      },
    );
  }

  /// Updates a single fractal parameter.
  ///
  /// The [id] must match a parameter defined in the current module.
  /// The [value] is automatically clamped to the parameter's valid range.
  ///
  /// Example:
  /// ```dart
  /// controller.updateParam('iterations', 200);
  /// controller.updateParam('colorScheme', 2);
  /// ```
  void updateParam(String id, Object value) {
    if (_module.id == 'number_wall') {
      if (id == 'prime') return;
      final schema = _findParam(id);
      if (schema == null) return;
      if (_numberWallFrame != null &&
          const {
            'colorMode',
            'colorScheme',
            'foregroundColor',
            'zeroColor',
            'backgroundColor',
            'showGrid',
            'randomizeModulus',
            'randomSeed'
          }.contains(id)) {
        cancelNumberWallRequest();
        _params = {..._params, id: normalizeFractalParamValue(schema, value)};
        _numberWallFrame =
            NumberWallFrame(Map.unmodifiable(_params), _numberWallFrame!.grid);
        notifyListeners();
        return;
      }
      final next = {
        ...(_numberWallCandidateParams ?? _params),
        // A non-prime edit cancels certification of any uncommitted modulus.
        'prime': _params['prime']!,
        id: normalizeFractalParamValue(schema, value),
      };
      if (id == 'rows') {
        next['columnStart'] = max((next['rows'] as num).toInt() - 1,
            (next['columnStart'] as num).toInt());
      }
      unawaited(loadState(
          module: _module,
          params: next,
          view: _view,
          transparentBackground: _transparentBackground));
      return;
    }
    final schema = _findParam(id);
    if (schema == null ||
        (schema.type == FractalParamType.turnRule &&
            normalizeLangtonAntRule(value) == null)) {
      return;
    }
    _cancelPendingNumberWallRequestForEdit();
    _paramLerpTimer?.cancel();
    _params = Map<String, Object>.from(_params);
    _params[id] = normalizeFractalParamValue(schema, value);
    notifyListeners();
    _logChange('stateChange', 'paramUpdate', 'Updated $id',
        metadata: {'value': value.toString()});
  }

  /// Applies a preset, setting all parameters and view state.
  ///
  /// The [preset] should match the current module (by moduleId).
  /// Missing parameters use module defaults, except that the reframed 2D
  /// pilots retain the original palette fallback for partial saves.
  Future<void> applyPreset(FractalPreset preset) async {
    _paramLerpTimer?.cancel();
    if (preset.moduleId == 'number_wall') {
      await loadState(
          module: registry.byId(preset.moduleId),
          params: preset.params,
          view: preset.view,
          transparentBackground: _transparentBackground);
      return;
    }
    cancelNumberWallRequest();
    if (burningShipDegrees[preset.moduleId] case final power?) {
      _module = registry.byId('burning_ship');
      _applyPreset(preset.copyWith(
        moduleId: 'burning_ship',
        params: {'power': power, ...preset.params},
        view: burningShipDegreeView(preset.moduleId, preset.view),
      ));
      _applyKaleidoscopeModulePolicy(_module.id);
    } else {
      _applyPreset(preset);
    }
    notifyListeners();
    _logChange('stateChange', 'presetApply', 'Applied preset ${preset.name}');
  }

  Future<NumberWallPrimeStatus> applyNumberWallPrime(String value,
      {int maxTrialDivisions =
          NumberWallPrimeValidator.defaultMaxTrialDivisions}) async {
    if (_module.id != 'number_wall') return NumberWallPrimeStatus.cancelled;
    return _loadNumberWallState(
      generation: ++_numberWallIngressGeneration,
      module: _module,
      params: {...(_numberWallCandidateParams ?? _params), 'prime': value},
      view: _view,
      transparentBackground: _transparentBackground,
      animateModule: false,
      maxTrialDivisions: maxTrialDivisions,
    );
  }

  /// Resets all parameters to the module's default values.
  ///
  /// Does not affect the view state (pan, zoom, rotation).
  void resetParams() {
    cancelNumberWallRequest();
    if (_module.id == 'number_wall') {
      unawaited(loadState(
          module: _module,
          params: _module.defaultPreset.params,
          view: _view,
          transparentBackground: _transparentBackground));
      return;
    }
    _paramLerpTimer?.cancel();
    _params = _normalizedParamsForPreset(_module.defaultPreset);
    notifyListeners();
    _logChange('stateChange', 'reset', 'Reset params to default');
  }

  /// Resets the camera without changing fractal parameters.
  ///
  /// With a [viewport], fits known 2D bounds or the 3D default camera.
  /// Otherwise, resets to centered pan, 1.0 zoom, and zero rotation.
  void resetView({Size? viewport}) {
    cancelNumberWallRequest();
    _resetViewState(viewForReset(viewport: viewport));
    notifyListeners();
    _logChange('stateChange', 'reset', 'Reset view');
  }

  /// Computes the camera [resetView] would use without changing it.
  FractalViewState viewForReset({Size? viewport}) {
    if (viewport != null && !viewport.isEmpty && viewport.isFinite) {
      final bounds = _wholeShapeBounds[_module.id];
      if (bounds != null) return fitPlaneBounds(bounds, viewport);
      if (_module.dimension == FractalDimension.threeD) {
        return _module.defaultPreset.view.fitRayMarchedPortrait(viewport);
      }
    }
    return FractalViewState.initial();
  }

  void _resetViewState([FractalViewState? view]) {
    _view = view ?? FractalViewState.initial();
    _viewJumpRevision++;
    _lastAdaptiveZoom = _view.zoom;
  }

  /// Resets the entire session state.
  ///
  /// Restores parameters to defaults, resets view state,
  /// and disables transparent background. The selected module
  /// remains unchanged.
  void resetSession() {
    cancelNumberWallRequest();
    if (_module.id == 'number_wall') {
      unawaited(loadState(
          module: _module,
          params: _module.defaultPreset.params,
          view: _module.defaultPreset.view));
      return;
    }
    _paramLerpTimer?.cancel();
    _applyPreset(_module.defaultPreset);
    // Pilot sessions keep their curated framing; other modules retain the
    // neutral session reset (distinct from applying a preset).
    if (_module.id != 'mandelbulb' &&
        _module.id != 'mandelbox' &&
        !_curated2DPilotIds.contains(_module.id)) {
      _resetViewState();
    }
    _transparentBackground = false;
    _rotationLocked = false;
    notifyListeners();
    _logChange('stateChange', 'reset', 'Reset session');
  }

  /// Randomizes parameters while keeping the current palette and quality.
  ///
  /// If no parameter can be randomized, switches immediately to a different
  /// built-in preset when the module has at least two.
  void randomizeParams({bool animate = true, Random? random}) {
    final source = random ?? Random();
    if (_module.id == 'number_wall') {
      unawaited(randomizeNumberWall(seed: source.nextInt(0x7fffffff)));
      return;
    }
    cancelNumberWallRequest();
    (String, Object)? alternative;
    for (final param in _module.parameters) {
      final value = _alternateRandomValue(param);
      if (value != null) {
        alternative = (param.id, value);
        break;
      }
    }
    if (alternative == null) {
      _randomizeBuiltInPreset(source);
      return;
    }
    final target = {
      for (final param in _module.parameters)
        param.id: _preserveOnRandomize(param)
            ? (_params[param.id] ?? param.defaultValue)
            : randomFractalParamValue(param, source),
    };
    // A draw can land back on the current state (for example, a rounded
    // Julia seed). Use a known alternative rather than retry indefinitely.
    if (mapEquals(target, _params)) {
      target[alternative.$1] = alternative.$2;
    }
    if (!animate) {
      _paramLerpTimer?.cancel();
      _params = target;
      notifyListeners();
    } else {
      _startParamLerp(target);
    }
    _logChange(
      'stateChange',
      'randomize',
      'Randomized params for ${_module.id}',
    );
  }

  void _randomizeBuiltInPreset(Random random) {
    final presets = _module.builtInPresets;
    if (presets.length < 2) return;

    final preserved = {
      for (final param in _module.parameters)
        if (_preserveOnRandomize(param))
          param.id: _params[param.id] ?? param.defaultValue,
    };
    final candidates = <(Map<String, Object>, FractalViewState)>[];
    for (final preset in presets) {
      final params = _normalizedParamsForPreset(
        preset,
        paramOverrides: preserved,
      );
      final view = _normalizedViewForSnapshot(preset.view);
      // Compare the state that would actually be applied, not the preset ID,
      // raw camera, or the palette and quality values that we override.
      if (view.pan != _view.pan ||
          view.zoom != _view.zoom ||
          view.rotation != _view.rotation ||
          view.deepAnchor != _view.deepAnchor ||
          view.trajectory != _view.trajectory ||
          !mapEquals(params, _params)) {
        candidates.add((params, view));
      }
    }
    if (candidates.isEmpty) return;

    final (params, view) = candidates[random.nextInt(candidates.length)];
    _paramLerpTimer?.cancel();
    _params = params;
    _resetViewState(view);
    notifyListeners();
    _logChange(
      'stateChange',
      'randomize',
      'Randomized preset for ${_module.id}',
    );
  }

  /// One manual, reproducible action. A custom modulus is never replaced unless
  /// the user explicitly opts into the six certified quick-pick primes.
  Future<bool> randomizeNumberWall({int? seed}) async {
    if (_module.id != 'number_wall' || _numberWallFrame == null) return false;
    final previous =
        NumberWallFrame(Map.unmodifiable(_params), _numberWallFrame!.grid);
    final materializedSeed =
        (seed ?? Random().nextInt(0x7fffffff)) & 0x7fffffff;
    final random = Random(materializedSeed);
    final sources =
        _module.parameters.firstWhere((p) => p.id == 'source').options;
    const primes = ['2', '3', '5', '7', '11', '13'];
    final next = <String, Object>{
      ..._params,
      'randomSeed': materializedSeed,
      'source': sources[random.nextInt(sources.length)].value,
      'colorScheme': random.nextInt(64),
      'backgroundColor': random.nextInt(0x404040),
      'foregroundColor': random.nextInt(0x1000000),
      'zeroColor': 0x808080 | random.nextInt(0x1000000),
      if (_params['randomizeModulus'] == true)
        'prime': primes[random.nextInt(primes.length)],
    };
    final committed = await loadState(
        module: _module,
        params: next,
        view: _view,
        transparentBackground: _transparentBackground);
    if (committed) {
      _numberWallRandomizeUndo = previous;
      notifyListeners();
    }
    return committed;
  }

  bool undoNumberWallRandomization() {
    final previous = _numberWallRandomizeUndo;
    if (_module.id != 'number_wall' || previous == null) return false;
    cancelNumberWallRequest();
    _numberWallRandomizeUndo = null;
    _numberWallFrame = previous;
    _numberWallStatus = NumberWallPrimeStatus.verifiedPrime;
    _commitLoadedState(
        module: _module,
        params: previous.params,
        view: _view,
        transparentBackground: _transparentBackground,
        animateModule: false);
    return true;
  }

  bool _preserveOnRandomize(FractalParameter param) =>
      param.preserveOnRandomize ||
      param.id == 'colorScheme' ||
      param.id == 'colorCycleSpeed' ||
      param.id == 'iterations' ||
      param.id == 'bailout';

  Object? _alternateRandomValue(FractalParameter param) {
    if (_preserveOnRandomize(param)) return null;
    final current = _params[param.id];
    if (param.type == FractalParamType.enumeration) {
      if (param.options.isEmpty) return null;
      final first = param.options.first.value;
      for (final option in param.options.skip(1)) {
        if (option.value != first) {
          return current == first ? option.value : first;
        }
      }
      return null;
    }
    // Numeric draws are monotone after rounding and normalization. Compare
    // the actual outputs: even a nonzero range can snap to one value.
    final low = randomFractalParamValue(param, _RandomEndpoint.low);
    final high = randomFractalParamValue(param, _RandomEndpoint.high);
    if (low == high) return null;
    return current == low ? high : low;
  }

  void _startParamLerp(Map<String, Object> target) {
    final from = Map<String, Object>.from(_params);
    _paramLerpTimer?.cancel();
    final lerpTarget = _paramLerpTarget = Map<String, Object>.from(target);

    const duration = Duration(milliseconds: 600);
    const fps = 60;
    final steps = (duration.inMilliseconds / (1000 / fps)).round();
    var step = 0;

    _paramLerpTimer = Timer.periodic(
      Duration(milliseconds: 1000 ~/ fps),
      (timer) {
        step++;
        final t = (step / steps).clamp(0.0, 1.0);
        if (t >= 1.0) {
          timer.cancel();
          _paramLerpTarget = null;
          _params = lerpTarget;
        } else {
          final eased = 1.0 - pow(1.0 - t, 3);
          _params = _lerpParams(from, lerpTarget, eased);
        }
        notifyListeners();
      },
    );
  }

  Map<String, Object> _lerpParams(
    Map<String, Object> from,
    Map<String, Object> target,
    double t,
  ) {
    return {
      for (final param in _module.parameters)
        param.id: _lerpParamValue(
          param,
          from[param.id] ?? param.defaultValue,
          target[param.id] ?? param.defaultValue,
          t,
        ),
    };
  }

  Object _lerpParamValue(
    FractalParameter param,
    Object from,
    Object target,
    double t,
  ) {
    // The target keeps the current value and can pick up adaptive iterations
    // when the user zooms during the animation.
    if (_preserveOnRandomize(param)) return target;
    if (param.type == FractalParamType.boolean ||
        param.type == FractalParamType.enumeration) {
      return from;
    }
    if (from is num && target is num) {
      final value = from + (target - from) * t;
      return normalizeFractalParamValue(
        param,
        param.type == FractalParamType.integer ? value.round() : value,
      );
    }
    return from;
  }

  /// Updates pan, zoom, and rotation as one camera move.
  ///
  /// Used by animation/export paths so camera interpolation does not fire three
  /// notifications per frame. Gesture callers can opt into adaptive iteration
  /// tuning for zoom-in moves.
  void updateView(
    FractalViewState view, {
    bool adaptIterationsForZoom = false,
  }) {
    cancelNumberWallRequest();
    final pan = view.pan;
    final normalized = FractalViewState(
      pan: Vector2(
        FractalViewInputBounds.normalizePanComponent(
          candidate: pan.x,
          current: _view.pan.x,
        ),
        FractalViewInputBounds.normalizePanComponent(
          candidate: pan.y,
          current: _view.pan.y,
        ),
      ),
      zoom: FractalViewInputBounds.normalizeZoom(
        candidate: view.zoom,
        currentZoom: _view.zoom,
        moduleId: _module.id,
      ),
      rotation: FractalViewInputBounds.normalizeRotation(
        candidate: view.rotation,
        current: _view.rotation,
      ),
      trajectory: view.trajectory?.isCompatibleWith(_module.id) == true
          ? view.trajectory
          : null,
    );
    final zoomingIn =
        normalized.zoom > (_lastAdaptiveZoom * _adaptiveZoomEpsilon);
    _view = normalized;
    _lastAdaptiveZoom = _view.zoom;
    if (adaptIterationsForZoom) {
      _applyAdaptiveIterationsForZoom(
        zoom: _view.zoom,
        zoomingIn: zoomingIn,
      );
    }
    notifyListeners();
  }

  /// Updates the zoom level.
  ///
  /// The [zoom] value is clamped to range [moduleMinZoom, 1e12] to support
  /// deep-zoom exploration before precision fallback kicks in.
  void updateZoom(double zoom) {
    cancelNumberWallRequest();
    final clampedZoom = FractalViewInputBounds.normalizeZoom(
      candidate: zoom,
      currentZoom: _view.zoom,
      moduleId: _module.id,
    );
    final zoomingIn = clampedZoom > (_lastAdaptiveZoom * _adaptiveZoomEpsilon);
    _view = _view.copyWith(zoom: clampedZoom);
    _lastAdaptiveZoom = clampedZoom;

    final autoIterations = _applyAdaptiveIterationsForZoom(
      zoom: clampedZoom,
      zoomingIn: zoomingIn,
    );

    notifyListeners();
    _logChange('userAction', 'zoom', 'Zoom updated', metadata: {
      'zoom': clampedZoom,
      if (autoIterations != null) 'autoIterations': autoIterations,
    });
  }

  /// Updates the 2D pan offset.
  ///
  /// Each component of [pan] is clamped to range [-3.0, 3.0].
  /// Used for 2D fractals to navigate the complex plane.
  void updatePan(Vector2 pan) {
    cancelNumberWallRequest();
    _view = _view.copyWith(
      pan: Vector2(
        FractalViewInputBounds.normalizePanComponent(
          candidate: pan.x,
          current: _view.pan.x,
        ),
        FractalViewInputBounds.normalizePanComponent(
          candidate: pan.y,
          current: _view.pan.y,
        ),
      ),
    );
    notifyListeners();
    _logChange('userAction', 'pan', 'Pan updated',
        metadata: {'x': pan.x, 'y': pan.y});
  }

  /// Updates the 3D rotation angles.
  ///
  /// Used for 3D fractals like Mandelbulb to control camera orientation.
  void updateRotation(Vector3 rotation) {
    _cancelPendingNumberWallRequestForEdit();
    _view = _view.copyWith(
      rotation: FractalViewInputBounds.normalizeRotation(
        candidate: rotation,
        current: _view.rotation,
      ),
    );
    notifyListeners();
  }

  /// Locks or unlocks gesture-based rotation.
  void setRotationLocked(bool value) {
    if (_rotationLocked == value) return;
    _cancelPendingNumberWallRequestForEdit();
    _rotationLocked = value;
    notifyListeners();
    _logChange(
      'stateChange',
      'rotationLock',
      value ? 'Rotation locked' : 'Rotation unlocked',
    );
  }

  /// Toggles gesture-based rotation lock.
  void toggleRotationLock() {
    setRotationLocked(!_rotationLocked);
  }

  void setGlowEnabled(bool value) {
    if (_glowEnabled == value) return;
    _cancelPendingNumberWallRequestForEdit();
    _glowEnabled = value;
    notifyListeners();
  }

  void setGlowSigma(double value) {
    final normalized = FractalEffectInputBounds.normalizeGlowSigma(
      candidate: value,
      current: _glowSigma,
    );
    if (_glowSigma == normalized) return;
    _cancelPendingNumberWallRequestForEdit();
    _glowSigma = normalized;
    notifyListeners();
  }

  void setGlowIntensity(double value) {
    final normalized = FractalEffectInputBounds.normalizeGlowIntensity(
      candidate: value,
      current: _glowIntensity,
    );
    if (_glowIntensity == normalized) return;
    _cancelPendingNumberWallRequestForEdit();
    _glowIntensity = normalized;
    notifyListeners();
  }

  void setFluidModeEnabled(bool value) {
    if (_fluidModeEnabled == value) return;
    _cancelPendingNumberWallRequestForEdit();
    _fluidModeEnabled = value;
    notifyListeners();
  }

  void setFluidStrength(double value) {
    final normalized = FractalEffectInputBounds.normalizeFluidStrength(
      candidate: value,
      current: _fluidStrength,
    );
    if (_fluidStrength == normalized) return;
    _cancelPendingNumberWallRequestForEdit();
    _fluidStrength = normalized;
    notifyListeners();
  }

  /// Sets whether the background should be transparent.
  ///
  /// When [value] is true, the shader renders background pixels
  /// with alpha=0, suitable for transparent PNG export.
  void setTransparentBackground(bool value) {
    if (_transparentBackground == value) return;
    _cancelPendingNumberWallRequestForEdit();
    _transparentBackground = value;
    notifyListeners();
  }

  void _logChange(String type, String category, String message,
      {Map<String, dynamic>? metadata}) {
    _logger?.log(LogEvent(
      timestamp: DateTime.now(),
      type: type,
      category: category,
      message: message,
      metadata: metadata,
    ));

    if (RuntimeModeService.playwrightCatalogSmoke) {
      print('PLAYWRIGHT_FRACTAL_CONTROLLER:${jsonEncode({
            'type': type,
            'category': category,
            'moduleId': _module.id,
            'message': message,
            if (metadata != null) 'metadata': metadata,
          })}');
    }
  }

  @override
  void dispose() {
    _numberWallIngressGeneration++;
    _morphTimer?.cancel();
    _paramLerpTimer?.cancel();
    super.dispose();
  }

  void _applyPreset(
    FractalPreset preset, {
    Map<String, Object> paramOverrides = const {},
  }) {
    _params = _normalizedParamsForPreset(
      preset,
      paramOverrides: paramOverrides,
    );
    _applyViewSnapshot(preset.view);
  }

  Map<String, Object> _normalizedParamsForPreset(
    FractalPreset preset, {
    Map<String, Object> paramOverrides = const {},
  }) {
    final merged = {...preset.params, ...paramOverrides};
    final clamped = <String, Object>{};
    for (final param in _module.parameters) {
      clamped[param.id] = normalizeFractalParamValue(
        param,
        merged[param.id] ?? _defaultForMissingParam(param),
      );
    }
    return clamped;
  }

  Object _defaultForMissingParam(FractalParameter param) {
    // New/reset presets supply an explicit scheme. Partial Mandelbrot replays
    // use the previous opening scheme; the other 2D pilots keep their fallback.
    if (param.id == 'colorScheme' && _curated2DPilotIds.contains(_module.id)) {
      return _module.id == 'mandelbrot' ? 1 : 0;
    }
    return param.defaultValue;
  }

  void _applyViewSnapshot(FractalViewState view) =>
      _resetViewState(_normalizedViewForSnapshot(view));

  FractalViewState _normalizedViewForSnapshot(FractalViewState view) {
    // Recognize legacy shader-space coordinates within the old intended
    // frame. Those ranges are disjoint from today's bounded local pan.
    double localPan(double saved, double origin) {
      final local = saved - origin;
      return local >= FractalViewInputBounds.minPan &&
              local <= FractalViewInputBounds.maxPan
          ? local
          : saved;
    }

    switch (_module.id) {
      case 'zeta_newton':
        final pan = view.pan;
        pan.y = localPan(pan.y, 16.0);
        view = view.copyWith(pan: pan);
      case 'bessel_zero_field':
        final pan = view.pan;
        pan.x = localPan(pan.x, 10.0);
        view = view.copyWith(pan: pan);
    }
    return FractalViewInputBounds.normalizeView(
      candidate: view,
      current: _view,
      moduleId: _module.id,
    );
  }

  int? _applyAdaptiveIterationsForZoom({
    required double zoom,
    required bool zoomingIn,
  }) {
    if (_module.id == 'fibonacci_complex_julia' ||
        !_adaptiveIterationsEnabled ||
        !zoomingIn) {
      return null;
    }
    if (_module.dimension != FractalDimension.twoD) {
      return null;
    }

    final iterationsSchema = _findParam('iterations');
    if (iterationsSchema == null ||
        iterationsSchema.type != FractalParamType.integer) {
      return null;
    }

    final minIterations = iterationsSchema.min.round();
    final maxIterations = iterationsSchema.max.round();
    final currentValue = _params['iterations'];
    final currentIterations = currentValue is num
        ? currentValue.round()
        : (iterationsSchema.defaultValue as num).round();
    final baseIterations = (iterationsSchema.defaultValue as num).round();

    final targetIterations = _suggestIterationsForZoom(
      zoom: zoom,
      baseIterations: baseIterations,
      minIterations: minIterations,
      maxIterations: maxIterations,
    );
    if (targetIterations <= currentIterations) {
      return null;
    }

    final delta = targetIterations - currentIterations;
    final step = delta >= 256
        ? 64
        : delta >= 96
            ? 32
            : delta >= 32
                ? 16
                : _adaptiveIterationsMinStep;
    final nextIterations =
        (currentIterations + step).clamp(minIterations, maxIterations);
    if (nextIterations <= currentIterations) {
      return null;
    }

    _params = Map<String, Object>.from(_params);
    _params['iterations'] = nextIterations;
    // A running randomize animation would blend this increase away; raise
    // its target so the animation ends at or above the adapted value.
    final lerpTarget = _paramLerpTarget;
    if (lerpTarget != null && (_paramLerpTimer?.isActive ?? false)) {
      final targetValue = lerpTarget['iterations'];
      if (targetValue is! num || targetValue < nextIterations) {
        lerpTarget['iterations'] = nextIterations;
      }
    }
    _logChange(
      'stateChange',
      'adaptiveIterations',
      'Adaptive iterations increased',
      metadata: {
        'module': _module.id,
        'zoom': zoom,
        'from': currentIterations,
        'to': nextIterations,
        'target': targetIterations,
      },
    );
    return nextIterations;
  }

  int _suggestIterationsForZoom({
    required double zoom,
    required int baseIterations,
    required int minIterations,
    required int maxIterations,
  }) {
    final safeZoom = max(1.0, zoom);
    final zoomOctaves = log(safeZoom) / ln2;
    final extra = max(0, (zoomOctaves * 48.0).round());
    final raw = baseIterations + extra;
    // Snap to a small step to avoid jittery one-by-one jumps.
    final snapped = ((raw + 3) ~/ 4) * 4;
    return snapped.clamp(minIterations, maxIterations);
  }

  FractalParameter? _findParam(String id) {
    for (final param in _module.parameters) {
      if (param.id == id) {
        return param;
      }
    }
    return null;
  }

  /// Alias for [view] for backward compatibility.
  FractalViewState get viewState => view;

  /// The currently selected fractal module (alias for [module]).
  FractalModule get currentModule => _module;

  /// Loads a complete state from another controller or snapshot.
  ///
  /// This initializes the controller from a full state including
  /// module, parameters, view state, and transparency setting.
  /// Parameters are clamped to the target module's schema.
  ///
  /// Can accept either a [module] object directly or a [moduleId] string.
  /// Legacy IDs resolve to their renamed modules; unknown IDs are rejected.
  /// Returns false for rejected, superseded or no-longer-owned requests.
  /// [shouldCommit] is a synchronous ownership guard, rechecked after async
  /// certification. Replay effects belong in [onCommitted], never before it.
  Future<bool> loadState({
    FractalModule? module,
    String? moduleId,
    required Map<String, Object> params,
    required FractalViewState view,
    bool transparentBackground = false,
    bool animateModule = false,
    VoidCallback? onCommitted,
    bool Function()? shouldCommit,
  }) async {
    if (!(shouldCommit?.call() ?? true)) return false;
    var targetModule = module;
    if (targetModule == null && moduleId != null) {
      final alias = legacyModuleIdAliases.entries
          .where((entry) => entry.value.contains(moduleId))
          .firstOrNull;
      final resolvedId = alias?.key ?? moduleId;
      targetModule = registry.modules
          .where((candidate) => candidate.id == resolvedId)
          .firstOrNull;
      if (targetModule == null) return false;
    }
    targetModule ??= _module;
    _paramLerpTimer?.cancel();
    if (burningShipDegrees[targetModule.id] case final power?) {
      params = {'power': power, ...params};
      view = burningShipDegreeView(targetModule.id, view);
      targetModule = registry.byId('burning_ship');
    }
    if (targetModule.id == 'number_wall') {
      final generation = ++_numberWallIngressGeneration;
      final status = await _loadNumberWallState(
        generation: generation,
        module: targetModule,
        params: params,
        view: view,
        transparentBackground: transparentBackground,
        animateModule: animateModule,
        onCommitted: onCommitted,
        shouldCommit: shouldCommit,
      );
      return status == NumberWallPrimeStatus.verifiedPrime &&
          generation == _numberWallIngressGeneration;
    }
    cancelNumberWallRequest();
    _numberWallStatus = null;
    _commitLoadedState(
      module: targetModule,
      params: params,
      view: view,
      transparentBackground: transparentBackground,
      animateModule: animateModule,
      onCommitted: onCommitted,
    );
    return true;
  }

  Future<NumberWallPrimeStatus> _loadNumberWallState({
    required int generation,
    required FractalModule module,
    required Map<String, Object> params,
    required FractalViewState view,
    required bool transparentBackground,
    required bool animateModule,
    VoidCallback? onCommitted,
    bool Function()? shouldCommit,
    int maxTrialDivisions = NumberWallPrimeValidator.defaultMaxTrialDivisions,
  }) async {
    _numberWallPending = true;
    _numberWallStatus = null;
    final normalized = <String, Object>{
      for (final param in module.parameters)
        param.id: param.id == 'prime'
            ? (params[param.id] ?? '')
            : normalizeFractalParamValue(
                param, params[param.id] ?? param.defaultValue),
    };
    // Reentrant edits must see the complete latest candidate, not old settings.
    _numberWallCandidateParams = normalized;
    notifyListeners();
    final result = await NumberWallFrame.prepare(
      normalized,
      previous: _numberWallFrame,
      maxTrialDivisions: maxTrialDivisions,
      isCancelled: () =>
          generation != _numberWallIngressGeneration ||
          !(shouldCommit?.call() ?? true),
    );
    if (generation != _numberWallIngressGeneration)
      return NumberWallPrimeStatus.cancelled;
    if (!(shouldCommit?.call() ?? true)) {
      cancelNumberWallRequest();
      return NumberWallPrimeStatus.cancelled;
    }
    _numberWallPending = false;
    _numberWallCandidateParams = null;
    _numberWallStatus = result.status;
    final frame = result.frame;
    if (frame == null) {
      notifyListeners();
      return result.status;
    }
    _numberWallFrame = frame;
    _commitLoadedState(
      module: module,
      params: frame.params,
      view: view,
      transparentBackground: transparentBackground,
      animateModule: false,
      onCommitted: onCommitted,
    );
    return result.status;
  }

  void _commitLoadedState({
    required FractalModule module,
    required Map<String, Object> params,
    required FractalViewState view,
    required bool transparentBackground,
    required bool animateModule,
    VoidCallback? onCommitted,
  }) {
    if (module.id != 'number_wall') _numberWallRandomizeUndo = null;
    if (module.id != _module.id) {
      if (animateModule) {
        selectModule(module, animate: true);
      } else {
        _module = module;
      }
    }
    _applyKaleidoscopeModulePolicy(_module.id);
    final clamped = <String, Object>{};
    for (final param in _module.parameters) {
      clamped[param.id] = normalizeFractalParamValue(
        param,
        params[param.id] ?? _defaultForMissingParam(param),
      );
    }
    _params = clamped;
    _applyViewSnapshot(view);
    _transparentBackground = transparentBackground;
    onCommitted?.call();
    notifyListeners();
    _logChange('stateChange', 'loadState', 'Loaded state for ${_module.id}');
  }
}

/// Exercises the edges of the existing draw and normalization rules without
/// consuming the caller's random stream.
enum _RandomEndpoint implements Random {
  low,
  high;

  @override
  bool nextBool() => this == high;

  @override
  double nextDouble() => this == low ? 0.0 : 0.9999999999999999;

  @override
  int nextInt(int max) => this == low ? 0 : max - 1;
}
