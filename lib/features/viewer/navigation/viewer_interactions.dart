part of '../fractal_viewer_screen.dart';

/// Rotates a screen-relative pan step (e.g. "left" = (-step, 0)) into world
/// space, matching the rotation convention used by drag/fling panning in
/// [_GestureHandlerMixin._screenDeltaToWorldDelta]. For an unrotated view
/// this is the identity, so the common case is unchanged.
Vector2 _rotatedKeyboardPanStep(double dx, double dy, double rotationZ) {
  final cosR = math.cos(rotationZ);
  final sinR = math.sin(rotationZ);
  return Vector2(dx * cosR + dy * sinR, -dx * sinR + dy * cosR);
}

KeyEventResult _viewerOnKeyEvent(
  _FractalViewerScreenState state,
  BuildContext context,
  KeyEvent event,
) {
  if (event is! KeyDownEvent) {
    return KeyEventResult.ignored;
  }
  // The export overlay blocks pointers only; keys must not move a frozen view.
  if (state.isNavigationBlocked) {
    return KeyEventResult.ignored;
  }

  final controller = state._activeController(context);
  const panStep = 0.08;

  if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
    final view = controller.view;
    final step = _rotatedKeyboardPanStep(-panStep, 0, view.rotation.z);
    controller.updatePan(view.pan + step);
    state._onAutoExploreUserCorrection();
    return KeyEventResult.handled;
  }
  if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
    final view = controller.view;
    final step = _rotatedKeyboardPanStep(panStep, 0, view.rotation.z);
    controller.updatePan(view.pan + step);
    state._onAutoExploreUserCorrection();
    return KeyEventResult.handled;
  }
  if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
    final view = controller.view;
    final step = _rotatedKeyboardPanStep(0, -panStep, view.rotation.z);
    controller.updatePan(view.pan + step);
    state._onAutoExploreUserCorrection();
    return KeyEventResult.handled;
  }
  if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
    final view = controller.view;
    final step = _rotatedKeyboardPanStep(0, panStep, view.rotation.z);
    controller.updatePan(view.pan + step);
    state._onAutoExploreUserCorrection();
    return KeyEventResult.handled;
  }
  if (event.logicalKey == LogicalKeyboardKey.minus ||
      event.logicalKey == LogicalKeyboardKey.numpadSubtract) {
    final view = controller.view;
    controller.updateZoom(view.zoom / 1.2);
    state._onAutoExploreUserCorrection();
    return KeyEventResult.handled;
  }
  if (event.logicalKey == LogicalKeyboardKey.equal ||
      event.logicalKey == LogicalKeyboardKey.numpadAdd) {
    final view = controller.view;
    controller.updateZoom(view.zoom * 1.2);
    state._onAutoExploreUserCorrection();
    return KeyEventResult.handled;
  }
  if (event.logicalKey == LogicalKeyboardKey.keyR) {
    // Use the canvas framing only when this viewer owns keyboard focus.
    if (state._keyboardFocusNode.hasFocus) {
      state._resetView(controller);
    } else {
      controller.resetView();
    }
    state._onAutoExploreUserCorrection();
    return KeyEventResult.handled;
  }

  return KeyEventResult.ignored;
}

void _viewerEnsureCompareController(
  _FractalViewerScreenState state,
  BuildContext context,
) {
  if (state._compareController != null) return;
  final registry = context.read<ModuleRegistry>();
  state._compareController = FractalController(registry);

  // Initialize B from A.
  final a = context.read<FractalController>();
  state._compareController!.selectModule(a.module, animate: false);
  for (final entry in a.params.entries) {
    state._compareController!.updateParam(entry.key, entry.value);
  }
  state._compareController!.updateView(a.view);
  state._compareController!.setTransparentBackground(a.transparentBackground);
}

/// Why a module is included or skipped by random viewer navigation.
enum ViewerRandomFractalCandidateReason {
  eligible,
  currentModule,
  diagnosticModule,
  performanceFractal,

