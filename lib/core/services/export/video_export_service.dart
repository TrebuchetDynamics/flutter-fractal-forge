import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:vector_math/vector_math_64.dart';
import 'package:image/image.dart' as img;
import 'package:flutter_fractals/core/models/video_export_options.dart';
import 'package:flutter_fractals/core/models/fractal_view_state.dart';
import 'package:flutter_fractals/core/services/export/export_coordinator.dart';
import 'package:flutter_fractals/core/services/export/export_worker.dart';
import 'package:flutter_fractals/shared/utils/byte_format.dart';

/// Result of a video export operation.
class VideoExportResult {
  final File file;
  final String filePath;
  final int frameCount;
  final Duration duration;
  final int fileSizeBytes;
  final VideoResolution resolution;
  final VideoExportFormat format;

  VideoExportResult({
    required this.file,
    required this.filePath,
    required this.frameCount,
    required this.duration,
    required this.fileSizeBytes,
    required this.resolution,
    required this.format,
  });

  String get formattedSize => formatByteSize(fileSizeBytes);
}

/// Replayable frame timeline contract for video animations.
class VideoFrameTimeline {
  const VideoFrameTimeline._();

  /// Returns normalized progress in [0, 1] for a frame sequence.
  ///
  /// A single-frame export is defined as the start of the animation. This keeps
  /// frame interpolation deterministic without dividing by zero.
  static double progress({
    required int frameIndex,
    required int totalFrames,
  }) {
    if (totalFrames <= 0) {
      throw ArgumentError('Invalid totalFrames: $totalFrames');
    }
    if (totalFrames == 1) {
      return 0.0;
    }

    return (frameIndex / (totalFrames - 1)).clamp(0.0, 1.0).toDouble();
  }
}

/// Replayable zoom-factor contract for zoom-in/zoom-out video animations.
///
/// Zoom factors below 1.0 invert the selected animation direction, while
/// zero/non-finite factors produce invalid zooms. Treat malformed factors as a
/// neutral 1.0x movement so stale/custom options cannot poison captured frames.
class VideoZoomFactor {
  static const double neutral = 1.0;

  const VideoZoomFactor._();

  static double normalize(double zoomFactor) {
    if (!zoomFactor.isFinite || zoomFactor < neutral) return neutral;
    return zoomFactor;
  }
}

/// Replayable start-zoom contract for video animation frames.
///
/// Stored or caller-provided views can bypass controller zoom clamps. Normalize
/// at the export-frame boundary so interpolation and pan-orbit radius math never
/// emit NaN/Infinity to the caller's update callback.
class VideoStartZoom {
  static const double neutral = 1.0;

  const VideoStartZoom._();

  static double normalize(double zoom) {
    if (!zoom.isFinite || zoom <= 0.0) return neutral;
    return zoom;
  }

  static double panOrbitRadius(double zoom) => 0.5 / normalize(zoom);
}

/// Replayable start-view contract for video animation frames.
///
/// Zoom was already normalized at the export boundary, but pan and rotation can
/// also be restored from stale persisted state or direct callers. Keep all view
/// components finite before frame interpolation so every animation type can hand
/// a replayable [FractalViewState] to the caller's update callback.
final class VideoStartView {
  final FractalViewState view;
  final bool zoomWasNormalized;
  final bool panWasNormalized;
  final bool rotationWasNormalized;

  const VideoStartView._({
    required this.view,
    required this.zoomWasNormalized,
    required this.panWasNormalized,
    required this.rotationWasNormalized,
  });

  factory VideoStartView.normalize(FractalViewState startView) {
    final pan = startView.pan;
    final rotation = startView.rotation;
    final zoom = VideoStartZoom.normalize(startView.zoom);
    final normalizedPan = Vector2(
      _finiteOrZero(pan.x),
      _finiteOrZero(pan.y),
    );
    final normalizedRotation = Vector3(
      _finiteOrZero(rotation.x),
      _finiteOrZero(rotation.y),
      _finiteOrZero(rotation.z),
    );

    return VideoStartView._(
      view: FractalViewState(
        pan: normalizedPan,
        zoom: zoom,
        rotation: normalizedRotation,
        trajectory: startView.trajectory,
      ),
      zoomWasNormalized: zoom != startView.zoom,
      panWasNormalized: !_isFiniteVector2(pan),
      rotationWasNormalized: !_isFiniteVector3(rotation),
    );
  }

