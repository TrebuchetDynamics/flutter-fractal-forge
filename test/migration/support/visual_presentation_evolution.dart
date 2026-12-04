import 'dart:convert';
import 'dart:io';

// Existing locked test dependencies.
// ignore: depend_on_referenced_packages
import 'package:collection/collection.dart';
// ignore: depend_on_referenced_packages
import 'package:crypto/crypto.dart';
import 'package:yaml/yaml.dart';

import 'baseline_inventory.dart' show baselineNames, canonicalJson;

const visualStageRoot = 'migration/oracles/visual-presentation';
const visualPilotIds = [
  'mandelbrot',
  'burning_ship',
  'newton_z3',
  'mandelbulb',
  'mandelbox',
];
const visualFixture = 'test/shaders/sculptural_surface_fixture.frag';
const visualProofTask = 'VISUAL-RICHNESS-PROOF';
const visualSurfaceTask = 'VISUAL-RICHNESS-SCULPTURAL-SURFACE';
const visualDefaultsTask = 'VISUAL-RICHNESS-CURATED-DEFAULTS';
const shaderCacheRecoveryTask = 'SHADER-CACHE-RECOVERY-01';
const viewerExportStateTask = 'VIEWER-EXPORT-STATE-01';
const presetBatchExportTask = 'PRESET-BATCH-EXPORT-26';
const viewerExportIntegrationTask = 'PR24-VIEWER-EXPORT-INTEGRATION';
const phoneSliderTask = 'PHONE-SINGLE-SLIDER-32';
const directEditControlsTask = 'DIRECT-EDIT-CONTROLS-31';
const overlayHitTargetsTask = 'OVERLAY-HIT-TARGETS-34';
const startupDeepLinksTask = 'STARTUP-DEEP-LINKS-51';
const cpuRenderParamsTask = 'CPU-RENDER-PARAMS-57';
const stateMachineFixesTask = 'STATE-MACHINE-FIXES-49-60';
const catalogAdditionSupportTask = 'CATALOG-ADDITION-SUPPORT-63';
const recamanArcsTask = 'RECAMAN-ARCS-64';
const zetaCriticalStripTask = 'ZETA-CRITICAL-STRIP-65';
const juliaUniformOrderTask = 'JULIA-UNIFORM-ORDER-71';
const escapeTimeUniformDefaultsTask = 'ESCAPE-TIME-UNIFORM-DEFAULTS-72';
const perturbationOrbitCacheKeyTask = 'PERTURBATION-ORBIT-CACHE-KEY-74';
const historyReplayModuleIdTask = 'HISTORY-REPLAY-MODULE-ID-75';
const androidGallerySaveTask = 'ANDROID-GALLERY-SAVE-76';
const mandelbrotDf2Task = 'MANDELBROT-DF2-73';
const exportCaptureSizeLimitTask = 'EXPORT-CAPTURE-SIZE-LIMIT-77';
const diagnosticShareUtf8Task = 'DIAGNOSTIC-SHARE-UTF8-78';
const contactSheetAspectTask = 'CONTACT-SHEET-ASPECT-79';
const wallpaperStyleWorkerTask = 'WALLPAPER-STYLE-WORKER-80';
const unusedHelpersTask = 'UNUSED-HELPERS-82';
const langtonAntTask = 'LANGTON-ANT-96';
const langtonAntPlaybackTask = 'LANGTON-ANT-97';
const ulamSpiralTask = 'ULAM-SPIRAL-111';
const pascalUlamPrimesTask = 'PASCAL-ULAM-PRIMES-112';
const sacksSpiralTask = 'SACKS-SPIRAL-113';
const apollonianGpuHangTask = 'APOLLONIAN-GPU-HANG';
const foldRaymarchBudgetTask = 'FOLD-RAYMARCH-BUDGET-124';
const foldRaymarchBudgetPaths = [
  'shaders/3d_and_hypercomplex/raymarched_volumes/amazing_box_gpu.frag',
  'shaders/3d_and_hypercomplex/raymarched_volumes/hartverdrahtet_gpu.frag',
  'shaders/3d_and_hypercomplex/raymarched_volumes/tglad_formula_gpu.frag',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const renderConfirmFramesTask = 'RENDER-CONFIRM-FRAMES-127';
const renderConfirmFramesPaths = [
  'lib/features/renderer/widgets/renderer/fractal_renderer.dart',
  'lib/features/viewer/fractal_viewer_screen.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const lichtenbergGrowthBudgetTask = 'LICHTENBERG-GROWTH-BUDGET-125';
const lichtenbergGrowthBudgetPaths = [
  'shaders/cellular_and_stochastic/lichtenberg_growth_gpu.frag',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const coralGrowthPositionsTask = 'CORAL-GROWTH-POSITIONS-126';
const coralGrowthPositionsPaths = [
  'shaders/3d_and_hypercomplex/raymarched_volumes/coral_growth_3d_gpu.frag',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const viewerSessionDebounceTask = 'VIEWER-SESSION-DEBOUNCE-128';
const viewerSessionDebouncePaths = [
  'lib/features/viewer/fractal_viewer_screen.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const webReloadCrashGuardTask = 'WEB-RELOAD-CRASH-GUARD-131';
const webReloadCrashGuardPaths = [
  'lib/core/services/platform/deep_link_service.dart',
  'lib/l10n/app_localizations.dart',
  'lib/l10n/app_localizations_en.dart',
  'lib/l10n/app_localizations_es.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const offsetDefaultViewsTask = 'OFFSET-DEFAULT-VIEWS-139';
const offsetDefaultViewsPaths = [
  'lib/core/controllers/fractal_controller.dart',
  'lib/core/modules/builders/escape_time/builder.dart',
  'lib/core/modules/builders/escape_time_catalog/families/convergent_root_finding.dart',
  'lib/core/modules/builders/escape_time_catalog/research_batches/batch_25_ninth_wave_research.dart',
  'shaders/number_theory/bessel_zero_field_gpu.frag',
  'shaders/root_finding/zeta_newton_gpu.frag',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
// Only the two Default/Classic pan translations and Zeta's framing zoom.
const _offsetDefaultViewsDeltaHash =
    'd5f4901e07fd089af1b807b53e430b72fb319997d4f0d043d342fbedf5b21819';
const sharedWebLinkViewPathTask = 'SHARED-WEB-LINK-VIEW-PATH-133';
const sharedWebLinkViewPathPaths = [
  'lib/core/services/platform/deep_link_codec.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const looperNumberWallsTask = 'LOOPER-NUMBER-WALLS-141';
const looperNumberWallsPaths = [
  'lib/features/viewer/fractal_viewer_screen.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const numberWallGenerationTask = 'NUMBER-WALL-GENERATION-140';
const numberWallGenerationPaths = [
  'lib/core/models/number_wall_model.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const fluidWarpRetryTask = 'FLUID-WARP-RETRY-143';
const fluidWarpRetryPaths = [
  'lib/features/renderer/widgets/effects/fluid_warp_effect.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const keepUnreadableEntriesTask = 'KEEP-UNREADABLE-ENTRIES-144';
const keepUnreadableEntriesPaths = [
  'lib/core/models/fractal_preset.dart',
  'lib/core/services/storage/history_store.dart',
  'lib/core/services/storage/preset_storage_slot.dart',
  'lib/core/services/storage/preset_store.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const deadModulesTask = 'DEAD-MODULES-147';
const deadModulesPaths = [
  'lib/core/modules/builders/escape_time_catalog/families/kaleidoscopes.dart',
  'lib/core/modules/fractals/mandelbulb_module.dart',
  'lib/core/modules/module_registry.dart',
  'lib/features/catalog/data/catalog_repository.dart',
  'lib/features/looper/looper_sheet.dart',
  'pubspec.lock',
  'pubspec.yaml',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
// The deleted one-line re-export of app_bottom_sheet.dart. Only the full
// viewer (physical-events) reached it, through looper_sheet.dart.
const deadModulesRemovedPath = 'lib/shared/widgets/app_sheet_scaffold.dart';
const deadModulesRemovedDependency =
    '  permission_handler_platform_interface: ^4.2.3\n';
const cpuFallbackFramingTask = 'CPU-FALLBACK-FRAMING-150';
const cpuFallbackFramingPaths = [
  'lib/features/renderer/cpu/cpu_fractal_renderer.dart',
  'lib/features/renderer/cpu/math/cpu_viewport_mapping.dart',
  'lib/features/renderer/cpu/pipeline/cpu_render_isolate.dart',
  'lib/features/renderer/widgets/renderer/fractal_renderer.dart',
  'lib/features/viewer/rendering/cpu_fallback_pane.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const cpuRefineAfterChangeTask = 'CPU-REFINE-AFTER-CHANGE-149';
const cpuRefineAfterChangePaths = [
  'lib/features/renderer/cpu/cpu_fractal_renderer.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
// The CPU renderer no longer imports the convergence detector, so the two
// maps that follow the renderer's import graph no longer reach it.
const cpuRefineAfterChangeRemovedPath =
    'lib/features/renderer/validation/convergence_detector.dart';
const cpuSlowModePublishTask = 'CPU-SLOW-MODE-PUBLISH-152';
const cpuSlowModePublishPaths = [
  'lib/features/renderer/cpu/cpu_fractal_renderer.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const cpuBlackFallbackTask = 'CPU-BLACK-FALLBACK-153';
const cpuBlackFallbackPaths = [
  'lib/features/renderer/cpu/cpu_fractal_renderer.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const attractorTrajectoryPanTask = 'ATTRACTOR-TRAJECTORY-PAN-151';
const attractorTrajectoryPanPaths = [
  'lib/features/renderer/widgets/canvas/attractor_trajectory_canvas.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const rootFinderDivergenceTask = 'ROOT-FINDER-DIVERGENCE-154';
const rootFinderDivergencePaths = [
  'shaders/root_finding/durand_kerner_gpu.frag',
  'shaders/root_finding/ehrlich_aberth_gpu.frag',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const batchExportGalleryTask = 'BATCH-EXPORT-GALLERY-157';
const batchExportGalleryPaths = [
  'lib/core/services/export/batch_export_service.dart',
  'lib/core/services/export/export_service.dart',
  'lib/features/export/batch_export_dialog.dart',
  'lib/l10n/app_localizations.dart',
  'lib/l10n/app_localizations_en.dart',
  'lib/l10n/app_localizations_es.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const polyhedralIfsBudgetTask = 'POLYHEDRAL-IFS-BUDGET-156';
const polyhedralIfsBudgetPaths = [
  'shaders/ifs_and_geometric/raymarched_3d/polyhedral_ifs_3d_gpu.frag',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const batchExportContinueTask = 'BATCH-EXPORT-CONTINUE-159';
const batchExportContinuePaths = [
  'lib/core/services/export/batch_export_service.dart',
  'lib/features/export/batch_export_dialog.dart',
  'lib/l10n/app_localizations.dart',
  'lib/l10n/app_localizations_en.dart',
  'lib/l10n/app_localizations_es.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const contactSheetMemoryTask = 'CONTACT-SHEET-MEMORY-158';
const contactSheetMemoryPaths = [
  'lib/core/services/export/batch_export_service.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const exportWorkerExitTask = 'EXPORT-WORKER-EXIT-161';
const exportWorkerExitPaths = [
  'lib/core/services/export/export_worker.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const randomCategorySourceTask = 'RANDOM-CATEGORY-SOURCE-163';
const randomCategorySourcePaths = [
  'lib/features/viewer/fractal_viewer_screen.dart',
  'lib/features/viewer/navigation/viewer_interactions.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const catalogStartHereTask = 'CATALOG-START-HERE-203';
const catalogStartHerePaths = [
  'lib/features/catalog/data/catalog_repository.dart',
  'lib/l10n/app_localizations.dart',
  'lib/l10n/app_localizations_en.dart',
  'lib/l10n/app_localizations_es.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const polyhedralIfsWebIndexTask = 'POLYHEDRAL-IFS-WEB-INDEX-156';
const polyhedralIfsWebIndexPaths = [
  'shaders/ifs_and_geometric/raymarched_3d/polyhedral_ifs_3d_gpu.frag',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const uncertaintyLabIsolateTask = 'UNCERTAINTY-LAB-ISOLATE-168';
const uncertaintyLabIsolatePaths = [
  'lib/features/fourier/lab/fractal_uncertainty_lab_screen.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const esFourierDisclaimerTask = 'ES-FOURIER-DISCLAIMER-167';
const esFourierDisclaimerPaths = [
  'lib/l10n/app_localizations_es.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const uncertaintyPowerIterationTask = 'UNCERTAINTY-POWER-ITERATION-169';
const uncertaintyPowerIterationPaths = [
  'lib/features/fourier/lab/fractal_uncertainty_estimator.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const unusedRendererEffectsTask = 'UNUSED-RENDERER-EFFECTS-180';
const unusedRendererEffectsPaths = [
  'lib/core/controllers/fractal_controller.dart',
  'lib/core/widgets/animation_effects.dart',
  'lib/features/renderer/policy/backend_policy.dart',
  'lib/features/renderer/renderer_ticker_policy.dart',
  'lib/features/renderer/widgets/renderer/fractal_renderer.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const editTapOpensControlsTask = 'EDIT-TAP-OPENS-CONTROLS-197';
const editTapOpensControlsPaths = [
  'lib/features/viewer/chrome/viewer_tools.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const cpuFallbackStatusTask = 'CPU-FALLBACK-STATUS-204';
const cpuFallbackStatusPaths = [
  'lib/features/viewer/rendering/cpu_fallback_pane.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const autoExploreVisibleStopTask = 'AUTO-EXPLORE-VISIBLE-STOP-207';
const autoExploreVisibleStopPaths = [
  'lib/features/viewer/chrome/viewer_chrome_layout.dart',
  'lib/features/viewer/fractal_viewer_screen.dart',
  'lib/features/viewer/overlays/viewer_hud.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const selfAffineCarpetTask = 'SELF-AFFINE-CARPET-01';
const selfAffineCarpetPaths = [
  'shaders/ifs_and_geometric/self_affine_finite_type_gpu.frag',
  'lib/features/renderer/cpu/formulas/academic_expansion_formula_helpers.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const viewerStatusOffsetTask = 'VIEWER-STATUS-OFFSET-227';
const viewerStatusOffsetPaths = [
  'lib/features/renderer/widgets/renderer/fractal_renderer.dart',
  'lib/features/renderer/widgets/renderer/number_wall_exact_renderer.dart',
  'lib/features/viewer/fractal_viewer_screen.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const gpuHealthInteriorTask = 'GPU-HEALTH-INTERIOR-201';
const gpuHealthInteriorPaths = [
  'lib/features/viewer/diagnostics/gpu_health_probe.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const viewerToolsEffectStateTask = 'VIEWER-TOOLS-EFFECT-STATE-226';
const viewerToolsEffectStatePaths = [
  'lib/features/viewer/chrome/fractal_view_controls.dart',
  'lib/features/viewer/chrome/viewer_tools.dart',
  'lib/shared/widgets/app_tool_button.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const playStartsAutoExploreTask = 'PLAY-STARTS-AUTO-EXPLORE-199';
const playStartsAutoExplorePaths = [
  'lib/features/viewer/chrome/fractal_view_controls.dart',
  'lib/features/viewer/chrome/viewer_tools.dart',
  'lib/features/viewer/fractal_viewer_screen.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const oneHandedZoomTask = 'ONE-HANDED-ZOOM-208';
const oneHandedZoomPaths = [
  'lib/core/services/platform/accessibility_service.dart',
  'lib/features/renderer/widgets/renderer/fractal_renderer.dart',
  'lib/features/renderer/widgets/renderer/input/gesture_handler.dart',
  'lib/features/viewer/chrome/fractal_view_controls.dart',
  'lib/features/viewer/fractal_viewer_screen.dart',
  'lib/l10n/app_localizations.dart',
  'lib/l10n/app_localizations_en.dart',
  'lib/l10n/app_localizations_es.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const viewerQuickSaveTask = 'VIEWER-QUICK-SAVE-206';
const viewerQuickSavePaths = [
  'lib/features/viewer/chrome/fractal_view_controls.dart',
  'lib/features/viewer/chrome/viewer_tools.dart',
  'lib/features/viewer/export/viewer_export_actions.dart',
  'lib/features/viewer/fractal_viewer_screen.dart',
  'lib/l10n/app_localizations.dart',
  'lib/l10n/app_localizations_en.dart',
  'lib/l10n/app_localizations_es.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const mixRandomActionsTask = 'MIX-RANDOM-ACTIONS-200';
const mixRandomActionsPaths = [
  'lib/features/viewer/chrome/fractal_view_controls.dart',
  'lib/features/viewer/chrome/viewer_tools.dart',
  'lib/l10n/app_localizations.dart',
  'lib/l10n/app_localizations_en.dart',
  'lib/l10n/app_localizations_es.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const portraitViewFramingTask = 'PORTRAIT-VIEW-FRAMING-202';
const portraitViewFramingPaths = [
  'lib/core/controllers/fractal_controller.dart',
  'lib/core/models/fractal_view_state.dart',
  'lib/features/renderer/widgets/renderer/fractal_renderer.dart',
  'lib/features/renderer/widgets/renderer/input/gesture_handler.dart',
  'lib/features/viewer/chrome/fractal_controls_hud.dart',
  'lib/features/viewer/fractal_viewer_screen.dart',
  'lib/features/viewer/navigation/viewer_interactions.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const autoExploreDetailTask = 'AUTO-EXPLORE-DETAIL-212';
const autoExploreDetailPaths = [
  'lib/features/auto_explore/auto_explore_controls.dart',
  'lib/features/auto_explore/auto_explore_service.dart',
  'lib/features/auto_explore/auto_explore_zoom_planner.dart',
  'lib/features/viewer/fractal_viewer_screen.dart',
  'lib/l10n/app_localizations.dart',
  'lib/l10n/app_localizations_en.dart',
  'lib/l10n/app_localizations_es.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const controlsNextParameterTask = 'CONTROLS-NEXT-PARAMETER-236';
const controlsNextParameterPaths = [
  'lib/features/viewer/chrome/fractal_controls_hud.dart',
  'lib/l10n/app_localizations.dart',
  'lib/l10n/app_localizations_en.dart',
  'lib/l10n/app_localizations_es.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const shortLandscapeLayoutTask = 'SHORT-LANDSCAPE-LAYOUT-210';
const shortLandscapeLayoutPaths = [
  'lib/features/viewer/chrome/fractal_view_controls.dart',
  'lib/features/viewer/chrome/viewer_chrome_layout.dart',
  'lib/features/viewer/fractal_viewer_screen.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const viewerFavoriteTask = 'VIEWER-FAVORITE-211';
const _catalogFavoritesStorePath =
    'lib/features/catalog/data/catalog_favorites_store.dart';
const viewerFavoritePaths = [
  _catalogFavoritesStorePath,
  'lib/features/viewer/fractal_viewer_screen.dart',
  'lib/features/viewer/overlays/viewer_hud.dart',
  'lib/l10n/app_localizations.dart',
  'lib/l10n/app_localizations_en.dart',
  'lib/l10n/app_localizations_es.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const paletteStripTask = 'PALETTE-STRIP-233';
const paletteStripPaths = [
  'lib/features/viewer/fractal_viewer_screen.dart',
  'lib/shared/widgets/app_bottom_sheet.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const looperIdenticalKeyframesTask = 'LOOPER-IDENTICAL-KEYFRAMES-235';
const looperIdenticalKeyframesPaths = [
  'lib/features/looper/looper_controller.dart',
  'lib/features/looper/looper_sheet.dart',
  'lib/l10n/app_localizations.dart',
  'lib/l10n/app_localizations_en.dart',
  'lib/l10n/app_localizations_es.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const nonModalLooperTask = 'NON-MODAL-LOOPER-234';
const nonModalLooperPaths = [
  'lib/features/looper/looper_sheet.dart',
  'lib/features/viewer/dialogs/viewer_dialogs.dart',
  'lib/features/viewer/fractal_viewer_screen.dart',
  'lib/shared/widgets/app_bottom_sheet.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const shareLinkLimitsTask = 'SHARE-LINK-LIMITS-240';
const shareLinkLimitsPaths = [
  'lib/core/services/platform/deep_link_codec.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const viewerShareLinksTask = 'VIEWER-SHARE-LINKS-237';
const viewerShareLinksPaths = [
  'lib/core/services/platform/deep_link_codec.dart',
  'lib/features/viewer/export/viewer_export_actions.dart',
  'lib/features/viewer/export/viewer_export_session.dart',
  'lib/features/viewer/fractal_viewer_screen.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const focalZoomClampTask = 'FOCAL-ZOOM-CLAMP-155';
const focalZoomClampPaths = [
  'lib/features/renderer/widgets/renderer/input/gesture_handler.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
// Wheel-to-max in three physical scenarios: with zero prior pan and no
// rotation, pan is (50, -30) / 240 * (1/10 - 1/1e12), not (50, -30) / 240 / 10.
const _focalZoomClampDeltaHash =
    '1ae75e2f916a79e7814250305f7dec940ed6ad1a0d9b701b769f26bd3fba7bd3';
const licencesAndCreditsTask = 'LICENCES-AND-CREDITS-246';
const licencesAndCreditsPaths = [
  'lib/l10n/app_localizations.dart',
  'lib/l10n/app_localizations_en.dart',
  'lib/l10n/app_localizations_es.dart',
  'pubspec.yaml',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const _ulamShader = 'shaders/number_theory/ulam_spiral_gpu.frag';
const _sacksShader = 'shaders/number_theory/sacks_spiral_gpu.frag';
const fractalArtGalleriesTask = 'FRACTAL-ART-GALLERIES-01';
// Extend this sorted list when the galleries grow; the pubspec count follows it.
const fractalArtGalleryModuleIds = [
  'art_doyle_spiral_packing',
  'art_droste_spiral',
  'art_kali_mandala',
  'art_kaliset',
  'art_lacunary_boundary',
  'art_mondrian_subdivision',
  'art_pappus_chain',
  'art_phyllotaxis_spokes',
  'art_polygon_whirl_pentagon',
  'art_polygon_whirl_square',
  'art_prouhet_ternary_quilt',
  'art_recursive_ring_circles',
  'art_recursive_star_rosette',
  'art_superformula_bloom',
  'art_t_square',
  'art_thue_morse_quilt',
  'art_twisted_ring_circles',
  'art_vogel_phyllotaxis',
  'art_xor_munching_squares',
  'art_zone_plate_moire',
  'sculpture_branching_tree',
  'sculpture_cube_flake',
  'sculpture_dodecahedral_kifs',
  'sculpture_icosahedral_kifs',
  'sculpture_icosidodecahedral_kifs',
  'sculpture_inverted_menger',
  'sculpture_menger_geode',
  'sculpture_mosely_heavier',
  'sculpture_mosely_snowflake',
  'sculpture_octahedron_flake',
  'sculpture_recursive_pagoda',
  'sculpture_ridged_mountains',
  'sculpture_ring_of_rings',
  'sculpture_seashell_horn',
  'sculpture_sphereflake',
];
const _artGalleryShader =
    'shaders/ifs_and_geometric/art_gallery/fractal_art_gallery_gpu.frag';
const _sculptureGalleryShader =
    'shaders/3d_and_hypercomplex/raymarched_volumes/fractal_sculpture_gallery_gpu.frag';
const _langtonAntPlaybackBase = 'b22c6f494e038a8f5d81c6e38902c8de1bf79350';
// Authorize the complete module replacement independently of its stage seal.
const _antPlaybackDeltaHash =
    'd5907c9207f2e12c076fcba7b6646d78643baa26cdae3d9456ab41cd6f886d4a';
const _langtonAntBase = 'df7183703bd6cb8e54744ae49fbbaff766bb4487';
const _removedAntShader =
    'shaders/cellular_and_stochastic/langton_ant_gpu.frag';
// Independent of the candidate seal. Re-sealing cannot approve a different
// module, shader record, preset, or parameter value in this successor.
const _langtonAntDeltaHash =
    'fac26c84b2d387fe47093ac6b658742d5fe334900e8dba1bb56d631a4be157a7';

// This stage may only append these inputs in shader order and add their
// defaults to the generated Default/Classic presets. Existing data is fixed.
const _escapeTimeUniformDefaults = <String, Map<String, double>>{
  'halley': {'relaxation': 1.0},
  'schroeder': {'relaxation': 1.0},
  'newton_z4': {'relaxation': 1.0},
  'newton_z5': {'relaxation': 1.0},
  'newton_z6': {'relaxation': 1.0},
  'bedhead': {'paramA': -0.81, 'paramB': -0.92},
  'chebyshev_halley_param': {'lambda': 0.0},
  'fractal_dream': {
    'paramA': 1.468,
    'paramB': 2.407,
    'paramC': 0.194,
    'paramD': 1.438
  },
  'gray_scott_rd': {'feedRate': 0.04, 'killRate': 0.06, 'scale': 5.0},
  'jason_rampe_1': {'paramA': 1.7, 'paramB': 1.7, 'paramC': 0.6, 'paramD': 1.2},
  'king': {'beta': 0.5},
  'magnetic_pendulum': {'friction': 0.01},
  'orbit_trap_point': {'trapReal': 0.0, 'trapImag': 0.0},
  'orbit_trap_ring': {'ringRadius': 0.01},
  'picard_mann_newton': {'alpha': 0.5},
  'symmetric_icon': {'lambda': 2.409, 'alpha': -2.5, 'symmetryOrder': 5.0},
  'traub_ostrowski': {'alpha': 1.0},
  'weierstrass_elliptic': {'g2': 4.0},
  'f0534_weierstrass_elliptic': {'g2': 4.0},
};
const syntheticCatalogAdditionTask = 'SYNTHETIC-CATALOG-ADDITION';

// Each real catalog addition must register its own exact policy here.
const _catalogAdditionPolicies = {
  recamanArcsTask: {
    'added_module_ids': ['recaman_arcs'],
    'added_paths': [
      'lib/core/modules/fractals/recaman_arcs_module.dart',
      'shaders/number_theory/recaman_arcs_gpu.frag',
    ],
    'changed_paths': [
      'lib/core/modules/fractal_mathematics.dart',
      'lib/core/modules/module_registry.dart',
      'lib/l10n/app_localizations.dart',
      'lib/l10n/app_localizations_en.dart',
      'lib/l10n/app_localizations_es.dart',
      'pubspec.yaml',
      'test/migration/support/visual_presentation_evolution.dart',
    ],
  },
  zetaCriticalStripTask: {
    'added_module_ids': ['zeta_critical_strip'],
    'added_paths': [
      'lib/core/modules/fractals/zeta_critical_strip_module.dart',
      'shaders/number_theory/zeta_critical_strip_gpu.frag',
    ],
    'changed_paths': [
      'lib/core/modules/fractal_mathematics.dart',
      'lib/core/modules/module_registry.dart',
      'lib/features/renderer/cpu/formulas/cpu_formulas.dart',
      'lib/features/viewer/rendering/cpu_fallback_pane.dart',
      'lib/l10n/app_localizations.dart',
      'lib/l10n/app_localizations_en.dart',
      'lib/l10n/app_localizations_es.dart',
      'pubspec.yaml',
      'test/migration/support/visual_presentation_evolution.dart',
    ],
  },
  ulamSpiralTask: {
    'added_module_ids': ['ulam_spiral'],
    'added_paths': [
      'lib/core/modules/fractals/ulam_spiral_module.dart',
      _ulamShader,
    ],
    'changed_paths': [
      'lib/core/modules/fractal_mathematics.dart',
      'lib/core/modules/module_registry.dart',
      'lib/l10n/app_localizations.dart',
      'lib/l10n/app_localizations_en.dart',
      'lib/l10n/app_localizations_es.dart',
      'pubspec.yaml',
      'test/migration/support/visual_presentation_evolution.dart',
    ],
  },
  sacksSpiralTask: {
    'added_module_ids': ['sacks_spiral'],
    'added_paths': [
      'lib/core/modules/fractals/sacks_spiral_module.dart',
      _sacksShader,
    ],
    'changed_paths': [
      'lib/core/modules/fractal_mathematics.dart',
      'lib/core/modules/module_registry.dart',
      'lib/l10n/app_localizations.dart',
      'lib/l10n/app_localizations_en.dart',
      'lib/l10n/app_localizations_es.dart',
      'pubspec.yaml',
      'test/migration/support/visual_presentation_evolution.dart',
    ],
  },
  fractalArtGalleriesTask: {
    'added_module_ids': fractalArtGalleryModuleIds,
    'added_paths': [
      'lib/core/modules/builders/escape_time_catalog/research_batches/batch_33_fractal_art_gallery.dart',
      'lib/core/modules/builders/raymarched_3d/fractal_sculpture_gallery.dart',
      _sculptureGalleryShader,
      _artGalleryShader,
    ],
    'changed_paths': [
      'lib/core/modules/builders/escape_time_catalog.dart',
      'lib/core/modules/builders/raymarched_3d/catalog_impl.dart',
      'lib/l10n/app_localizations.dart',
      'lib/l10n/app_localizations_en.dart',
      'lib/l10n/app_localizations_es.dart',
      'pubspec.yaml',
      'test/migration/support/visual_presentation_evolution.dart',
    ],
  },
  syntheticCatalogAdditionTask: {
    'added_module_ids': ['synthetic_catalog_module'],
    'added_paths': [
      'lib/features/catalog/data/synthetic_catalog_module.dart',
      'shaders/synthetic_catalog_module.frag',
    ],
    'changed_paths': [
      'lib/features/catalog/data/catalog_repository.dart',
      'pubspec.yaml',
    ],
  },
};
const _catalogStageKeys = {
  'kind',
  'added_module_ids',
  'added_paths',
  'changed_paths',
};
bool isCatalogAdditionTask(Object? task) =>
    _catalogAdditionPolicies.containsKey(task);

const _equal = DeepCollectionEquality();
const _proofPaths = [
  'test/migration/visual_presentation_evolution_test.dart',
  'test/migration/support/visual_presentation_evolution.dart',
  'test/migration/support/baseline_inventory.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/reference_capture.dart',
  'test/migration/reference_render_test.dart',
  'test/migration/support/randomization_oracle.dart',
  'test/migration/randomization_oracle_test.dart',
];
const _surfacePaths = [
  'lib/features/viewer/fractal_viewer_screen.dart',
  'shaders/shared/surface_lighting.glsl',
  'lib/core/modules/builders/raymarched_3d/builder.dart',
  'lib/core/controllers/fractal_controller.dart',
  'test/migration/support/physical_events_oracle.dart',
  'test/migration/support/visual_presentation_evolution.dart',
  'shaders/legacy/raymarched_3d/mandelbulb.frag',
  'shaders/3d_and_hypercomplex/raymarched_volumes/mandelbox_3d_gpu.frag',
  'lib/core/modules/fractals/mandelbulb_module.dart',
  'lib/core/modules/fractals/mandelbox_module.dart',
  'lib/l10n/app_localizations.dart',
  'lib/l10n/app_localizations_en.dart',
  'lib/l10n/app_localizations_es.dart',
  visualFixture,
  'pubspec.yaml',
];
const _shaderCacheRecoveryPaths = [
  'lib/features/renderer/widgets/renderer/shaders/shader_loader.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const _viewerExportStatePaths = [
  'lib/features/viewer/diagnostics/gpu_health_probe.dart',
  'lib/features/viewer/diagnostics/viewer_gpu_health.dart',
  'lib/features/viewer/export/viewer_export_actions.dart',
  'lib/features/viewer/fractal_viewer_screen.dart',
  'lib/features/viewer/navigation/viewer_interactions.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const _viewerExportIntegrationPaths = [
  ..._viewerExportStatePaths,
  'lib/features/viewer/export/viewer_export_session.dart',
];
const _presetBatchExportPaths = [
  'lib/core/services/export/batch_export_service.dart',
  'lib/core/services/storage/preset_store.dart',
  'lib/features/export/batch_export_dialog.dart',
  'lib/features/presets/preset_sheet.dart',
  'lib/features/viewer/dialogs/viewer_dialogs.dart',
  'lib/features/viewer/fractal_viewer_screen.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const _phoneSliderPaths = [
  'lib/features/viewer/chrome/fractal_controls_hud.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const _directEditControlsPaths = [
  'lib/features/viewer/chrome/fractal_view_controls.dart',
  'lib/features/viewer/chrome/viewer_tools.dart',
  'lib/features/viewer/fractal_viewer_screen.dart',
  'lib/l10n/app_localizations.dart',
  'lib/l10n/app_localizations_en.dart',
  'lib/l10n/app_localizations_es.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const _overlayHitTargetsPaths = [
  'lib/features/presets/preset_sheet.dart',
  'lib/features/viewer/export/viewer_export_overlay.dart',
  'lib/features/viewer/rendering/compare_renderer.dart',
  'lib/shared/widgets/app_bottom_sheet.dart',
  'lib/l10n/app_localizations.dart',
  'lib/l10n/app_localizations_en.dart',
  'lib/l10n/app_localizations_es.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const _startupDeepLinksPaths = [
  'lib/core/services/platform/deep_link_service.dart',
  'lib/core/services/rendering/palette/palette_service.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const _cpuRenderParamsPaths = [
  'lib/features/renderer/cpu/cpu_fractal_renderer.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const _stateMachineFixesPaths = [
  'lib/core/controllers/fractal_controller.dart',
  'lib/features/looper/looper_controller.dart',
  'lib/features/renderer/widgets/renderer/fractal_renderer.dart',
  'lib/features/renderer/widgets/renderer/input/gesture_handler.dart',
  'lib/features/viewer/diagnostics/gpu_health_probe.dart',
  'lib/features/viewer/diagnostics/viewer_gpu_health.dart',
  'lib/features/viewer/fractal_viewer_screen.dart',
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const _catalogAdditionSupportPaths = [
  'test/migration/support/provenance_transition.dart',
  'test/migration/support/visual_presentation_evolution.dart',
];
const _defaultsPaths = [
  'lib/core/controllers/fractal_controller.dart',
  'test/migration/state_replay_test.dart',
  'test/migration/support/visual_presentation_evolution.dart',
  'lib/core/modules/builders/escape_time_catalog/families/core_escape_time_family.dart',
  'lib/core/modules/builders/escape_time_catalog/families/convergent_root_finding.dart',
  'lib/core/modules/builders/escape_time/builder.dart',
  'lib/core/modules/builders/built_in_preset_contract.dart',
];

// #11 approves only these recorded runtime differences, not arbitrary changes
// to replay paths. Pin the complete leaf-delta bundle independently of the
// candidate seal, which a changed stage can recompute.
const _curatedRuntimeDocuments = {
  'state-replay',
  'param-interpolation',
  'physical-events',
};
const _curatedRuntimeDeltaHash =
    'e14030b3249bbbda9ffb08a309bf304165389a1130a71017f682c55c03331213';

String visualHash(Object? value) =>
    sha256.convert(utf8.encode(canonicalJson(value))).toString();
void visualRequire(bool condition, String message) {
  if (!condition) throw StateError('Visual presentation: $message');
}

Map _copy(Map value) => jsonDecode(jsonEncode(value)) as Map;
List<Map> readVisualStages() {
  final directory = Directory(visualStageRoot);
  final archive = Directory('$visualStageRoot/archived-candidates');
  final archived = validateVisualArchive({
    if (archive.existsSync())
      for (final entry in archive.listSync(recursive: true, followLinks: false))
        entry.path.substring(archive.path.length + 1):
            entry is File ? entry.readAsBytesSync() : <int>[],
  });
  final files = directory.listSync().whereType<File>().toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  final stages = [
    for (final file in files) jsonDecode(file.readAsStringSync()) as Map
  ];
  visualRequire(!stages.any((s) => s['task'] == syntheticCatalogAdditionTask),
      'synthetic catalog addition cannot be loaded from disk');
  final historical = orderedVisualStages([
    ...stages.where(
        (s) => [visualProofTask, shaderCacheRecoveryTask].contains(s['task'])),
    archived,
  ]);
  visualRequire(
      _equal.equals(historical.map((s) => s['task']).toList(),
          [visualProofTask, shaderCacheRecoveryTask, viewerExportStateTask]),
      'exact archived historical chain');
  return stages;
}

/// The one historical sibling is mandatory custody, never an active DAG edge.
Map validateVisualArchive(Map<String, List<int>> entries) {
  visualRequire(
      _equal.equals(entries.keys.toSet(), {'viewer-export-state.json'}),
      'exact archived candidate inventory');
  final bytes = entries['viewer-export-state.json']!;
  visualRequire(
      sha256.convert(bytes).toString() ==
          '6487cb8d58956c4610c60b39fc9b33d8939af3db24bc98bbdf9023192a2663e7',
      'archived candidate raw hash');
  final stage = jsonDecode(utf8.decode(bytes)) as Map;
  visualRequire(
      stage['task'] == viewerExportStateTask &&
          stage['base_revision'] == '92a36981966eddc4b48a6d7c6820bf39e7e8ac25',
      'archived candidate identity');
  validateVisualStage(stage);
  return stage;
}

/// Complete maps are evidence, not a wildcard for future paths or hashes.
void validateVisualStage(Map stage) {
  final catalogPolicy = _catalogAdditionPolicies[stage['task']];
  visualRequire(
      _equal.equals(stage.keys.toSet(), {
        'schema',
        'task',
        'base_revision',
        'binding_maps',
        'semantic_deltas',
        'compiled_artifacts',
        'candidate_identity',
        if (catalogPolicy != null) ..._catalogStageKeys,
      }),
      'stage keys');
  if (catalogPolicy != null) {
    visualRequire(stage['kind'] == 'catalog-addition', 'catalog addition kind');
    for (final entry in catalogPolicy.entries) {
      visualRequire(_equal.equals(stage[entry.key], entry.value),
          'catalog addition policy ${entry.key}');
    }
  }
  final allowed = switch (stage['task']) {
    visualProofTask => _proofPaths,
    visualSurfaceTask => _surfacePaths,
    visualDefaultsTask => _defaultsPaths,
    shaderCacheRecoveryTask => _shaderCacheRecoveryPaths,
    viewerExportStateTask => _viewerExportStatePaths,
    presetBatchExportTask => _presetBatchExportPaths,
    viewerExportIntegrationTask => _viewerExportIntegrationPaths,
    phoneSliderTask => _phoneSliderPaths,
    directEditControlsTask => _directEditControlsPaths,
    overlayHitTargetsTask => _overlayHitTargetsPaths,
    startupDeepLinksTask => _startupDeepLinksPaths,
    cpuRenderParamsTask => _cpuRenderParamsPaths,
    stateMachineFixesTask => _stateMachineFixesPaths,
    catalogAdditionSupportTask => _catalogAdditionSupportPaths,
    juliaUniformOrderTask => const [
        'lib/core/modules/builders/escape_time/builder.dart',
        'lib/core/modules/builders/escape_time_catalog/families/kaleidoscopes.dart',
        'test/migration/support/provenance_transition.dart',
        'test/migration/support/visual_presentation_evolution.dart',
      ],
    pascalUlamPrimesTask => const [
        'shaders/number_theory/pascal_ulam_gpu.frag',
        'test/migration/support/provenance_transition.dart',
        'test/migration/support/visual_presentation_evolution.dart',
      ],
    apollonianGpuHangTask => const [
        'lib/core/services/storage/viewer_session_store.dart',
        'lib/features/viewer/fractal_viewer_screen.dart',
        'shaders/3d_and_hypercomplex/raymarched_volumes/apollonian_sphere_packing_gpu.frag',
        'test/migration/support/provenance_transition.dart',
        'test/migration/support/visual_presentation_evolution.dart',
      ],
    foldRaymarchBudgetTask => foldRaymarchBudgetPaths,
    renderConfirmFramesTask => renderConfirmFramesPaths,
    lichtenbergGrowthBudgetTask => lichtenbergGrowthBudgetPaths,
    coralGrowthPositionsTask => coralGrowthPositionsPaths,
    viewerSessionDebounceTask => viewerSessionDebouncePaths,
    webReloadCrashGuardTask => webReloadCrashGuardPaths,
    offsetDefaultViewsTask => offsetDefaultViewsPaths,
    sharedWebLinkViewPathTask => sharedWebLinkViewPathPaths,
    looperNumberWallsTask => looperNumberWallsPaths,
    numberWallGenerationTask => numberWallGenerationPaths,
    fluidWarpRetryTask => fluidWarpRetryPaths,
    keepUnreadableEntriesTask => keepUnreadableEntriesPaths,
    deadModulesTask => deadModulesPaths,
    cpuFallbackFramingTask => cpuFallbackFramingPaths,
    cpuRefineAfterChangeTask => cpuRefineAfterChangePaths,
    cpuSlowModePublishTask => cpuSlowModePublishPaths,
    cpuBlackFallbackTask => cpuBlackFallbackPaths,
    attractorTrajectoryPanTask => attractorTrajectoryPanPaths,
    rootFinderDivergenceTask => rootFinderDivergencePaths,
    batchExportGalleryTask => batchExportGalleryPaths,
    polyhedralIfsBudgetTask => polyhedralIfsBudgetPaths,
    batchExportContinueTask => batchExportContinuePaths,
    contactSheetMemoryTask => contactSheetMemoryPaths,
    exportWorkerExitTask => exportWorkerExitPaths,
    randomCategorySourceTask => randomCategorySourcePaths,
    polyhedralIfsWebIndexTask => polyhedralIfsWebIndexPaths,
    uncertaintyLabIsolateTask => uncertaintyLabIsolatePaths,
    esFourierDisclaimerTask => esFourierDisclaimerPaths,
    uncertaintyPowerIterationTask => uncertaintyPowerIterationPaths,
    unusedRendererEffectsTask => unusedRendererEffectsPaths,
    editTapOpensControlsTask => editTapOpensControlsPaths,
    cpuFallbackStatusTask => cpuFallbackStatusPaths,
    autoExploreVisibleStopTask => autoExploreVisibleStopPaths,
    selfAffineCarpetTask => selfAffineCarpetPaths,
    viewerStatusOffsetTask => viewerStatusOffsetPaths,
    gpuHealthInteriorTask => gpuHealthInteriorPaths,
    viewerToolsEffectStateTask => viewerToolsEffectStatePaths,
    playStartsAutoExploreTask => playStartsAutoExplorePaths,
    oneHandedZoomTask => oneHandedZoomPaths,
    viewerQuickSaveTask => viewerQuickSavePaths,
    mixRandomActionsTask => mixRandomActionsPaths,
    portraitViewFramingTask => portraitViewFramingPaths,
    autoExploreDetailTask => autoExploreDetailPaths,
    controlsNextParameterTask => controlsNextParameterPaths,
    shortLandscapeLayoutTask => shortLandscapeLayoutPaths,
    viewerFavoriteTask => viewerFavoritePaths,
    paletteStripTask => paletteStripPaths,
    looperIdenticalKeyframesTask => looperIdenticalKeyframesPaths,
    nonModalLooperTask => nonModalLooperPaths,
    shareLinkLimitsTask => shareLinkLimitsPaths,
    viewerShareLinksTask => viewerShareLinksPaths,
    focalZoomClampTask => focalZoomClampPaths,
    licencesAndCreditsTask => licencesAndCreditsPaths,
    catalogStartHereTask => catalogStartHerePaths,
    escapeTimeUniformDefaultsTask => const [
        'lib/core/modules/builders/escape_time_catalog/families/convergent_root_finding.dart',
        'lib/core/modules/builders/escape_time_catalog/families/kaleidoscopes.dart',
        'lib/core/modules/builders/escape_time_catalog/families/rational_polynomial.dart',
        'lib/core/modules/builders/escape_time_catalog/research_batches/batch_14_extensions.dart',
        'lib/core/modules/builders/shared_catalogs/shared_exact_escape_catalog.dart',
        'test/migration/support/provenance_transition.dart',
        'test/migration/support/visual_presentation_evolution.dart',
      ],
    perturbationOrbitCacheKeyTask => const [
        'lib/core/modules/escape_time_perturb_module.dart',
        'test/migration/support/provenance_transition.dart',
        'test/migration/support/visual_presentation_evolution.dart',
      ],
    historyReplayModuleIdTask => const [
        'lib/core/controllers/fractal_controller.dart',
        'test/migration/support/provenance_transition.dart',
        'test/migration/support/visual_presentation_evolution.dart',
      ],
    androidGallerySaveTask => const [
        'lib/core/services/export/export_service.dart',
        'lib/features/viewer/export/viewer_export_actions.dart',
        'lib/features/viewer/export/viewer_export_feedback.dart',
        'lib/features/viewer/fractal_viewer_screen.dart',
        'lib/l10n/app_localizations.dart',
        'lib/l10n/app_localizations_en.dart',
        'lib/l10n/app_localizations_es.dart',
        'test/migration/support/provenance_transition.dart',
        'test/migration/support/visual_presentation_evolution.dart',
      ],
    mandelbrotDf2Task => const [
        'lib/core/modules/mandelbrot_df2_module.dart',
        'lib/features/renderer/policy/precision_ladder_policy.dart',
        'shaders/legacy/precision/mandelbrot_df2.frag',
        'test/migration/support/provenance_transition.dart',
        'test/migration/support/visual_presentation_evolution.dart',
      ],
    exportCaptureSizeLimitTask => const [
        'lib/core/models/export_options.dart',
        'lib/core/services/export/export_service.dart',
        'lib/features/viewer/export/viewer_export_actions.dart',
        'test/migration/support/provenance_transition.dart',
        'test/migration/support/visual_presentation_evolution.dart',
      ],
    diagnosticShareUtf8Task => const [
        'lib/features/viewer/diagnostics/viewer_debug_report.dart',
        'test/migration/support/provenance_transition.dart',
        'test/migration/support/visual_presentation_evolution.dart',
      ],
    contactSheetAspectTask => const [
        'lib/core/services/export/batch_export_service.dart',
        'test/migration/support/provenance_transition.dart',
        'test/migration/support/visual_presentation_evolution.dart',
      ],
    wallpaperStyleWorkerTask => const [
        'lib/core/services/export/export_service.dart',
        'lib/features/viewer/export/viewer_export_actions.dart',
        'test/migration/support/provenance_transition.dart',
        'test/migration/support/visual_presentation_evolution.dart',
      ],
    unusedHelpersTask => const [
        'lib/core/modules/escape_time_perturb_module.dart',
        'lib/core/services/export/export_coordinator.dart',
        'lib/core/services/rendering/palette/palette_service.dart',
        'lib/core/services/storage/history_store.dart',
        'test/migration/support/provenance_transition.dart',
        'test/migration/support/visual_presentation_evolution.dart',
      ],
    langtonAntTask => const [
        'lib/core/controllers/fractal_controller.dart',
        'lib/core/controllers/params/fractal_param_randomizer.dart',
        'lib/core/controllers/params/fractal_param_value_normalizer.dart',
        'lib/core/models/fractal_parameter.dart',
        'lib/core/modules/builders/escape_time_catalog/families/cellular_stochastic.dart',
        'lib/core/modules/fractal_mathematics.dart',
        'lib/core/modules/fractal_module.dart',
        'lib/core/modules/module_registry.dart',
        'lib/core/widgets/catalog_thumbnail.dart',
        'lib/features/controls/param_control_plan.dart',
        'lib/features/renderer/cpu/formulas/cpu_formulas.dart',
        'lib/features/renderer/widgets/renderer/fractal_renderer.dart',
        'lib/features/export/batch_export_dialog.dart',
        'lib/features/viewer/chrome/fractal_controls_hud.dart',
        'lib/features/viewer/chrome/viewer_tools.dart',
        'lib/features/viewer/diagnostics/viewer_gpu_health.dart',
        'lib/features/viewer/dialogs/viewer_dialogs.dart',
        'lib/features/viewer/export/viewer_export_actions.dart',
        'lib/features/viewer/fractal_viewer_screen.dart',
        'lib/l10n/app_localizations.dart',
        'lib/l10n/app_localizations_en.dart',
        'lib/l10n/app_localizations_es.dart',
        'pubspec.yaml',
        'test/migration/support/baseline_inventory.dart',
        'test/migration/support/provenance_transition.dart',
        'test/migration/support/visual_presentation_evolution.dart',
      ],
    langtonAntPlaybackTask => const [
        'lib/core/modules/fractal_module.dart',
        'lib/core/modules/fractals/langton_ant_frame.dart',
        'lib/core/modules/fractals/langton_ant_module.dart',
        'lib/features/renderer/widgets/renderer/fractal_renderer.dart',
        'lib/features/viewer/langton_ant_view.dart',
        'lib/l10n/app_localizations.dart',
        'lib/l10n/app_localizations_en.dart',
        'lib/l10n/app_localizations_es.dart',
        'test/migration/support/provenance_transition.dart',
        'test/migration/support/visual_presentation_evolution.dart',
      ],
    _ when catalogPolicy != null => const <String>[],
    _ => throw StateError('Visual presentation: unknown task ${stage['task']}'),
  };
  visualRequire(
      stage['schema'] == 1 &&
          RegExp(r'^[a-f0-9]{40}$').hasMatch(stage['base_revision'] as String),
      'stage identity');
  final maintenance = stage['task'] == shaderCacheRecoveryTask ||
      stage['task'] == viewerExportStateTask ||
      stage['task'] == presetBatchExportTask ||
      stage['task'] == viewerExportIntegrationTask ||
      stage['task'] == phoneSliderTask ||
      stage['task'] == directEditControlsTask ||
      stage['task'] == overlayHitTargetsTask ||
      stage['task'] == startupDeepLinksTask ||
      stage['task'] == cpuRenderParamsTask ||
      stage['task'] == stateMachineFixesTask ||
      stage['task'] == catalogAdditionSupportTask ||
      stage['task'] == perturbationOrbitCacheKeyTask ||
      stage['task'] == historyReplayModuleIdTask ||
      stage['task'] == androidGallerySaveTask ||
      stage['task'] == exportCaptureSizeLimitTask ||
      stage['task'] == diagnosticShareUtf8Task ||
      stage['task'] == contactSheetAspectTask ||
      stage['task'] == wallpaperStyleWorkerTask ||
      stage['task'] == unusedHelpersTask ||
      stage['task'] == pascalUlamPrimesTask ||
      stage['task'] == apollonianGpuHangTask ||
      stage['task'] == foldRaymarchBudgetTask ||
      stage['task'] == renderConfirmFramesTask ||
      stage['task'] == lichtenbergGrowthBudgetTask ||
      stage['task'] == coralGrowthPositionsTask ||
      stage['task'] == viewerSessionDebounceTask ||
      stage['task'] == webReloadCrashGuardTask ||
      stage['task'] == sharedWebLinkViewPathTask ||
      stage['task'] == looperNumberWallsTask ||
      stage['task'] == numberWallGenerationTask ||
      stage['task'] == fluidWarpRetryTask ||
      stage['task'] == keepUnreadableEntriesTask ||
      stage['task'] == deadModulesTask ||
      stage['task'] == cpuFallbackFramingTask ||
      stage['task'] == cpuRefineAfterChangeTask ||
      stage['task'] == cpuSlowModePublishTask ||
      stage['task'] == cpuBlackFallbackTask ||
      stage['task'] == attractorTrajectoryPanTask ||
      stage['task'] == rootFinderDivergenceTask ||
      stage['task'] == batchExportGalleryTask ||
      stage['task'] == polyhedralIfsBudgetTask ||
      stage['task'] == batchExportContinueTask ||
      stage['task'] == contactSheetMemoryTask ||
      stage['task'] == exportWorkerExitTask ||
      stage['task'] == randomCategorySourceTask ||
      stage['task'] == polyhedralIfsWebIndexTask ||
      stage['task'] == uncertaintyLabIsolateTask ||
      stage['task'] == esFourierDisclaimerTask ||
      stage['task'] == uncertaintyPowerIterationTask ||
      stage['task'] == unusedRendererEffectsTask ||
      stage['task'] == editTapOpensControlsTask ||
      stage['task'] == cpuFallbackStatusTask ||
      stage['task'] == autoExploreVisibleStopTask ||
      stage['task'] == selfAffineCarpetTask ||
      stage['task'] == viewerStatusOffsetTask ||
      stage['task'] == gpuHealthInteriorTask ||
      stage['task'] == viewerToolsEffectStateTask ||
      stage['task'] == playStartsAutoExploreTask ||
      stage['task'] == oneHandedZoomTask ||
      stage['task'] == viewerQuickSaveTask ||
      stage['task'] == mixRandomActionsTask ||
      stage['task'] == portraitViewFramingTask ||
      stage['task'] == autoExploreDetailTask ||
      stage['task'] == controlsNextParameterTask ||
      stage['task'] == shortLandscapeLayoutTask ||
      stage['task'] == viewerFavoriteTask ||
      stage['task'] == paletteStripTask ||
      stage['task'] == looperIdenticalKeyframesTask ||
      stage['task'] == nonModalLooperTask ||
      stage['task'] == shareLinkLimitsTask ||
      stage['task'] == viewerShareLinksTask ||
      stage['task'] == licencesAndCreditsTask;
  final catalogVisibility = stage['task'] == catalogStartHereTask;
  final offsetDefaultViews = stage['task'] == offsetDefaultViewsTask;
  final focalZoomClamp = stage['task'] == focalZoomClampTask;
  final precisionChange = stage['task'] == mandelbrotDf2Task;
  final exactAnt = stage['task'] == langtonAntTask;
  final antPlayback = stage['task'] == langtonAntPlaybackTask;
  if (exactAnt) {
    visualRequire(stage['base_revision'] == _langtonAntBase, 'exact ant base');
  }
  if (antPlayback) {
    visualRequire(
        stage['base_revision'] == _langtonAntPlaybackBase, 'ant playback base');
  }
  final maps = stage['binding_maps'] as Map;
  visualRequire(
      _equal.equals(maps.keys.toSet(), {
        'modules',
        'parameters',
        'presets',
        'capabilities',
        'shader-contracts',
        'state-replay',
        'precision-replay',
        'param-interpolation',
        'physical-events',
        'randomization',
        'reference',
      }),
      'complete map inventory');
  var changed = false;
  final addedPaths = <String>{};
  final changedPaths = <String>{};
  for (final entry in maps.entries) {
    final record = entry.value as Map;
    visualRequire(_equal.equals(record.keys.toSet(), {'before', 'after'}),
        'binding record keys');
    final before = record['before'] as Map, after = record['after'] as Map;
    visualRequire(before.isNotEmpty && after.isNotEmpty, 'empty bindings');
    for (final map in [before, after]) {
      visualRequire(
          map.keys.every((k) => k is String) &&
              map.values.every(
                  (v) => v is String && RegExp(r'^[a-f0-9]{64}$').hasMatch(v)),
          'binding hash format');
    }
    final removed = before.keys.toSet().difference(after.keys.toSet());
    if (exactAnt) {
      final expectedAdded = {
        'lib/core/modules/fractals/langton_ant_module.dart',
        'lib/core/modules/fractals/langton_ant_frame.dart',
        if (entry.key == 'reference' || entry.key == 'physical-events')
          'lib/features/viewer/langton_ant_view.dart',
        if (entry.key == 'physical-events')
          'lib/features/controls/widgets/langton_ant_rule_control.dart',
      };
      visualRequire(
          _equal.equals(after.keys.toSet().difference(before.keys.toSet()),
                  expectedAdded) &&
              _equal.equals(removed, {
                if (baselineNames.contains(entry.key) ||
                    entry.key == 'reference')
                  _removedAntShader,
              }),
          'exact ant binding key sets');
    } else if (stage['task'] == deadModulesTask) {
      visualRequire(
          _equal.equals(removed, {
            if (entry.key == 'physical-events') deadModulesRemovedPath,
          }),
          'dead modules removed binding');
    } else if (stage['task'] == cpuRefineAfterChangeTask) {
      visualRequire(
          _equal.equals(removed, {
            if (entry.key == 'physical-events' || entry.key == 'reference')
              cpuRefineAfterChangeRemovedPath,
          }),
          'CPU refine removed binding');
    } else {
      visualRequire(removed.isEmpty, 'removed binding');
    }
    // The reference renderer newly reaches the ant's accessibility setting.
    // Physical-events already reached it through the full viewer.
    final addedDependencies = switch (stage['task']) {
      langtonAntPlaybackTask when entry.key == 'reference' => const {
          'lib/core/services/platform/accessibility_service.dart',
        },
      historyReplayModuleIdTask
          when const {
            'state-replay',
            'precision-replay',
            'param-interpolation',
            'randomization',
            'reference',
          }.contains(entry.key) =>
        const {
          'lib/core/services/storage/preset_store.dart',
          'lib/core/services/storage/preset_storage_slot.dart',
        },
      viewerFavoriteTask when entry.key == 'physical-events' => const {
          _catalogFavoritesStorePath,
        },
      _ => const <String>{},
    };
    if (maintenance ||
        focalZoomClamp ||
        catalogVisibility ||
        offsetDefaultViews ||
        antPlayback ||
        precisionChange ||
        stage['task'] == juliaUniformOrderTask ||
        stage['task'] == escapeTimeUniformDefaultsTask) {
      visualRequire(
          _equal.equals(after.keys.toSet().difference(before.keys.toSet()),
              addedDependencies),
          'maintenance binding key sets');
    }
    if (catalogPolicy != null) {
      visualRequire(!catalogPolicy['added_paths']!.any(before.containsKey),
          'catalog addition path already bound');
      visualRequire(!_equal.equals(before, after),
          'catalog addition did not update ${entry.key} bindings');
    }
    for (final key in after.keys.cast<String>()) {
      if (before[key] == after[key]) continue;
      changed = true;
      if (addedDependencies.contains(key) ||
          (exactAnt && !before.containsKey(key))) {
        continue; // Additions have already been checked against exact sets.
      }
      if (catalogPolicy == null) {
        visualRequire(allowed.contains(key), 'undeclared path $key');
      } else if (before.containsKey(key)) {
        visualRequire(catalogPolicy['changed_paths']!.contains(key),
            'undeclared path $key');
        changedPaths.add(key);
      } else {
        visualRequire(catalogPolicy['added_paths']!.contains(key),
            'undeclared path $key');
        addedPaths.add(key);
      }
    }
  }
  visualRequire(changed, 'blank approval record');
  final deltas = stage['semantic_deltas'] as Map;
  if (catalogPolicy != null) {
    visualRequire(
        _equal.equals(addedPaths, catalogPolicy['added_paths']!.toSet()) &&
            _equal.equals(
                changedPaths, catalogPolicy['changed_paths']!.toSet()),
        'catalog addition declared paths must all change');
    _validateCatalogAdditionRecords(
        deltas,
        catalogPolicy['added_module_ids']!.toSet(),
        addedPaths,
        maps['shader-contracts']['after'] as Map);
  } else if (exactAnt) {
    visualRequire(visualHash(deltas) == _langtonAntDeltaHash,
        'unapproved exact ant semantic deltas');
  } else if (antPlayback) {
    visualRequire(visualHash(deltas) == _antPlaybackDeltaHash,
        'unapproved ant playback semantic deltas');
  } else if (offsetDefaultViews) {
    visualRequire(visualHash(deltas) == _offsetDefaultViewsDeltaHash,
        'unapproved offset default view semantic deltas');
  } else if (focalZoomClamp) {
    visualRequire(visualHash(deltas) == _focalZoomClampDeltaHash,
        'unapproved focal zoom clamp semantic deltas');
  } else if (catalogVisibility) {
    final changes = deltas['modules'];
    visualRequire(deltas.length == 1 && changes is List && changes.length == 1,
        'catalog visibility must change only one module field');
  } else if (precisionChange) {
    visualRequire(
        _equal
            .equals(deltas.keys.toSet(), {'capabilities', 'precision-replay'}),
        'DF2 semantic documents');
  } else {
    visualRequire(
        deltas.keys.every((k) => [
              'parameters',
              'presets',
              'shader-contracts',
              if (stage['task'] == escapeTimeUniformDefaultsTask)
                'capabilities',
              if (stage['task'] == visualDefaultsTask)
                ..._curatedRuntimeDocuments,
            ].contains(k)),
        'undeclared semantic document');
    if (stage['task'] == visualDefaultsTask &&
        _curatedRuntimeDocuments.any(deltas.containsKey)) {
      visualRequire(
          visualHash({
                for (final name in _curatedRuntimeDocuments) name: deltas[name],
              }) ==
              _curatedRuntimeDeltaHash,
          'unapproved curated runtime deltas');
    }
  }
  if (stage['task'] == visualProofTask) {
    visualRequire(deltas.isEmpty, 'proof cannot change semantics');
  }
  if (maintenance) {
    visualRequire(deltas.isEmpty, 'maintenance cannot change semantics');
    visualRequire((stage['compiled_artifacts'] as List).isEmpty,
        'maintenance cannot change compiled artifacts');
  }
  for (final artifact in (stage['compiled_artifacts'] as List).cast<Map>()) {
    visualRequire(
        stage['task'] == visualSurfaceTask &&
            _equal.equals(artifact.keys.toSet(), {
              'asset',
              'source_sha256',
              'compiled_sha256',
              'backend_sha256',
            }) &&
            _surfacePaths.contains(artifact['asset']) &&
            (artifact['asset'] as String).endsWith('.frag'),
        'compiled artifact keys');
    visualRequire(
        maps['reference']['after'][artifact['asset']] ==
            artifact['source_sha256'],
        'artifact source binding');
    for (final key in ['source_sha256', 'compiled_sha256', 'backend_sha256']) {
      visualRequire(RegExp(r'^[a-f0-9]{64}$').hasMatch(artifact[key] as String),
          'artifact hash');
    }
  }
  visualRequire(
      stage['candidate_identity'] ==
          visualHash({
            'binding_maps': maps,
            'semantic_deltas': deltas,
            'compiled_artifacts': stage['compiled_artifacts'],
            if (catalogPolicy != null)
              for (final key in _catalogStageKeys) key: stage[key],
          }),
      'candidate identity');
}

String _inventoryRecordKey(String name) => switch (name) {
      'modules' => 'id',
      'shader-contracts' => 'asset',
      _ => 'module_id',
    };

Set<String> _addedAssets(Map deltas, Set<String> ids) =>
    (deltas['modules'] as List)
        .cast<Map>()
        .where((r) => ids.contains(r['id']))
        .map((r) => r['shader_asset'] as String)
        .toSet();

void _validateCatalogAdditionRecords(
    Map deltas, Set<String> ids, Set<String> addedPaths, Map shaderBindings) {
  visualRequire(_equal.equals(deltas.keys.toSet(), baselineNames.toSet()),
      'catalog addition requires all five inventories');
  for (final name in baselineNames) {
    final records = deltas[name];
    final key = _inventoryRecordKey(name);
    visualRequire(
        records is List && records.every((r) => r is Map && r[key] is String),
        'catalog addition record IDs in $name');
    final keys = (records as List).map((r) => r[key] as String).toList();
    final sorted = keys.toSet().toList()..sort();
    visualRequire(_equal.equals(keys, sorted),
        'catalog addition record IDs must be unique and sorted in $name');
    if (name != 'shader-contracts') {
      visualRequire(keys.toSet().containsAll(ids),
          'catalog addition missing declared module ID in $name');
    }
  }
  final modules = (deltas['modules'] as List)
      .cast<Map>()
      .where((r) => ids.contains(r['id']));
  final idsByAsset = <String, List<String>>{};
  for (final module in modules) {
    final asset = module['shader_asset'];
    visualRequire(
        asset is String &&
            addedPaths.contains(asset) &&
            shaderBindings.containsKey(asset),
        'catalog addition module requires a new bound shader asset');
    (idsByAsset[asset as String] ??= []).add(module['id'] as String);
  }
  final contracts = {
    for (final contract in (deltas['shader-contracts'] as List).cast<Map>())
      contract['asset']: contract,
  };
  for (final entry in idsByAsset.entries) {
    visualRequire(
        _equal.equals(contracts[entry.key]?['module_ids'], entry.value),
        'catalog addition shader contract membership for ${entry.key}');
  }
}

/// The optional registration is one shader-list addition, not a pubspec waiver.
void validateVisualFixtureRegistration(String before, String after) {
  final old = jsonDecode(jsonEncode(loadYaml(before))) as Map;
  final next = jsonDecode(jsonEncode(loadYaml(after))) as Map;
  final assets = next['flutter']['shaders'] as List;
  visualRequire(
      !((old['flutter']['shaders'] as List).contains(visualFixture)) &&
          assets.where((a) => a == visualFixture).length == 1,
      'exactly one named fixture registration');
  assets.remove(visualFixture);
  visualRequire(_equal.equals(old, next), 'unlisted pubspec change');
}

/// Order complete bundles, not individual maps (which may be identities).
/// Semantics must follow the very same uniquely adjacent source chain.
List<Map> orderedVisualStages(List<Map> stages) {
  if (stages.isEmpty) return [];
  final pending = [...stages];
  visualRequire(pending.map((s) => s['task']).toSet().length == pending.length,
      'duplicate candidate task');
  for (final stage in pending) {
    validateVisualStage(stage);
  }
  Map bundle(Map stage, String edge) => {
        for (final name in (stage['binding_maps'] as Map).keys)
          name: stage['binding_maps'][name][edge],
      };
  final roots = pending
      .where((stage) => !pending.any((other) =>
          _equal.equals(bundle(other, 'after'), bundle(stage, 'before'))))
      .toList();
  visualRequire(roots.length == 1, 'broken/ambiguous candidate bundle root');
  var cursor = bundle(roots.single, 'before');
  final seen = [cursor];
  final ordered = <Map>[];
  while (pending.isNotEmpty) {
    final adjacent = pending
        .where((s) => _equal.equals(bundle(s, 'before'), cursor))
        .toList();
    visualRequire(
        adjacent.length == 1, 'broken/ambiguous candidate bundle adjacency');
    final stage = adjacent.single;
    cursor = bundle(stage, 'after');
    visualRequire(!seen.any((s) => _equal.equals(s, cursor)),
        'cyclic candidate bundle adjacency');
    seen.add(cursor);
    ordered.add(stage);
    pending.remove(stage);
  }
  return ordered;
}

/// Historical stages have already validated their own immutable policy.
void validateVisualSourceChain(
    String name, Map historical, Map current, List<Map> stages) {
  Map cursor = historical;
  final ordered = orderedVisualStages(stages);
  String pubspecAt(Object? revision) {
    final result = Process.runSync(
        'timeout', ['10', 'git', 'show', '$revision:pubspec.yaml']);
    visualRequire(
        result.exitCode == 0, 'cannot read base pubspec: ${result.stderr}');
    return result.stdout as String;
  }

  if (name == 'shader-contracts') {
    String? beforeAnt;
    for (final stage in ordered.where((s) => s['task'] == langtonAntTask)) {
      final record = stage['binding_maps'][name] as Map;
      beforeAnt = pubspecAt(stage['base_revision']);
      final afterAnt = beforeAnt.replaceFirst('    - $_removedAntShader\n', '');
      visualRequire(
          beforeAnt != afterAnt &&
              sha256.convert(utf8.encode(beforeAnt)).toString() ==
                  record['before']['pubspec.yaml'] &&
              sha256.convert(utf8.encode(afterAnt)).toString() ==
                  record['after']['pubspec.yaml'],
          'exact ant removes only its retired shader registration');
    }
    const ulamRegistration = '    - $_ulamShader\n';
    for (final stage in ordered.where((s) => s['task'] == ulamSpiralTask)) {
      final record = stage['binding_maps'][name] as Map;
      final before = pubspecAt(stage['base_revision']);
      const recamanRegistration =
          '    - shaders/number_theory/recaman_arcs_gpu.frag\n';
      final after = before
          .replaceFirst(
              recamanRegistration, '$recamanRegistration$ulamRegistration')
          .replaceFirst('1053 production fractals', '1054 production fractals');
      visualRequire(
          !before.contains(ulamRegistration) &&
              after.contains(ulamRegistration) &&
              sha256.convert(utf8.encode(before)).toString() ==
                  record['before']['pubspec.yaml'] &&
              sha256.convert(utf8.encode(after)).toString() ==
                  record['after']['pubspec.yaml'],
          'Ulam adds only its shader registration and bumps the count');
    }
    const sacksRegistration = '    - $_sacksShader\n';
    for (final stage in ordered.where((s) => s['task'] == sacksSpiralTask)) {
      final record = stage['binding_maps'][name] as Map;
      final before = pubspecAt(stage['base_revision']);
      final after = before
          .replaceFirst(ulamRegistration, '$ulamRegistration$sacksRegistration')
          .replaceFirst('1054 production fractals', '1055 production fractals');
      visualRequire(
          !before.contains(sacksRegistration) &&
              after.contains(sacksRegistration) &&
              sha256.convert(utf8.encode(before)).toString() ==
                  record['before']['pubspec.yaml'] &&
              sha256.convert(utf8.encode(after)).toString() ==
                  record['after']['pubspec.yaml'],
          'Sacks adds only its shader registration and bumps the count');
    }
    for (final stage in ordered.where((s) => s['task'] == deadModulesTask)) {
      final record = stage['binding_maps'][name] as Map;
      final before = pubspecAt(stage['base_revision']);
      visualRequire(
          before.contains(deadModulesRemovedDependency) &&
              sha256.convert(utf8.encode(before)).toString() ==
                  record['before']['pubspec.yaml'] &&
              sha256
                      .convert(utf8.encode(before.replaceFirst(
                          deadModulesRemovedDependency, '')))
                      .toString() ==
                  record['after']['pubspec.yaml'],
          'dead modules removes only its unused dev dependency');
    }
    const imordialRegistration =
        '    - shaders/3d_and_hypercomplex/raymarched_volumes/imordial_brot_gpu.frag\n';
    final galleryCount =
        '${1055 + fractalArtGalleryModuleIds.length} production fractals';
    const galleryRegistrations =
        '    - $_artGalleryShader\n    - $_sculptureGalleryShader\n';
    for (final stage
        in ordered.where((s) => s['task'] == fractalArtGalleriesTask)) {
      final record = stage['binding_maps'][name] as Map;
      final before = pubspecAt(stage['base_revision']);
      final after = before
          .replaceFirst(imordialRegistration,
              '$imordialRegistration$galleryRegistrations')
          .replaceFirst('1055 production fractals', galleryCount);
      visualRequire(
          !before.contains(galleryRegistrations) &&
              after.contains(galleryRegistrations) &&
              sha256.convert(utf8.encode(before)).toString() ==
                  record['before']['pubspec.yaml'] &&
              sha256.convert(utf8.encode(after)).toString() ==
                  record['after']['pubspec.yaml'],
          'Art galleries add only their shader registrations and bump the count');
    }
    const noticesRegistration = '    - THIRD_PARTY_NOTICES.md\n';
    for (final stage
        in ordered.where((s) => s['task'] == licencesAndCreditsTask)) {
      final record = stage['binding_maps'][name] as Map;
      final before = pubspecAt(stage['base_revision']);
      const assets = '  assets:\n';
      final after = before.replaceFirst(assets, '$assets$noticesRegistration');
      visualRequire(
          before.contains(assets) &&
              !before.contains(noticesRegistration) &&
              sha256.convert(utf8.encode(before)).toString() ==
                  record['before']['pubspec.yaml'] &&
              sha256.convert(utf8.encode(after)).toString() ==
                  record['after']['pubspec.yaml'],
          'licences and credits adds only its notices asset');
    }
    // After #96, the pre-retirement bytes are the historical witness for
    // the fixture insertion, even when a test verifies just a chain prefix.
    // Reverse the notices asset and the exact spiral and gallery additions
    // for these historical prefix checks.
    var pubspec = File('pubspec.yaml')
        .readAsStringSync()
        .replaceFirst(noticesRegistration, '');
    if (pubspec.contains(galleryRegistrations)) {
      pubspec = pubspec
          .replaceFirst(galleryRegistrations, '')
          .replaceFirst(galleryCount, '1055 production fractals');
    }
    // #147 removed one unused dev dependency. Put it back for the same
    // historical prefix checks.
    if (!pubspec.contains(deadModulesRemovedDependency)) {
      const next = '  flutter_lints: ';
      visualRequire(
          ordered.every((s) => s['task'] != deadModulesTask) ||
              pubspec.contains(next),
          'dead modules pubspec anchor');
      pubspec =
          pubspec.replaceFirst(next, '$deadModulesRemovedDependency$next');
    }
    if (pubspec.contains(sacksRegistration)) {
      pubspec = pubspec
          .replaceFirst(sacksRegistration, '')
          .replaceFirst('1055 production fractals', '1054 production fractals');
    }
    final currentPubspec = pubspec.contains(ulamRegistration)
        ? pubspec.replaceFirst(ulamRegistration, '').replaceFirst(
            '1054 production fractals', '1053 production fractals')
        : pubspec;
    const antRegistration = '    - $_removedAntShader\n';
    var fixturePubspec = currentPubspec;
    if (!currentPubspec.contains(antRegistration)) {
      fixturePubspec = beforeAnt ?? pubspecAt(_langtonAntBase);
      visualRequire(
          currentPubspec == fixturePubspec.replaceFirst(antRegistration, ''),
          'stale pubspec source binding after exact ant');
    }
    for (final stage in ordered.where((s) => s['task'] == visualSurfaceTask)) {
      final record = stage['binding_maps'][name] as Map;
      if (record['before']['pubspec.yaml'] == record['after']['pubspec.yaml']) {
        continue;
      }
      final before = pubspecAt(stage['base_revision']);
      visualRequire(
          sha256.convert(utf8.encode(before)).toString() ==
                  record['before']['pubspec.yaml'] &&
              sha256.convert(utf8.encode(fixturePubspec)).toString() ==
                  record['after']['pubspec.yaml'],
          'stale pubspec source binding');
      validateVisualFixtureRegistration(before, fixturePubspec);
    }
  }
  for (final stage in ordered) {
    visualRequire(_equal.equals(stage['binding_maps'][name]['before'], cursor),
        'broken stage adjacency for $name');
    cursor = stage['binding_maps'][name]['after'] as Map;
  }
  visualRequire(
      _equal.equals(cursor, current), 'stale candidate bindings $name');
}

Object? _at(Object? document, List<String> path) {
  for (final key in path) {
    document =
        document is List ? document[int.parse(key)] : (document as Map)[key];
  }
  return document;
}

bool _allowedDelta(String name, Map document, Map delta, String task) {
  final path = (delta['path'] as String).split('/').skip(1).toList();
  if (task == mandelbrotDf2Task && name == 'precision-replay') {
    if (path.length != 2 || path.first != 'expected') return false;
    final inputs = document['inputs'] as List;
    final i = int.tryParse(path.last);
    if (i == null || i < 0 || i >= inputs.length) return false;
    final input = inputs[i] as Map;
    final zoom = input['zoom'];
    final before = _at(document, path) as Map;
    return input['moduleId'] == 'mandelbrot' &&
        input['dimension'] == 'twoD' &&
        zoom is num &&
        zoom >= 1e4 &&
        zoom < 5e6 &&
        before['renderPath'] == 'gpuFloat' &&
        _equal.equals(delta['after'], {
          ...before,
          'renderPath': 'gpuDoubleFloat',
          'tier': 'extendedGpu',
          'exactness': 'extendedGpuPreview',
        });
  }
  if (path.length < 4 || path[0] != 'payload' || path[1] != 'records')
    return false;
  final records = document['payload']['records'] as List;
  final index = int.tryParse(path[2]);
  if (index == null || index < 0 || index >= records.length) return false;
  final record = records[index] as Map;
  if (task == catalogStartHereTask) {
    final catalog = record['catalog'];
    return name == 'modules' &&
        record['id'] == 'f1143_anti_buddhabrot' &&
        path.length == 6 &&
        path[3] == 'catalog' &&
        path[4] == '0' &&
        path[5] == 'hidden_from_explore' &&
        catalog is List &&
        catalog.isNotEmpty &&
        catalog.first['id'] == 'core.f1143_anti_buddhabrot' &&
        delta['before'] == false &&
        delta['after'] == true;
  }
  final id = record['module_id'];
  if (task == mandelbrotDf2Task) {
    if (name != 'capabilities' ||
        id != 'mandelbrot' ||
        path.length != 5 ||
        path[3] != 'precision_samples' ||
        path[4] != '1') {
      return false;
    }
    final before = _at(document, path) as Map;
    return before['zoom'] == 1e5 &&
        before['path'] == 'gpuFloat' &&
        _equal.equals(delta['after'], {
          ...before,
          'path': 'gpuDoubleFloat',
          'shader_asset': 'shaders/legacy/precision/mandelbrot_df2.frag',
          'tier': 'extendedGpu',
          'exactness': 'extendedGpuPreview',
        });
  }
  if (task == juliaUniformOrderTask) {
    if (id != 'mandel_julia_dual') return false;
    if (name == 'parameters' && path.length == 4 && path[3] == 'parameters') {
      final sibling =
          records.singleWhere((r) => r['module_id'] == 'julia_dual');
      final juliaC = (sibling['parameters'] as List)
          .where((p) => p['id'] == 'juliaCReal' || p['id'] == 'juliaCImag');
      return _equal
          .equals(delta['after'], [...record['parameters'], ...juliaC]);
    }
    if (name != 'presets' ||
        !(path.length == 5 && path[3] == 'default' && path[4] == 'params' ||
            path.length == 6 &&
                path[3] == 'built_in' &&
                path[4] == '0' &&
                path[5] == 'params')) {
      return false;
    }
    final params = _at(document, path) as Map;
    return !params.containsKey('juliaCReal') &&
        !params.containsKey('juliaCImag') &&
        _equal.equals(delta['after'], {
          ...params,
          'juliaCReal': -0.7269,
          'juliaCImag': 0.1889,
        });
  }
  if (task == escapeTimeUniformDefaultsTask) {
    if (name == 'capabilities') {
      if (id != 'halley' || path.length != 5 || path[3] != 'mathematics') {
        return false;
      }
      return switch (path[4]) {
        'qualification' => delta['after'] ==
            'Source-reviewed update; color does not prove convergence',
        'default_formula' => delta['after'] ==
            "z(n+1) = z - 1.0*2*f*f'/(2*f'^2 - f*f''); f(z) = z^3 - 1; regularized division",
        _ => false,
      };
    }
    final defaults = _escapeTimeUniformDefaults[id];
    if (defaults == null) return false;
    final after = delta['after'];
    if (name == 'parameters' && path.length == 4 && path[3] == 'parameters') {
      final before = record['parameters'] as List;
      if (after is! List ||
          after.length != before.length + defaults.length ||
          !_equal.equals(after.take(before.length).toList(), before)) {
        return false;
      }
      var index = before.length;
      for (final entry in defaults.entries) {
        final param = after[index];
        if (param is! Map ||
            param['order'] != index ||
            param['id'] != entry.key ||
            param['default'] != entry.value ||
            before.any((p) => p['id'] == entry.key)) {
          return false;
        }
        index++;
      }
      return true;
    }
    if (name != 'presets' ||
        !(path.length == 5 && path[3] == 'default' && path[4] == 'params' ||
            path.length == 6 &&
                path[3] == 'built_in' &&
                path[4] == '0' &&
                path[5] == 'params')) {
      return false;
    }
    final params = _at(document, path) as Map;
    return !defaults.keys.any(params.containsKey) &&
        _equal.equals(after, {...params, ...defaults});
  }
  final ids = task == visualSurfaceTask
      ? ['mandelbulb', 'mandelbox']
      : task == visualDefaultsTask
          ? visualPilotIds.take(3).toList()
          : [];
  if (!ids.contains(id)) return false;
  if (name == 'presets') {
    if (path[3] != 'default') return false;
    if (path.length == 6 && path[4] == 'params' && path[5] == 'colorScheme') {
      final value = delta['after'];
      return value is num &&
          value == value.roundToDouble() &&
          value >= 0 &&
          value <=
              (id == 'mandelbulb'
                  ? 4
                  : id == 'mandelbox'
                      ? 8
                      : 63) &&
          (task != visualSurfaceTask || value == (id == 'mandelbulb' ? 4 : 8));
    }
    return path.length == 6 &&
        path[4] == 'view' &&
        ['zoom', 'panX', 'panY', 'rotX', 'rotY', 'rotZ'].contains(path[5]) &&
        delta['after'] is num &&
        (delta['after'] as num).isFinite &&
        (path[5] != 'zoom' || (delta['after'] as num) > 0);
  }
  if (name != 'parameters' || path.length != 6 || path[3] != 'parameters')
    return false;
  final parameter = _at(document, path.take(5).toList()) as Map;
  if (parameter['id'] != 'colorScheme') return false;
  if (task == visualDefaultsTask) {
    final value = delta['after'];
    return path[5] == 'default' &&
        value is num &&
        value == value.roundToDouble() &&
        value >= (parameter['min'] as num) &&
        value <= (parameter['max'] as num);
  }
  final max = id == 'mandelbulb' ? 4 : 8;
  if (path[5] == 'max')
    return delta['before'] == max - 1 && delta['after'] == max;
  if (path[5] != 'options') return false;
  final old = delta['before'] as List, next = delta['after'] as List;
  return next.length == old.length + 1 &&
      _equal.equals(next.take(old.length).toList(), old) &&
      _equal.equals(next.last, {'value': max, 'label_en': 'Sculptural'});
}

/// Only one named test fixture may be appended; production contracts stay exact.
Map visualFixtureContract() => {
      'asset': visualFixture,
      'declared_in_pubspec': true,
      'module_ids': <String>[],
      'status': 'declarations_resolved',
      'includes': ['flutter/runtime_effect.glsl'],
      'float_slots': [
        {'name': 'uResolution', 'type': 'vec2', 'slot': 0, 'width': 2},
        {'name': 'uCase', 'type': 'float', 'slot': 2, 'width': 1},
      ],
      'float_slot_count': 3,
      'samplers': [],
      'sampler_count': 0,
      'unresolved': [],
      'dart_setter_abi': {
        'status': 'unresolved',
        'source_path': 'lib/core/modules/module_registry.dart',
        'shader_source_path': visualFixture,
        'reason':
            'Opaque UniformSetter closures are not introspected; declarations do not certify setter compatibility or a wgpu ABI.',
      },
    };

// Rank independently of the lexical layout of the records array. Verify the
// actual order is dense before removing the inserted records, so arbitrary
// gaps or duplicate ranks cannot disappear during projection.
void _projectOrder(List<Map> records, String key, Set<Map> removed) {
  visualRequire(
      records.every((r) => r[key] is int), 'catalog addition invalid $key');
  records.sort((a, b) => (a[key] as int).compareTo(b[key] as int));
  for (var i = 0, rank = 0; i < records.length; i++) {
    final record = records[i];
    visualRequire(record[key] == i, 'catalog addition non-dense $key');
    if (!removed.contains(record)) record[key] = rank++;
  }
}

void _evolveCatalogAddition(String name, Map document, Map stage) {
  final key = _inventoryRecordKey(name);
  final ids = (stage['added_module_ids'] as List).cast<String>().toSet();
  final deltas = stage['semantic_deltas'] as Map;
  final added = name == 'shader-contracts' ? _addedAssets(deltas, ids) : ids;
  final payload = document['payload'] as Map;
  final before = (payload['records'] as List).cast<Map>();
  visualRequire(!before.any((r) => added.contains(r[key])),
      'catalog addition ID/asset already present in $name');
  final after = (deltas[name] as List).cast<Map>();
  // Copy before re-ranking; never mutate receipt records or historical bytes.
  final projected = name == 'modules' ? after.map(_copy).toList() : after;
  if (name == 'modules') {
    final removed = projected.where((r) => added.contains(r[key])).toSet();
    final allEntries = <Map>[];
    final removedEntries = <Map>{};
    final catalogIds = <String>{};
    for (final record in projected) {
      final catalog = record['catalog'];
      visualRequire(record.containsKey('registry_order') && catalog is List,
          'catalog addition invalid module order data');
      for (final entry in catalog as List) {
        visualRequire(
            entry is Map &&
                entry['id'] is String &&
                catalogIds.add(entry['id'] as String),
            'catalog addition invalid/duplicate catalog ID');
        allEntries.add(entry as Map);
        if (removed.contains(record)) removedEntries.add(entry);
      }
    }
    _projectOrder(projected.where((r) => r['registry_order'] != null).toList(),
        'registry_order', removed);
    _projectOrder(allEntries, 'order', removedEntries);
  }
  visualRequire(
      canonicalJson(projected.where((r) => !added.contains(r[key])).toList()) ==
          canonicalJson(before),
      'catalog addition changes existing records in $name; restore them before recording the addition');
  // Keep the result independent of the input stage for subsequent evolution.
  payload['records'] = jsonDecode(jsonEncode(after));
}

Map evolveVisualDocument(String name, Map historical, List<Map> stages) {
  final document = _copy(historical);
  for (final stage in orderedVisualStages(stages)) {
    if (isCatalogAdditionTask(stage['task'])) {
      if (baselineNames.contains(name))
        _evolveCatalogAddition(name, document, stage);
      continue;
    }
    for (final delta in ((stage['semantic_deltas'] as Map)[name] as List? ?? [])
        .cast<Map>()) {
      visualRequire(
          _equal.equals(delta.keys.toSet(), {'path', 'before', 'after'}),
          'semantic delta keys');
      final path = (delta['path'] as String).split('/').skip(1).toList();
      final fixture = name == 'shader-contracts' &&
          stage['task'] == visualSurfaceTask &&
          delta['path'] == '/payload/records/-';
      if (fixture) {
        final records = document['payload']['records'] as List;
        visualRequire(
            delta['before'] == null &&
                _equal.equals(delta['after'], visualFixtureContract()) &&
                !records.cast<Map>().any((r) => r['asset'] == visualFixture) &&
                stage['binding_maps'][name]['after'][visualFixture] is String &&
                stage['binding_maps'][name]['before']['pubspec.yaml'] !=
                    stage['binding_maps'][name]['after']['pubspec.yaml'],
            'only named fixture addition with source/pubspec binding');
        // Collector order is lexical by asset, not appended source order.
        records.add(delta['after']);
        records.sort(
            (a, b) => (a['asset'] as String).compareTo(b['asset'] as String));
        continue;
      }
      visualRequire(
          // orderedVisualStages already verified these exact bundles.
          stage['task'] == langtonAntTask ||
              stage['task'] == langtonAntPlaybackTask ||
              stage['task'] == offsetDefaultViewsTask ||
              stage['task'] == focalZoomClampTask ||
              (stage['task'] == visualDefaultsTask &&
                  _curatedRuntimeDocuments.contains(name)) ||
              _allowedDelta(name, document, delta, stage['task'] as String),
          'undeclared semantic delta $name ${delta['path']}');
      visualRequire(
          _equal.equals(_at(document, path), delta['before']) &&
              !_equal.equals(delta['before'], delta['after']),
          'stale/no-op semantic delta');
      final parent = _at(document, path.take(path.length - 1).toList());
      if (parent is List) {
        final index = int.parse(path.last);
        if (stage['task'] == langtonAntTask && name == 'shader-contracts') {
          parent.removeAt(index); // Verified retired shader record above.
        } else {
          parent[index] = delta['after'];
        }
      } else {
        (parent as Map)[path.last] = delta['after'];
      }
    }
  }
  return document;
}

/// Exhaustive accounting is also tested on hosts without plugins/devices.
void validateVisualCaptureCounts(
    {required int selected,
    required int rendered,
    required int failed,
    required int skipped}) {
  visualRequire(
      selected > 0 && rendered == selected && failed == 0 && skipped == 0,
      'incomplete capture: selected=$selected rendered=$rendered failed=$failed skipped=$skipped; restore shader/plugin/export support and rerun');
}