  /// The default frame met the flatness threshold in the catalog audit.
  flatDefaultFrame,
}

/// Replayable candidate decision for the random-fractal navigation action.
///
/// The runtime path receives the full registry and used to hide diagnostics via
/// broad substring checks. Keeping the decision pure makes dropped real catalog
/// IDs and leaked debug modules visible in focused tests.
@visibleForTesting
final class ViewerRandomFractalCandidate {
  final String moduleId;
  final ViewerRandomFractalCandidateReason reason;

  const ViewerRandomFractalCandidate._({
    required this.moduleId,
    required this.reason,
  });

  factory ViewerRandomFractalCandidate.fromModule(
    FractalModule module, {
    required String currentModuleId,
    CatalogFamily family = CatalogFamily.core,
  }) {
    if (module.id == currentModuleId) {
      return ViewerRandomFractalCandidate._(
        moduleId: module.id,
        reason: ViewerRandomFractalCandidateReason.currentModule,
      );
    }
    if (family == CatalogFamily.performance) {
      return ViewerRandomFractalCandidate._(
        moduleId: module.id,
        reason: ViewerRandomFractalCandidateReason.performanceFractal,
      );
    }
    if (_isDiagnosticModule(module)) {
      return ViewerRandomFractalCandidate._(
        moduleId: module.id,
        reason: ViewerRandomFractalCandidateReason.diagnosticModule,
      );
    }
    return ViewerRandomFractalCandidate._(
      moduleId: module.id,
      reason: mixFlatDefaultIds.contains(module.id)
          ? ViewerRandomFractalCandidateReason.flatDefaultFrame
          : ViewerRandomFractalCandidateReason.eligible,
    );
  }

  bool get isEligible => reason == ViewerRandomFractalCandidateReason.eligible;

  static const Set<String> _diagnosticModuleIds = {
    'test_always_red',
    'test_uniform_only',
    'test_minimal',
    'test_gl_fragcoord',
    'test_flutter_coord',
    'gpu_gradient',
    'gpu_sampler_diag',
  };

  static bool _isDiagnosticModule(FractalModule module) {
    return _diagnosticModuleIds.contains(module.id) ||
        module.shaderAsset.startsWith('shaders/diagnostic/');
  }
}

Iterable<CatalogEntry> _viewerExploreEntries(ModuleRegistry registry) =>
    CatalogRepository.fromFamilies(coreModules: registry.modules)
        .exploreEntries;

/// Catalog categories that random navigation can currently choose from.
List<String> viewerRandomCategories(ModuleRegistry registry) {
  final categories = <String>{
    for (final entry in _viewerExploreEntries(registry))
      if (ViewerRandomFractalCandidate.fromModule(
        entry.module,
        // Keep the category list stable while browsing: the current module is
        // excluded from the next pick, not from the chooser itself.
        currentModuleId: '',
        family: entry.family,
      ).isEligible)
        entry.category,
  }.toList()
    ..sort();
  return categories;
}

/// Explore-visible modules eligible for the next random pick.
///
/// [includeFlatDefaults] preserves the original pool for Tour and allows the
/// audit to remeasure excluded entries without bypassing the other rules.
@visibleForTesting
List<FractalModule> viewerRandomFractalCandidates(
  ModuleRegistry registry, {
  required String currentModuleId,
  Set<String>? allowedCategories,
  bool includeFlatDefaults = false,
}) {
  final candidates = <FractalModule>[];
  for (final entry in _viewerExploreEntries(registry)) {
    if (allowedCategories != null &&
        !allowedCategories.contains(entry.category)) {
      continue;
    }
    final candidate = ViewerRandomFractalCandidate.fromModule(
      entry.module,
      currentModuleId: currentModuleId,
      family: entry.family,
    );
    if (candidate.isEligible ||
        (includeFlatDefaults &&
            candidate.reason ==
                ViewerRandomFractalCandidateReason.flatDefaultFrame)) {
      candidates.add(entry.module);
    }
  }
  return candidates;
}