  double get zoom => view.zoom;
  double get panOrbitRadius => VideoStartZoom.panOrbitRadius(zoom);
  bool get wasNormalized =>
      zoomWasNormalized || panWasNormalized || rotationWasNormalized;

  static double _finiteOrZero(double value) => value.isFinite ? value : 0.0;

  static bool _isFiniteVector2(Vector2 value) =>
      value.x.isFinite && value.y.isFinite;

  static bool _isFiniteVector3(Vector3 value) =>
      value.x.isFinite && value.y.isFinite && value.z.isFinite;
}

/// Replayable parameter-sweep frame contract for video animations.
///
/// [VideoExportService.calculateParameterFrame] hands updates to an arbitrary
/// caller callback, so malformed sweep configs must be contained here instead
/// of relying on a later controller to reject NaN/Infinity or empty IDs.
class VideoParameterSweepPlan {
  final String parameterId;
  final double startValue;
  final double endValue;
  final double timelineProgress;
  final double sweepProgress;
  final double easedProgress;
  final double value;

  const VideoParameterSweepPlan._({
    required this.parameterId,
    required this.startValue,
    required this.endValue,
    required this.timelineProgress,
    required this.sweepProgress,
    required this.easedProgress,
    required this.value,
  });

  factory VideoParameterSweepPlan.fromSweep({
    required ParameterSweepConfig sweep,
    required AnimationEasing easing,
    required double timelineProgress,
  }) {
    final sweepProgress = sweep.pingPong
        ? timelineProgress < 0.5
            ? timelineProgress * 2
            : 2 - timelineProgress * 2
        : timelineProgress;
    final easedProgress = easing.apply(sweepProgress);
    final value =
        sweep.startValue + (sweep.endValue - sweep.startValue) * easedProgress;

    return VideoParameterSweepPlan._(
      parameterId: sweep.parameterId,
      startValue: sweep.startValue,
      endValue: sweep.endValue,
      timelineProgress: timelineProgress,
      sweepProgress: sweepProgress,
      easedProgress: easedProgress,
      value: value,
    );
  }

  bool get isReplayable {
    return parameterId.isNotEmpty &&
        startValue.isFinite &&
        endValue.isFinite &&
        timelineProgress.isFinite &&
        sweepProgress.isFinite &&
        easedProgress.isFinite &&
        value.isFinite;
  }

  Map<String, double> toUpdates() {
    if (!isReplayable) return const {};
    return {parameterId: value};
  }
}

/// Replayable encoding contract for video exports.
///
/// MP4 is selectable in the public options model, but this Dart-only exporter
/// currently has a GIF encoder. Keep the fallback explicit so output filename,
/// bytes, and reported format cannot silently drift apart.
class VideoExportEncodingPlan {
  final VideoExportFormat requestedFormat;
  final VideoExportFormat effectiveFormat;

  const VideoExportEncodingPlan._({
    required this.requestedFormat,
    required this.effectiveFormat,
  });

  factory VideoExportEncodingPlan.forFormat(
    VideoExportFormat requestedFormat,
  ) {
    return VideoExportEncodingPlan._(
      requestedFormat: requestedFormat,
      effectiveFormat: switch (requestedFormat) {
        VideoExportFormat.gif => VideoExportFormat.gif,
        VideoExportFormat.mp4 => VideoExportFormat.gif,
      },
    );
  }

  bool get usesFallback => requestedFormat != effectiveFormat;

  VideoExportOptions applyTo(VideoExportOptions options) {
    if (options.format == effectiveFormat) return options;
    return options.copyWith(format: effectiveFormat);
  }
}

