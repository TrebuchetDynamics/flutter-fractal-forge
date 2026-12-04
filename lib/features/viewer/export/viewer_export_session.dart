import 'package:flutter/foundation.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/core/models/fractal_view_state.dart';
import 'package:flutter_fractals/core/services/platform/deep_link_codec.dart';
import 'package:flutter_fractals/core/services/platform/deep_link_service.dart';
import 'package:flutter_fractals/features/looper/looper_controller.dart';

enum ViewerExportPhase { idle, sheetOpen, exporting }

/// Links to the captured module, parameters and view with the viewer's effects.
/// Image exports can override the viewer's background with the export option.
/// With [loop], [params] and [view] are keyframe A; `loopOmitted` in the
/// result indicates the loop did not fit within the share-link limits.
({Uri uri, bool loopOmitted}) buildViewerShareUri({
  required String moduleId,
  required Map<String, Object> params,
  required FractalViewState view,
  required FractalController controller,
  bool? transparentBackground,
  bool readable = kIsWeb,
  LooperPlan? loop,
}) {
  final base = DeepLinkService.buildWebUri(
    moduleId: moduleId,
    params: params,
    view: loop == null
        ? view.copyWith(trajectory: controller.view.trajectory)
        : view,
    transparentBackground:
        transparentBackground ?? controller.transparentBackground,
    rotationLocked: controller.rotationLocked,
    glowEnabled: controller.glowEnabled,
    glowSigma: controller.glowSigma,
    glowIntensity: controller.glowIntensity,
    fluidModeEnabled: controller.fluidModeEnabled,
    fluidStrength: controller.fluidStrength,
    kaleidoscopeEnabled: controller.kaleidoscopeEnabled,
    kaleidoscopeSectors: controller.kaleidoscopeSectors,
    kaleidoscopeMirror: controller.kaleidoscopeMirror,
    kaleidoscopeRotation: controller.kaleidoscopeRotation,
    kaleidoscopeMirrorMode: controller.kaleidoscopeMirrorMode,
    includeDefaults: readable,
    readable: readable,
  );
  if (loop == null) return (uri: base, loopOmitted: false);
  final uri = DeepLinkCodec.tryAddLoop(base, (
    duration: loop.duration,
    points: [
      for (final point in loop.points) (view: point.view, params: point.params)
    ],
  ));
  return (uri: uri ?? base, loopOmitted: uri == null);
}

class ViewerShareCaption {
  const ViewerShareCaption._();

  /// Community handle every share carries so posts cluster under one
  /// discoverable brand on social platforms.
  static const String handle = '@FractalForgeApp';

  /// Broad hashtag: shorter and more likely to be searched than an app tag.
  static const String hashtag = '#fractal';

  /// Builds the social caption attached to a shared fractal.
  ///
  /// [shareUrl] should be a universal link (see [buildViewerShareUri])
  /// that reopens this exact view. Including it turns every share into a
  /// tappable, reproducible "coordinate drop" instead of plain text the viewer
  /// has to re-enter by hand.
  static String build({
    required String fractalName,
    String? shareUrl,
  }) {
    final lines = <String>['$fractalName in Fractal Forge.'];
    if (shareUrl != null && shareUrl.isNotEmpty) {
      lines.add(shareUrl);
    }
    lines.add('$handle $hashtag');
    return lines.join('\n');
  }
}

/// Normalizes export progress telemetry for determinate UI rendering.
///
/// Export backends may report malformed progress while falling back between
/// codecs or platform capture paths. Keep invalid samples indeterminate instead
/// of letting [double.clamp] turn NaN into a determinate edge value.
class ViewerExportProgress {
  const ViewerExportProgress._();

  static double? normalize(double progress) {
    if (!progress.isFinite) return null;
    return progress.clamp(0.0, 1.0).toDouble();
  }
}

@immutable
class ViewerExportAutoExplorePlayback {
  final bool isExploring;
  final bool isPaused;
  final bool pausedByUserCorrection;

  const ViewerExportAutoExplorePlayback({
    required this.isExploring,
    required this.isPaused,
    required this.pausedByUserCorrection,
  }) : assert(
          !pausedByUserCorrection || (isExploring && !isPaused),
          'pausedByUserCorrection is only valid while auto-explore is armed',
        );

  bool get isArmedButTemporarilyYielded =>
      isExploring && !isPaused && pausedByUserCorrection;
}

/// Pure pause/resume plan for export flows that temporarily suspend auto-explore.
///
/// Pause any armed, unpaused service, including one yielded to a user gesture.
/// Resume only when export paused active auto-motion itself; a yielded service
/// stays paused until the user explicitly resumes it.
@immutable
class ViewerExportAutoExplorePausePlan {
  final bool pauseService;
  final bool resumeWhenFinished;

  const ViewerExportAutoExplorePausePlan({
    required this.pauseService,
    required this.resumeWhenFinished,
  });

  factory ViewerExportAutoExplorePausePlan.fromPlayback(
    ViewerExportAutoExplorePlayback playback,
  ) {
    final ownsAutoMotion = playback.isExploring &&
        !playback.isPaused &&
        !playback.pausedByUserCorrection;
    return ViewerExportAutoExplorePausePlan(
      pauseService: playback.isExploring && !playback.isPaused,
      resumeWhenFinished: ownsAutoMotion,
    );
  }
}

@immutable
class ViewerExportSession {
  final ViewerExportPhase phase;
  final bool resumeAutoExploreWhenFinished;
  final double? progress;

  const ViewerExportSession({
    this.phase = ViewerExportPhase.idle,
    this.resumeAutoExploreWhenFinished = false,
    this.progress,
  });

  bool get freezeFrame => phase != ViewerExportPhase.idle;
  bool get isExporting => phase == ViewerExportPhase.exporting;
  bool get isSheetOpen => phase == ViewerExportPhase.sheetOpen;

  ViewerExportSession openSheet({
    required bool resumeAutoExploreWhenFinished,
  }) {
    return ViewerExportSession(
      phase: ViewerExportPhase.sheetOpen,
      resumeAutoExploreWhenFinished: resumeAutoExploreWhenFinished,
    );
  }

  ViewerExportSession dismissSheet() {
    if (!isSheetOpen) return this;
    return const ViewerExportSession();
  }

  ViewerExportSession startExport() {
    if (isExporting) return this;
    return ViewerExportSession(
      phase: ViewerExportPhase.exporting,
      resumeAutoExploreWhenFinished: resumeAutoExploreWhenFinished,
      progress: 0,
    );
  }

  ViewerExportSession updateProgress(double nextProgress) {
    if (!isExporting) return this;
    return ViewerExportSession(
      phase: phase,
      resumeAutoExploreWhenFinished: resumeAutoExploreWhenFinished,
      progress: ViewerExportProgress.normalize(nextProgress),
    );
  }

  /// Visibility loss relinquishes export-owned playback, not the export itself.
  /// Keep this intent revoked even if the app returns before export finishes.
  ViewerExportSession withoutAutoExploreResume() {
    if (!resumeAutoExploreWhenFinished) return this;
    return ViewerExportSession(phase: phase, progress: progress);
  }

  ViewerExportSession finish() => const ViewerExportSession();
}