Future<void>? _viewerJumpToRandomFractal(
  _FractalViewerScreenState state,
  BuildContext context, {
  Set<String>? allowedCategories,
  bool Function()? canContinue,
}) {
  state._log.info('action', 'Random fractal');
  final registry = context.read<ModuleRegistry>();
  final controller = context.read<FractalController>();
  final candidates = viewerRandomFractalCandidates(
    registry,
    currentModuleId: controller.module.id,
    allowedCategories: allowedCategories,
    // The flat-default exclusion is for manual Mix, not Tour handoffs.
    includeFlatDefaults: canContinue != null,
  );
  if (candidates.isEmpty) return null;
  final rng = math.Random();
  final pick = candidates[rng.nextInt(candidates.length)];
  final paletteParams = pick.parameters.where(
    (param) => param.id == 'colorScheme',
  );
  final initialParams = <String, Object>{};
  if (paletteParams.isNotEmpty) {
    final paletteParam = paletteParams.first;
    final paletteValues = paletteParam.options.isNotEmpty
        ? [for (final option in paletteParam.options) option.value]
        : [
            for (var value = paletteParam.min.ceil();
                value <= paletteParam.max.floor();
                value++)
              value,
          ];
    final defaultPalette =
        pick.defaultPreset.params['colorScheme'] ?? paletteParam.defaultValue;
    paletteValues.remove(defaultPalette);
    if (paletteValues.isNotEmpty) {
      initialParams['colorScheme'] =
          paletteValues[rng.nextInt(paletteValues.length)];
    }
  }

  // Publish the module and palette together. A second update here briefly
  // renders the default palette first, producing a rapid full-screen color
  // flash that is especially unsafe for photosensitive users.
  final reduceMotion = MediaQuery.disableAnimationsOf(context) ||
      (context.read<AccessibilityService?>()?.reducedMotionEnabled ?? false);
  final manualMix = canContinue == null;
  void onCommitted() {
    if (manualMix) {
      state._recordHistory(context, immediate: true);
    } else {
      state._tourFractalsVisited++;
    }
  }

  Future<void> select() async {
    if (canContinue?.call() == false) return;
    // A quick Mix can replace the opening view (or a recent edit) before the
    // history debounce fires. Keep both views without waiting for a frame.
    if (manualMix) state._recordHistory(context, immediate: true);
    if (pick.id == 'number_wall') {
      // Number Wall generates an exact grid before publishing the new view.
      // Wait in the dark when a Tour is fading, and record only on commit.
      await controller.loadState(
        module: pick,
        params: {...pick.defaultPreset.params, ...initialParams},
        view: pick.defaultPreset.view,
        transparentBackground: controller.transparentBackground,
        shouldCommit:
            canContinue ?? () => state.mounted && !state.isNavigationBlocked,
        onCommitted: onCommitted,
      );
    } else {
      controller.selectModule(pick,
          animate: manualMix && !reduceMotion,
          resetView: true,
          initialParams: initialParams);
      onCommitted();
    }
  }

  return manualMix || reduceMotion
      ? select()
      : _viewerFadeToNextFractal(state, select);
}

Future<void> _viewerFadeToNextFractal(
  _FractalViewerScreenState state,
  Future<void> Function() select,
) async {
  final fade = state._autoExploreFade;
  try {
    await fade.forward().orCancel;
    try {
      await select();
    } finally {
      if (state.mounted) await fade.reverse().orCancel;
    }
  } on TickerCanceled {
    // The viewer was disposed during the handoff.
  }
}

void _viewerOnRandomFractalFab(
  _FractalViewerScreenState state,
  BuildContext context,
) {
  // Random jump is an explicit user command; stop auto-zoom first so
  // navigation does not continue moving the view on the newly selected fractal.
  state._autoExploreService?.stop();

  state._jumpToRandomFractal(context);
  AccessibilityService.announce('Random fractal selected');
  HapticService.light();
}