/// Service for exporting fractal animations as video.
class VideoExportService {
  final ExportCoordinator? _coordinatorOverride;
  final ExportWorker worker;

  const VideoExportService({
    ExportCoordinator? coordinator,
    this.worker = const IsolateExportWorker(),
  }) : _coordinatorOverride = coordinator;

  ExportCoordinator get _coordinator =>
      _coordinatorOverride ?? ExportCoordinator.shared;

  /// Returns the format this Dart-only exporter can encode today.
  VideoExportFormat resolveEffectiveFormat(VideoExportFormat requested) {
    return VideoExportEncodingPlan.forFormat(requested).effectiveFormat;
  }

  VideoExportEncodingPlan encodingPlanFor(VideoExportOptions options) {
    return VideoExportEncodingPlan.forFormat(options.format);
  }

  /// Calculate the view state for a given frame in the animation.
  FractalViewState calculateAnimationFrame({
    required FractalViewState startView,
    required VideoExportOptions options,
    required int frameIndex,
    required int totalFrames,
  }) {
    final t = VideoFrameTimeline.progress(
      frameIndex: frameIndex,
      totalFrames: totalFrames,
    );
    final easedT = options.easing.apply(t);
    final replayableStart = VideoStartView.normalize(startView);
    final replayableStartView = replayableStart.view;
    final startZoom = replayableStart.zoom;

    switch (options.animationType) {
      case VideoAnimationType.zoomIn:
        final zoomFactor = VideoZoomFactor.normalize(options.zoomFactor);
        final targetZoom = startZoom * zoomFactor;
        final newZoom = startZoom + (targetZoom - startZoom) * easedT;
        return replayableStartView.copyWith(zoom: newZoom);

      case VideoAnimationType.zoomOut:
        final zoomFactor = VideoZoomFactor.normalize(options.zoomFactor);
        final targetZoom = startZoom / zoomFactor;
        final newZoom = startZoom + (targetZoom - startZoom) * easedT;
        return replayableStartView.copyWith(zoom: newZoom);

      case VideoAnimationType.rotate:
        final angle = easedT * 2 * math.pi;
        final currentRot = replayableStartView.rotation;
        return replayableStartView.copyWith(
          rotation: Vector3(currentRot.x, currentRot.y + angle, currentRot.z),
        );

      case VideoAnimationType.pan:
        final angle = easedT * 2 * math.pi;
        final radius = replayableStart.panOrbitRadius;
        return replayableStartView.copyWith(
          pan: Vector2(
            replayableStartView.pan.x + radius * math.cos(angle),
            replayableStartView.pan.y + radius * math.sin(angle),
          ),
        );

      case VideoAnimationType.parameterSweep:
      case VideoAnimationType.custom:
        return replayableStartView;
    }
  }

  /// Calculate parameter values for a parameter sweep animation.
  Map<String, double> calculateParameterFrame({
    required Map<String, Object> startParams,
    required VideoExportOptions options,
    required int frameIndex,
    required int totalFrames,
  }) {
    final sweep = options.parameterSweep;
    if (sweep == null) return {};

    final timelineProgress = VideoFrameTimeline.progress(
      frameIndex: frameIndex,
      totalFrames: totalFrames,
    );
    final plan = VideoParameterSweepPlan.fromSweep(
      sweep: sweep,
      easing: options.easing,
      timelineProgress: timelineProgress,
    );

    return plan.toUpdates();
  }

  /// Generate a unique filename for the export.
  String generateFilename(VideoExportOptions options) {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    return 'fractal_${options.animationType.name}_$timestamp.${options.format.extension}';
  }

  /// Capture a widget as PNG bytes.
  Future<Uint8List> captureWidget(GlobalKey boundaryKey,
      {double pixelRatio = 2.0}) async {
    final boundary = boundaryKey.currentContext?.findRenderObject()
        as RenderRepaintBoundary?;
    if (boundary == null) {
      throw Exception('Could not find render boundary');
    }

    final image = await boundary.toImage(pixelRatio: pixelRatio);
    try {
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw Exception('Could not capture image');
      }

      return byteData.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  /// Mean absolute luma difference on the 0–255 scale, sampled at 64×64.
  static double loopFrameDifference(img.Image a, img.Image b) {
    const side = 64;
    img.Image sample(img.Image frame) => img.copyResize(
          frame.convert(numChannels: 3, noAnimation: true),
          width: side,
          height: side,
          interpolation: img.Interpolation.average,
        );
    final first = sample(a);
    final last = sample(b);
    var total = 0.0;
    for (final pixel in first) {
      total +=
          (pixel.luminance - last.getPixel(pixel.x, pixel.y).luminance).abs();
    }
    return total / (side * side);
  }

  /// Crossfades a deep frame with the start at the same raster dimensions.
  /// Exact endpoints avoid rounding and give the encoder identical seam pixels.
  static img.Image blendLoopFrame(
      img.Image deep, img.Image start, double weight) {
    if (weight <= 0) return deep;
    if (weight >= 1) return start;
    final frame = deep.convert(numChannels: 4, noAnimation: true);
    final startPixel = start.getPixel(0, 0);
    for (final pixel in frame) {
      final other = start.getPixel(pixel.x, pixel.y, startPixel);
      // Blend premultiplied colors, then store straight alpha for the encoder.
      final deepAlpha = pixel.a * (1 - weight);
      final startAlpha = other.a * weight;
      final alpha = deepAlpha + startAlpha;
      int mix(num a, num b) =>
          alpha == 0 ? 0 : ((a * deepAlpha + b * startAlpha) / alpha).round();
      pixel.setRgba(mix(pixel.r, other.r), mix(pixel.g, other.g),
          mix(pixel.b, other.b), alpha.round());
    }
    return frame;
  }

  /// Encodes camera-loop PNGs with normalized sample times and optional
  /// scale-matched start rasters for the crossfade.
  /// A GIF delay uses centiseconds; rounded cumulative delays preserve the
  /// period. Each endpoint is displayed for half its neighboring interval so
  /// identical seam frames do not pause the loop.
  static Uint8List encodeLoopGif(
    ({
      List<
        (Uint8List png, double weight, double phase, Uint8List? alignedStart)
      >
      frames,
      int fps,
      Duration? seamlessDuration,
    })
    input,
  ) {
    final (:frames, :fps, :seamlessDuration) = input;
    final durationCs = (seamlessDuration?.inMicroseconds ?? 0) / 10000;
    int elapsedCs(int i) {
      if (i == 0) return 0;
      if (i == frames.length) return durationCs.round();
      // The display boundary is halfway between neighboring camera samples.
      return (durationCs * (frames[i - 1].$3 + frames[i].$3) / 2).round();
    }

    final encoder = img.GifEncoder(repeat: 0, samplingFactor: 12);
    img.Image? start;
    for (var i = 0; i < frames.length; i++) {
      final (png, weight, _, alignedStart) = frames[i];
      img.Image frame;
      if (weight >= 1 && start != null) {
        frame = start;
      } else {
        final decoded = img.decodePng(png);
        if (decoded == null) throw StateError('Failed to decode loop frame $i');
        frame = decoded;
        if (frame.width > 480 || frame.height > 480) {
          frame = img.copyResize(
            frame,
            width: frame.width >= frame.height ? 480 : null,
            height: frame.height > frame.width ? 480 : null,
            interpolation: img.Interpolation.average,
          );
        }
        start ??= frame;
        if (weight > 0) {
          final overlay = alignedStart == null
              ? null
              : img.decodePng(alignedStart);
          if (overlay == null ||
              overlay.width != frame.width ||
              overlay.height != frame.height) {
            throw StateError('Invalid aligned start raster for loop frame $i');
          }
          frame = blendLoopFrame(frame, overlay, weight);
        }
      }
      final delay = seamlessDuration != null && frames.length > 1
          ? elapsedCs(i + 1) - elapsedCs(i)
          : 100 ~/ fps;
      encoder.addFrame(frame, duration: delay);
    }
    final bytes = encoder.finish();
    if (bytes == null) throw StateError('No loop frames captured');
    return bytes;
  }

  /// Export video with the given options.
  ///
  /// This method captures frames and encodes them. Full MP4 encoding remains
  /// deferred to a future platform-native implementation.
  Future<VideoExportResult> exportVideo({
    required VideoExportOptions options,
    required FractalViewState startView,
    required Map<String, Object> startParams,
    required String fractalType,
    required void Function(
            FractalViewState view, Map<String, double>? paramUpdates)
        updateView,
    required Future<Uint8List> Function() captureFrame,
    void Function(double progress, String status)? onProgress,
  }) async {
    return _coordinator.run(ExportKind.video, (token) async {
      if (kIsWeb) throw UnsupportedError('exportVideo is not supported on web');
      final encodingPlan = encodingPlanFor(options);
      final effectiveOptions = encodingPlan.applyTo(options);
      final totalFrames = options.totalFrames;

      // Capture and decode frames incrementally to avoid RAM exhaustion
      final capturedFrames = <Uint8List>[];

      for (var i = 0; i < totalFrames; i++) {
        token.throwIfCancelled();
        // Calculate view for this frame
        final view = calculateAnimationFrame(
          startView: startView,
          options: options,
          frameIndex: i,
          totalFrames: totalFrames,
        );

        // Calculate parameter updates if doing a sweep
        Map<String, double>? paramUpdates;
        if (options.animationType == VideoAnimationType.parameterSweep) {
          paramUpdates = calculateParameterFrame(
            startParams: startParams,
            options: options,
            frameIndex: i,
            totalFrames: totalFrames,
          );
        }

        // Update the fractal
        updateView(view, paramUpdates);

        // Wait for render
        await Future.delayed(const Duration(milliseconds: 16));
        token.throwIfCancelled();

        // Capture frame
        final frameBytes = await captureFrame();
        token.throwIfCancelled();
        capturedFrames.add(frameBytes);

        // Report progress
        final progress = (i + 1) / totalFrames;
        onProgress?.call(progress, 'Rendering frame ${i + 1} of $totalFrames');
      }

      final bytes = await worker.run(
        () => _encodeVideoFrames(
          capturedFrames,
          encodingPlan.effectiveFormat,
        ),
        token: token,
      );
      token.throwIfCancelled();

      // Save to file
      final dir = await getTemporaryDirectory();
      token.throwIfCancelled();
      final filename = generateFilename(effectiveOptions);
      final outputPath = '${dir.path}/$filename';
      final outputFile = File(outputPath);
      try {
        await outputFile.writeAsBytes(bytes);
        token.throwIfCancelled();

        final size = await outputFile.length();
        token.throwIfCancelled();

        return VideoExportResult(
          file: outputFile,
          filePath: outputFile.path,
          frameCount: capturedFrames.length,
          duration: options.duration,
          fileSizeBytes: size,
          resolution: options.resolution,
          format: encodingPlan.effectiveFormat,
        );
      } on ExportCancelledException {
        if (await outputFile.exists()) await outputFile.delete();
        rethrow;
      }
    });
  }
}

Uint8List _encodeVideoFrames(
  List<Uint8List> capturedFrames,
  VideoExportFormat effectiveFormat,
) {
  if (capturedFrames.isEmpty) {
    throw StateError('Cannot encode video export without frames');
  }
  final decodedFrames = <img.Image>[];
  for (var i = 0; i < capturedFrames.length; i++) {
    final decoded = img.decodePng(capturedFrames[i]);
    if (decoded == null) throw StateError('Failed to decode frame $i');
    decodedFrames.add(decoded);
  }

  switch (effectiveFormat) {
    case VideoExportFormat.gif:
      final firstFrame = decodedFrames.first;
      for (var i = 1; i < decodedFrames.length; i++) {
        firstFrame.addFrame(decodedFrames[i]);
      }
      return Uint8List.fromList(img.encodeGif(firstFrame));
    case VideoExportFormat.mp4:
      throw UnsupportedError('MP4 encoding is not available');
  }
}
