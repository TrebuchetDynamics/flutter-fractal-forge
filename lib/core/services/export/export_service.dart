import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:file_selector/file_selector.dart' as file_selector;
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_fractals/core/models/export_options.dart';
import 'package:flutter_fractals/core/services/export/download/export_download.dart';
import 'package:flutter_fractals/core/services/export/export_worker.dart';
import 'package:flutter_fractals/core/services/export/export_image_resampler.dart';
import 'package:flutter_fractals/core/services/export/export_coordinator.dart';
import 'package:flutter_fractals/core/services/export/share_service.dart';
import 'package:flutter_fractals/shared/utils/byte_format.dart';
import 'package:flutter_fractals/shared/utils/slugify.dart';

Uint8List _resizeExportPng((Uint8List, int, int, String?) input) {
  final (bytes, width, height, quoteText) = input;
  return const ExportService().resizePngToTargetDimensions(
    bytes,
    width: width,
    height: height,
    quoteText: quoteText,
  );
}

Uint8List _styleWallpaperPng((Uint8List, String) input) {
  final (bytes, style) = input;
  return const ExportService().applyWallpaperStyle(bytes, style: style);
}

/// Replayable filename contract for exported files.
///
/// Both caller-supplied prefix and fractal type become path-safe filename
/// segments. Empty or fully-unsafe prefixes fall back to `fractal` so the
/// generated filename is never hidden, absolute, or parent-relative.
class ExportFilenameParts {
  final String prefix;
  final ExportFormat format;
  final String? fractalType;
  final int timestampMillis;

  const ExportFilenameParts({
    required this.prefix,
    required this.format,
    required this.timestampMillis,
    this.fractalType,
  });

  String get safePrefix =>
      slugify(prefix, allowHyphen: true, emptyFallback: 'fractal')!;

  String? get safeFractalType {
    final value = fractalType;
    if (value == null) return null;
    return slugify(value, allowHyphen: true, emptyFallback: null);
  }

  String get filename {
    final type = safeFractalType;
    final typePart = type == null ? '' : '_$type';
    return '$safePrefix${typePart}_$timestampMillis.${format.extension}';
  }
}

enum _WallpaperOverlayEdge { top, bottom }

/// Replayable vertical gradient used by wallpaper legibility overlays.
///
/// A one-row overlay should still apply full edge strength. For taller overlays,
/// the outer edge reaches [strength] and the inner edge fades to transparent.
final class _WallpaperOverlayGradient {
  final int imageHeight;
  final double coverage;
  final double strength;
  final _WallpaperOverlayEdge edge;

  const _WallpaperOverlayGradient({
    required this.imageHeight,
    required this.coverage,
    required this.strength,
    required this.edge,
  }) : assert(imageHeight > 0, 'imageHeight must be positive');

  int get overlayHeight =>
      (imageHeight * coverage).round().clamp(1, imageHeight).toInt();

  int get startY =>
      edge == _WallpaperOverlayEdge.top ? 0 : imageHeight - overlayHeight;

  int get endYExclusive =>
      edge == _WallpaperOverlayEdge.top ? overlayHeight : imageHeight;

  int alphaForY(int y) {
    final localY = y - startY;
    final edgeWeight = _edgeWeight(localY);
    return (255 * strength * edgeWeight).round().clamp(0, 255).toInt();
  }

  double _edgeWeight(int localY) {
    if (overlayHeight <= 1) return 1.0;

    final progress = (localY / (overlayHeight - 1)).clamp(0.0, 1.0);
    return switch (edge) {
      _WallpaperOverlayEdge.top => 1.0 - progress,
      _WallpaperOverlayEdge.bottom => progress,
    };
  }
}

/// Pure center-crop geometry for matching a capture to an export aspect ratio.
///
/// The export capture is taken at the screen aspect ratio. Scaling it straight
/// to a preset of a different aspect would stretch the fractal, so the capture
/// is first cropped to the largest centered rectangle that matches the target
/// aspect. Keeping this geometry pure makes the no-distortion contract testable
/// without decoding real images.
final class ExportAspectCrop {
  final int x;
  final int y;
  final int width;
  final int height;

  const ExportAspectCrop({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  });

  factory ExportAspectCrop.center({
    required int sourceWidth,
    required int sourceHeight,
    required int targetWidth,
    required int targetHeight,
  }) {
    assert(sourceWidth > 0 && sourceHeight > 0, 'source must be positive');
    assert(targetWidth > 0 && targetHeight > 0, 'target must be positive');

    final sourceAspect = sourceWidth / sourceHeight;
    final targetAspect = targetWidth / targetHeight;

    int cropW;
    int cropH;
    if (sourceAspect > targetAspect) {
      // Source is wider than the target: keep full height, trim the sides.
      cropH = sourceHeight;
      cropW = (sourceHeight * targetAspect).round();
    } else {
      // Source is taller than the target: keep full width, trim top/bottom.
      cropW = sourceWidth;
      cropH = (sourceWidth / targetAspect).round();
    }
    cropW = cropW.clamp(1, sourceWidth);
    cropH = cropH.clamp(1, sourceHeight);

    final x = ((sourceWidth - cropW) / 2).round().clamp(0, sourceWidth - cropW);
    final y =
        ((sourceHeight - cropH) / 2).round().clamp(0, sourceHeight - cropH);

    return ExportAspectCrop(x: x, y: y, width: cropW, height: cropH);
  }
}

class ExportSizePolicy {
  static const int maxPixelCount = ExportDimensionPolicy.maxPixelCount;

  /// Guard against accidentally routing huge byte payloads through file IO or
  /// Android MethodChannels. PNG/JPG exports that exceed this should be reduced
  /// before save/share instead of failing late in platform code.
  static const int maxEncodedImageBytes = 64 * 1024 * 1024;

  const ExportSizePolicy._();

  static void validateTargetDimensions(int width, int height) {
    if (width <= 0 || height <= 0) {
      throw StateError('Export dimensions must be positive.');
    }
    final pixels = width * height;
    if (pixels > maxPixelCount) {
      throw StateError(
        'Export is too large: $width×$height exceeds '
        '$maxPixelCount pixels.',
      );
    }
  }

  static void validateEncodedByteLength(int byteLength) {
    if (byteLength < 0) {
      throw StateError('Export byte length must be non-negative.');
    }
    if (byteLength > maxEncodedImageBytes) {
      throw StateError(
        'Export file is too large: $byteLength bytes exceeds '
        '$maxEncodedImageBytes bytes.',
      );
    }
  }

  /// Rejects export filenames that could escape the export directory.
  ///
  /// Export filenames are expected to be plain basenames produced by
  /// [ExportService.generateFilename] / the slug helpers. A name containing a
  /// path separator (`/`, `\`), a NUL byte, or that is `.`/`..` could traverse
  /// out of the app export dir when joined as `${dir}/${filename}`, so the file
  /// boundary rejects it. A literal `..` inside a longer segment (e.g.
  /// `my..name`) is harmless and allowed.
  static void validateExportFilename(String filename) {
    if (filename.isEmpty || filename == '.' || filename == '..') {
      throw StateError('Invalid export filename: "$filename".');
    }
    if (filename.contains('/') ||
        filename.contains(r'\') ||
        filename.contains('\u0000')) {
      throw StateError(
        'Export filename must be a plain basename (no path separators): '
        '"$filename".',
      );
    }
  }
}

Future<void> _shareFileWithPlatform(File file, {String? text}) {
  return const AppShareService().shareFile(file, text: text);
}

typedef DirectoryPickerCallback = Future<String?> Function({
  String? initialDirectory,
  String? confirmButtonText,
});

/// Filesystem operations used by the native export commit boundary.
abstract interface class ExportFileOperations {
  Future<File> createStage(File destination);
  Future<void> writeStage(File stage, Uint8List bytes);
  Future<File> commitStage(File stage, File destination);
  Future<void> removeStage(File stage);
}

class IoExportFileOperations implements ExportFileOperations {
  static int _nextStageId = 0;

  const IoExportFileOperations();

  @override
  Future<File> createStage(File destination) async {
    for (var attempt = 0; attempt < 100; attempt++) {
      final stage = File(
          '${destination.parent.path}/.fractal-export-stage-$pid-${_nextStageId++}');
      // A caller may choose a stage-like filename, including on a
      // case-insensitive filesystem. Never reserve the completed path itself.
      if (stage.path.toLowerCase() == destination.path.toLowerCase()) continue;
      try {
        await stage.create(exclusive: true);
        return stage;
      } on FileSystemException {
        if (attempt == 99 ||
            await FileSystemEntity.type(stage.path, followLinks: false) ==
                FileSystemEntityType.notFound) {
          rethrow;
        }
      }
    }
    throw StateError('Unable to create a unique export stage.');
  }

  @override
  Future<void> writeStage(File stage, Uint8List bytes) async {
    await stage.writeAsBytes(bytes, flush: true);
  }

  @override
  Future<File> commitStage(File stage, File destination) {
    // Dart's Windows rename can unlink a directory symlink before moving the
    // stage. Only regular-file replacement is supported by this boundary.
    final type =
        FileSystemEntity.typeSync(destination.path, followLinks: false);
    if (type != FileSystemEntityType.file &&
        type != FileSystemEntityType.notFound) {
      throw FileSystemException(
          'Unsupported export destination type', destination.path);
    }
    // Same-directory POSIX rename / Windows MoveFileExW(REPLACE_EXISTING).
    // Do not add a delete-and-retry or copy fallback if this operation fails.
    return stage.rename(destination.path);
  }

  @override
  Future<void> removeStage(File stage) async {
    if (await stage.exists()) await stage.delete();
  }
}

Future<String?> _pickDirectoryWithPlatform({
  String? initialDirectory,
  String? confirmButtonText,
}) {
  return file_selector.getDirectoryPath(
    initialDirectory: initialDirectory,
    confirmButtonText: confirmButtonText,
  );
}

class ExportService {
  static const MethodChannel _mediaStoreChannel =
      MethodChannel('fractalforge/media_store');

  static const String _linuxExportDirectoryPreferenceKey =
      'linux_export_directory';

  final ShareFileCallback shareFileAdapter;
  final DirectoryPickerCallback directoryPicker;
  final ExportWorker worker;
  final ExportFileOperations fileOperations;
  final ExportCoordinator? _coordinatorOverride;
  final Future<Uint8List> Function(double)? _capture;
  final Future<Uint8List> Function(int, int, bool)? _rasterize;

  const ExportService({
    ShareFileCallback shareFile = _shareFileWithPlatform,
    DirectoryPickerCallback pickDirectory = _pickDirectoryWithPlatform,
    this.worker = const IsolateExportWorker(),
    this.fileOperations = const IoExportFileOperations(),
    ExportCoordinator? coordinator,
    Future<Uint8List> Function(double pixelRatio)? capture,
    Future<Uint8List> Function(int width, int height, bool transparent)?
        rasterize,
  })  : shareFileAdapter = shareFile,
        directoryPicker = pickDirectory,
        _capture = capture,
        _rasterize = rasterize,
        _coordinatorOverride = coordinator;

  /// Reuse the normal processing/commit pipeline with an owned frozen capture.
  ExportService withCapture(Future<Uint8List> Function(double) capture) =>
      ExportService(
          shareFile: shareFileAdapter,
          pickDirectory: directoryPicker,
          worker: worker,
          fileOperations: fileOperations,
          coordinator: coordinator,
          capture: capture);

  /// Rerasterizes a frozen discrete field at the final dimensions, before the
  /// existing encoding/metadata/save pipeline. No screenshot resize is needed.
  ExportService withRasterizer(
          Future<Uint8List> Function(int, int, bool) rasterize) =>
      ExportService(
          shareFile: shareFileAdapter,
          pickDirectory: directoryPicker,
          worker: worker,
          fileOperations: fileOperations,
          coordinator: coordinator,
          rasterize: rasterize);

  ExportCoordinator get _coordinator =>
      _coordinatorOverride ?? ExportCoordinator.shared;

  /// Shared ownership/cancellation surface used by viewer-specific exports.
  ExportCoordinator get coordinator => _coordinator;

  bool cancelActiveExport() => _coordinator.cancelActive();

  /// Returns the actual format we can encode today.
  ///
  /// Legacy/deep-linked WebP options are normalized to PNG. WebP is not shown
  /// in current UI because this pipeline cannot encode it truthfully.
  ExportFormat resolveEffectiveFormat(ExportFormat requested) {
    if (requested == ExportFormat.webp) {
      return ExportFormat.png;
    }
    return requested;
  }

  /// Applies wallpaper styling off the UI isolate with export cancellation.
  Future<Uint8List> applyWallpaperStyleInWorker(
    Uint8List pngBytes, {
    required String style,
    required ExportCancellationToken cancellationToken,
  }) {
    return worker.runWithInput(
      _styleWallpaperPng,
      (pngBytes, style),
      token: cancellationToken,
    );
  }

  /// Apply simple legibility overlays for wallpaper usage.
  ///
  /// This keeps the fractal intact while slightly darkening common UI areas.
  Uint8List applyWallpaperStyle(Uint8List pngBytes, {required String style}) {
    try {
      final decoded = img.decodePng(pngBytes);
      if (decoded == null) return pngBytes;

      // style: plain|homeOptimized|lockOptimized
      switch (style) {
        case 'homeOptimized':
          return Uint8List.fromList(
              img.encodePng(_applyBottomGradient(decoded, strength: 0.28)));
        case 'lockOptimized':
          var out = _applyTopGradient(decoded, strength: 0.30);
          out = _applyBottomGradient(out, strength: 0.18);
          return Uint8List.fromList(img.encodePng(out));
        default:
          return pngBytes;
      }
    } catch (_) {
      // If any processing fails, return original bytes.
      return pngBytes;
    }
  }

  img.Image _applyTopGradient(img.Image src, {required double strength}) {
    return _applyVerticalGradient(
      src,
      gradient: _WallpaperOverlayGradient(
        imageHeight: src.height,
        coverage: 0.22,
        strength: strength,
        edge: _WallpaperOverlayEdge.top,
      ),
    );
  }

  img.Image _applyBottomGradient(img.Image src, {required double strength}) {
    return _applyVerticalGradient(
      src,
      gradient: _WallpaperOverlayGradient(
        imageHeight: src.height,
        coverage: 0.28,
        strength: strength,
        edge: _WallpaperOverlayEdge.bottom,
      ),
    );
  }

  img.Image _applyVerticalGradient(
    img.Image src, {
    required _WallpaperOverlayGradient gradient,
  }) {
    final out = img.Image.from(src);

    for (int y = gradient.startY; y < gradient.endYExclusive; y++) {
      final alpha = gradient.alphaForY(y);
      if (alpha == 0) continue;

      for (int x = 0; x < out.width; x++) {
        final p = out.getPixel(x, y);
        // Alpha-blend black over pixel (new image package API).
        final r = _darkenChannel(p.r.toInt(), alpha);
        final g = _darkenChannel(p.g.toInt(), alpha);
        final b = _darkenChannel(p.b.toInt(), alpha);
        out.setPixelRgba(x, y, r, g, b, p.a.toInt());
      }
    }

    return out;
  }

  int _darkenChannel(int value, int alpha) {
    return (value * (255 - alpha) / 255).round();
  }

  Future<String?> getPreferredExportDirectoryPath() async {
    if (kIsWeb || !Platform.isLinux) return null;
    final prefs = await SharedPreferences.getInstance();
    final path = prefs.getString(_linuxExportDirectoryPreferenceKey)?.trim();
    return path == null || path.isEmpty ? null : path;
  }

  Future<void> setPreferredExportDirectory(Directory directory) async {
    if (kIsWeb || !Platform.isLinux) return;
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_linuxExportDirectoryPreferenceKey, directory.path);
  }

  Future<bool> chooseLinuxExportDirectory() async {
    if (kIsWeb || !Platform.isLinux) return true;
    if (await getPreferredExportDirectoryPath() != null) return true;
    final initial = (await getExportDirectory()).path;
    final selected = await directoryPicker(
      initialDirectory: initial,
      confirmButtonText: 'Save Here',
    );
    if (selected == null || selected.trim().isEmpty) return false;
    await setPreferredExportDirectory(Directory(selected));
    return true;
  }

  Future<Directory> getExportDirectory() async {
    if (!kIsWeb && Platform.isAndroid) {
      // Avoid runtime storage permission prompts. Use app-scoped external
      // pictures dir when available; otherwise fall back to app documents.
      final dirs = await getExternalStorageDirectories(
        type: StorageDirectory.pictures,
      );
      final baseDir = dirs?.isNotEmpty == true ? dirs!.first : null;
      if (baseDir != null) {
        final exportDir = Directory('${baseDir.path}/FlutterFractals');
        if (!await exportDir.exists()) {
          await exportDir.create(recursive: true);
        }
        return exportDir;
      }
    }
    final preferredLinuxDir = await getPreferredExportDirectoryPath();
    if (preferredLinuxDir != null) {
      final dir = Directory(preferredLinuxDir);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return dir;
    }
    final dir = await getApplicationDocumentsDirectory();
    final exportDir = Directory('${dir.path}/exports');
    if (!await exportDir.exists()) {
      await exportDir.create(recursive: true);
    }
    return exportDir;
  }

  Future<File> createExportFile({required String filename}) async {
    // Boundary guard: an exported file must stay inside the app export dir.
    // Callers pass sanitized basenames (generateFilename / slug helpers), but
    // validate here too so a future unsanitized filename cannot write or share
    // outside the export dir via a path separator or a `..` segment.
    ExportSizePolicy.validateExportFilename(filename);
    final dir = await getExportDirectory();
    return File('${dir.path}/$filename');
  }

  /// Capture the widget as raw RGBA bytes at the specified pixel ratio
  Future<Uint8List> capturePng(GlobalKey boundaryKey,
      {double pixelRatio = 2.0}) async {
    final capture = _capture;
    if (capture != null) return capture(pixelRatio);
    Object? lastError;

    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        RenderRepaintBoundary? boundary = boundaryKey.currentContext
            ?.findRenderObject() as RenderRepaintBoundary?;
        if (boundary == null) {
          throw StateError('Boundary not found');
        }

        // Wait for a completed paint without using Flutter's debug-only paint
        // dirtiness getter, which throws in release builds.
        await WidgetsBinding.instance.endOfFrame;
        boundary = boundaryKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
        if (boundary == null) {
          throw StateError('Boundary not found');
        }

        // The laid-out boundary can differ from the screen metrics supplied
        // when the export was requested (for example after a window resize).
        final size = boundary.size;
        final captureRatio = ExportDimensionPolicy.capCaptureRatio(
          size.width,
          size.height,
          pixelRatio,
        );
        final image = await boundary.toImage(pixelRatio: captureRatio);
        try {
          final byteData =
              await image.toByteData(format: ui.ImageByteFormat.png);
          if (byteData == null) {
            throw StateError('Failed to encode PNG');
          }
          return byteData.buffer.asUint8List();
        } finally {
          image.dispose();
        }
      } catch (error) {
        lastError = error;
        if (attempt == 2) {
          rethrow;
        }
        await WidgetsBinding.instance.endOfFrame;
      }
    }

    throw StateError('Failed to capture PNG: $lastError');
  }

  /// Resizes fallback captures off the UI isolate with export cancellation.
  Future<Uint8List> resizePngInWorker(
    Uint8List pngBytes, {
    required int width,
    required int height,
    String? quoteText,
    ExportCancellationToken? cancellationToken,
  }) {
    ExportSizePolicy.validateTargetDimensions(width, height);
    return worker.runWithInput(
      _resizeExportPng,
      (pngBytes, width, height, quoteText),
      token: cancellationToken,
    );
  }

  Uint8List resizePngToTargetDimensions(
    Uint8List pngBytes, {
    required int width,
    required int height,
    String? quoteText,
  }) {
    ExportSizePolicy.validateTargetDimensions(width, height);
    final decodedImage = img.decodePng(pngBytes);
    if (decodedImage == null) {
      throw StateError('Failed to decode captured image');
    }

    img.Image processedImage;
    if (decodedImage.width != width || decodedImage.height != height) {
      final crop = ExportAspectCrop.center(
        sourceWidth: decodedImage.width,
        sourceHeight: decodedImage.height,
        targetWidth: width,
        targetHeight: height,
      );
      final cropped = (crop.width == decodedImage.width &&
              crop.height == decodedImage.height)
          ? decodedImage
          : img.copyCrop(
              decodedImage,
              x: crop.x,
              y: crop.y,
              width: crop.width,
              height: crop.height,
            );
      processedImage = (cropped.width == width && cropped.height == height)
          ? cropped
          : resizeExportImage(
              cropped,
              width: width,
              height: height,
            );
    } else {
      processedImage = decodedImage;
    }

    final overlayText = quoteText?.trim();
    if (overlayText != null && overlayText.isNotEmpty) {
      processedImage = applyInvertedTextOverlay(processedImage, overlayText);
    }

    final encoded = Uint8List.fromList(img.encodePng(processedImage, level: 6));
    ExportSizePolicy.validateEncodedByteLength(encoded.lengthInBytes);
    return encoded;
  }

  /// Capture with advanced options (format, resolution, metadata)
  Future<Uint8List> captureWithOptions(
    GlobalKey boundaryKey, {
    required ExportOptions options,
    required double screenWidth,
    required double screenHeight,
    double? physicalScreenWidth,
    double? physicalScreenHeight,
    void Function(double progress)? onProgress,
    ExportCancellationToken? cancellationToken,
  }) async {
    cancellationToken?.throwIfCancelled();
    onProgress?.call(0.1);

    final targetDims = options.getTargetDimensions(
      screenWidth,
      screenHeight,
      physicalScreenWidth: physicalScreenWidth,
      physicalScreenHeight: physicalScreenHeight,
    );
    ExportSizePolicy.validateTargetDimensions(targetDims.$1, targetDims.$2);

    // Calculate pixel ratio for target resolution
    final pixelRatio = options.calculatePixelRatio(
      screenWidth,
      screenHeight,
      physicalScreenWidth: physicalScreenWidth,
      physicalScreenHeight: physicalScreenHeight,
    );

    // Capture raw PNG from Flutter
    final rawPng = _rasterize == null
        ? await capturePng(boundaryKey, pixelRatio: pixelRatio)
        : await _rasterize!(
            targetDims.$1, targetDims.$2, options.transparentBackground);
    ExportSizePolicy.validateEncodedByteLength(rawPng.lengthInBytes);
    onProgress?.call(0.4);

    final encoded = await worker.run(
      () => const ExportService()._processCapturedPng(
        rawPng,
        options: options,
        targetWidth: targetDims.$1,
        targetHeight: targetDims.$2,
      ),
      token: cancellationToken,
    );
    cancellationToken?.throwIfCancelled();
    onProgress?.call(1.0);
    return encoded;
  }

  Uint8List _processCapturedPng(
    Uint8List rawPng, {
    required ExportOptions options,
    required int targetWidth,
    required int targetHeight,
  }) {
    // Decode the PNG for processing.
    final decodedImage = img.decodePng(rawPng);
    if (decodedImage == null) {
      throw StateError('Failed to decode captured image');
    }

    // Resize if needed for target resolution.
    img.Image processedImage;
    final targetW = targetWidth;
    final targetH = targetHeight;

    if (decodedImage.width != targetW || decodedImage.height != targetH) {
      // Center-crop to the target aspect ratio first, then scale to the exact
      // size. The capture is at the screen aspect, so resizing straight to a
      // preset of a different aspect (square Instagram, 16:9 Twitter, 9:16
      // story on a portrait phone) would stretch and distort the fractal.
      final crop = ExportAspectCrop.center(
        sourceWidth: decodedImage.width,
        sourceHeight: decodedImage.height,
        targetWidth: targetW,
        targetHeight: targetH,
      );
      final cropped = (crop.width == decodedImage.width &&
              crop.height == decodedImage.height)
          ? decodedImage
          : img.copyCrop(
              decodedImage,
              x: crop.x,
              y: crop.y,
              width: crop.width,
              height: crop.height,
            );
      processedImage = (cropped.width == targetW && cropped.height == targetH)
          ? cropped
          : resizeExportImage(
              cropped,
              width: targetW,
              height: targetH,
            );
    } else {
      processedImage = decodedImage;
    }

    final quoteText = options.quoteText?.trim();
    if (quoteText != null && quoteText.isNotEmpty) {
      processedImage = applyInvertedTextOverlay(processedImage, quoteText);
    }

    // Add watermark if requested
    if (options.addWatermark && options.watermarkText != null) {
      processedImage = _addWatermark(processedImage, options.watermarkText!);
    }

    // Embed metadata
    if (options.embedMetadata && options.metadata != null) {
      processedImage = _embedMetadata(processedImage, options.metadata!);
    }

    // Encode to target format
    final effectiveFormat = resolveEffectiveFormat(options.format);
    final encoded = _encodeToFormat(processedImage, options, effectiveFormat);
    ExportSizePolicy.validateEncodedByteLength(encoded.lengthInBytes);
    return Uint8List.fromList(encoded);
  }

  img.Image applyInvertedTextOverlay(img.Image image, String text) {
    final font = image.width >= 900
        ? img.arial48
        : image.width >= 480
            ? img.arial24
            : img.arial14;
    final maxWidth = (image.width * 0.84).round();
    final lines = _wrapText(text, font, maxWidth);
    if (lines.isEmpty) return image;

    final out = img.Image.from(image);
    final mask =
        img.Image(width: image.width, height: image.height, numChannels: 4);
    img.fill(mask, color: img.ColorRgba8(0, 0, 0, 0));

    final lineHeight = font.lineHeight;
    final totalHeight = lineHeight * lines.length;
    var y =
        ((image.height - totalHeight) / 2).round().clamp(0, image.height - 1);
    for (final line in lines) {
      final x = ((image.width - _textWidth(line, font)) / 2)
          .round()
          .clamp(0, image.width - 1);
      img.drawString(
        mask,
        line,
        font: font,
        x: x,
        y: y,
        color: img.ColorRgba8(255, 255, 255, 255),
      );
      y += lineHeight;
    }

    for (var y = 0; y < out.height; y++) {
      for (var x = 0; x < out.width; x++) {
        if (mask.getPixel(x, y).a == 0) continue;
        final p = out.getPixel(x, y);
        out.setPixelRgba(
          x,
          y,
          255 - p.r.toInt(),
          255 - p.g.toInt(),
          255 - p.b.toInt(),
          p.a.toInt(),
        );
      }
    }

    return out;
  }

  List<String> _wrapText(String text, img.BitmapFont font, int maxWidth) {
    final words = text.replaceAll(RegExp(r'\s+'), ' ').trim().split(' ');
    final lines = <String>[];
    var line = '';
    for (final word in words) {
      final next = line.isEmpty ? word : '$line $word';
      if (line.isNotEmpty && _textWidth(next, font) > maxWidth) {
        lines.add(line);
        line = word;
      } else {
        line = next;
      }
    }
    if (line.isNotEmpty) lines.add(line);
    return lines;
  }

  int _textWidth(String text, img.BitmapFont font) {
    var width = 0;
    for (final codeUnit in text.codeUnits) {
      width += font.characterXAdvance(String.fromCharCode(codeUnit));
    }
    return width;
  }

  img.Image _addWatermark(img.Image image, String text) {
    // Simple text watermark in bottom-right corner.
    //
    // NOTE: the x/y/padding math below sizes the layout to [fontSize], but
    // drawString renders with the fixed img.arial14 bitmap font (~14px). On
    // large/4K exports the watermark therefore looks small and sits further
    // from the corner than intended, since the offset over-estimates the real
    // text width. This is cosmetic; a proper fix needs a scalable font, which
    // the pure-Dart image package does not currently provide.
    final fontSize = (image.width / 40).round().clamp(12, 48);
    final padding = fontSize;

    final x = (image.width - (text.length * fontSize ~/ 2) - padding)
        .clamp(0, image.width - 1);
    final y = (image.height - fontSize - padding).clamp(0, image.height - 1);

    img.drawString(
      image,
      text,
      font: img.arial14,
      x: x,
      y: y,
      color: img.ColorRgba8(255, 255, 255, 128),
    );

    return image;
  }

  img.Image _embedMetadata(img.Image image, ExportMetadata metadata) {
    // The image package stores metadata in the image object
    // This will be preserved when encoding to formats that support it
    final exifData = metadata.toExifMap();

    // Add metadata as text chunks (supported in PNG)
    for (final entry in exifData.entries) {
      image.textData ??= {};
      image.textData![entry.key] = entry.value;
    }

    return image;
  }

  Uint8List _encodeToFormat(
    img.Image image,
    ExportOptions options,
    ExportFormat effectiveFormat,
  ) {
    switch (effectiveFormat) {
      case ExportFormat.png:
        return Uint8List.fromList(img.encodePng(image, level: 6));

      case ExportFormat.jpg:
        // JPG doesn't support transparency - always composite onto background
        // transparentBackground option is ignored for JPG (use black background)
        final rgbImage = _removeAlpha(image);
        // encodeJpg expects quality in [1, 100]. The UI slider stays within
        // that range, but ExportOptions can be constructed directly, so clamp
        // defensively at the encode boundary.
        final jpgQuality = options.quality.clamp(1, 100);
        return Uint8List.fromList(
          img.encodeJpg(rgbImage, quality: jpgQuality),
        );

      case ExportFormat.webp:
        // Guard rail: resolveEffectiveFormat currently maps WebP->PNG.
        return Uint8List.fromList(img.encodePng(image));
    }
  }

  img.Image _removeAlpha(img.Image image) {
    // Create a new RGB image (no alpha channel) for JPG export
    final result = img.Image(
      width: image.width,
      height: image.height,
      numChannels: 3,
    );

    // Fill with black (space around fractals is typically black/transparent)
    img.fill(result, color: img.ColorRgb8(0, 0, 0));

    // Composite the original image over the black background
    img.compositeImage(result, image);

    return result;
  }

  /// Generate a filename with timestamp and format extension
  String generateFilename({
    String prefix = 'fractal',
    required ExportFormat format,
    String? fractalType,
  }) {
    return ExportFilenameParts(
      prefix: prefix,
      format: format,
      fractalType: fractalType,
      timestampMillis: DateTime.now().millisecondsSinceEpoch,
    ).filename;
  }

  Future<File> saveBytes(Uint8List bytes, {required String filename}) =>
      saveBytesCancellable(bytes, filename: filename);

  Future<File> saveBytesCancellable(
    Uint8List bytes, {
    required String filename,
    ExportCancellationToken? cancellationToken,
  }) async =>
      (await saveBytesWithGalleryStatus(
        bytes,
        filename: filename,
        cancellationToken: cancellationToken,
      ))
          .file;

  /// Saves the app copy before attempting the optional Android gallery copy.
  Future<({File file, bool galleryCopyFailed})> saveBytesWithGalleryStatus(
    Uint8List bytes, {
    required String filename,
    ExportCancellationToken? cancellationToken,
  }) async {
    ExportSizePolicy.validateEncodedByteLength(bytes.lengthInBytes);
    final destination = await createExportFile(filename: filename);
    final committed = await commitBytesToFile(
      bytes,
      destination,
      cancellationToken: cancellationToken,
    );
    final galleryCopyFailed = await copyToGalleryFailed(bytes, filename);
    return (file: committed, galleryCopyFailed: galleryCopyFailed);
  }

  /// Stages bytes beside [destination] and publishes them with one rename.
  /// Cancellation is honored before commit and ignored after the commit point.
  Future<File> commitBytesToFile(
    Uint8List bytes,
    File destination, {
    ExportCancellationToken? cancellationToken,
    bool Function()? isCancelled,
  }) async {
    ExportSizePolicy.validateEncodedByteLength(bytes.lengthInBytes);
    ExportSizePolicy.validateExportFilename(
      destination.uri.pathSegments.last,
    );
    _throwIfExportCancelled(cancellationToken, isCancelled);

    File? stage;
    var committed = false;
    try {
      stage = await fileOperations.createStage(destination);
      if (stage.parent.absolute.path != destination.parent.absolute.path) {
        throw StateError('Export stage must share the destination directory.');
      }
      cancellationToken?.throwIfCancelled();
      await fileOperations.writeStage(stage, bytes);
      _throwIfExportCancelled(cancellationToken, isCancelled);
      final result = await fileOperations.commitStage(stage, destination);
      committed = true;
      return result;
    } finally {
      if (!committed && stage != null) {
        try {
          await fileOperations.removeStage(stage);
        } catch (_) {
          // Keep the original write/commit/cancellation failure visible.
        }
      }
    }
  }

  void _throwIfExportCancelled(
    ExportCancellationToken? cancellationToken,
    bool Function()? isCancelled,
  ) {
    cancellationToken?.throwIfCancelled();
    if (isCancelled?.call() ?? false) {
      throw const ExportCancelledException();
    }
  }

  Future<ExportResult> saveExportBytes(
    Uint8List bytes, {
    required String filename,
    required ExportFormat format,
    required int width,
    required int height,
  }) =>
      saveExportBytesCancellable(
        bytes,
        filename: filename,
        format: format,
        width: width,
        height: height,
      );

  Future<ExportResult> saveExportBytesCancellable(
    Uint8List bytes, {
    required String filename,
    required ExportFormat format,
    required int width,
    required int height,
    ExportCancellationToken? cancellationToken,
  }) async {
    ExportSizePolicy.validateEncodedByteLength(bytes.lengthInBytes);
    if (kIsWeb) {
      return ExportResult(
        file: null,
        bytes: bytes,
        filename: filename,
        format: format,
        width: width,
        height: height,
        fileSize: bytes.length,
      );
    }

    final saved = await saveBytesWithGalleryStatus(
      bytes,
      filename: filename,
      cancellationToken: cancellationToken,
    );
    return ExportResult(
      file: saved.file,
      galleryCopyFailed: saved.galleryCopyFailed,
      filename: filename,
      format: format,
      width: width,
      height: height,
      fileSize: bytes.length,
    );
  }

  Future<void> saveExportResult(ExportResult result) async {
    if (result.file != null) return;
    final bytes = result.bytes;
    if (bytes == null) throw StateError('No export bytes available.');
    downloadExportBytes(
      bytes,
      filename: result.filename,
      mimeType: result.format.mimeType,
    );
  }

  Future<void> shareFile(File file, {String? text}) async {
    await shareFileAdapter(file, text: text);
  }

  Future<void> shareExportResult(ExportResult result, {String? text}) async {
    final file = result.file;
    if (file != null) {
      await shareFile(file, text: text);
      return;
    }
    final bytes = result.bytes;
    if (bytes == null) throw StateError('No export bytes available.');
    await const AppShareService().shareBytes(
      bytes,
      filename: result.filename,
      mimeType: result.format.mimeType,
      text: text,
    );
  }

  bool _isImageFilename(String filename) {
    final lower = filename.toLowerCase();
    return lower.endsWith('.png') ||
        lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.gif') ||
        lower.endsWith('.webp');
  }

  String _mimeTypeForFilename(String filename) {
    final lower = filename.toLowerCase();
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) {
      return 'image/jpeg';
    }
    if (lower.endsWith('.webp')) {
      return 'image/webp';
    }
    if (lower.endsWith('.gif')) {
      return 'image/gif';
    }
    return 'image/png';
  }

  @visibleForTesting
  bool get isAndroid => Platform.isAndroid;

  /// Copies a committed image to the Android gallery and reports copy failure.
  /// Returns false when no gallery copy is applicable.
  Future<bool> copyToGalleryFailed(Uint8List bytes, String filename) async {
    if (kIsWeb || !isAndroid || !_isImageFilename(filename)) return false;

    try {
      final reference = await _mediaStoreChannel.invokeMethod<String>(
        'saveImage',
        {
          'bytes': bytes,
          'filename': filename,
          'mimeType': _mimeTypeForFilename(filename),
        },
      );
      return reference == null || reference.isEmpty;
    } catch (_) {
      // The app copy has already been committed and remains usable.
      return true;
    }
  }

  /// Export with full options and sharing
  Future<ExportResult> exportWithOptions(
    GlobalKey boundaryKey, {
    required ExportOptions options,
    required double screenWidth,
    required double screenHeight,
    double? physicalScreenWidth,
    double? physicalScreenHeight,
    required String fractalType,
    required Map<String, Object> parameters,
    void Function(double progress)? onProgress,
  }) async {
    return _coordinator.run(ExportKind.image, (token) async {
      // Create metadata if embedding is enabled
      final metadata = options.embedMetadata
          ? ExportMetadata(
              fractalType: fractalType,
              parameters: parameters,
              createdAt: DateTime.now(),
            )
          : null;

      final effectiveFormat = resolveEffectiveFormat(options.format);

      final finalOptions = options.copyWith(
        metadata: metadata,
        format: effectiveFormat,
      );

      // Capture and process the image
      final bytes = await captureWithOptions(
        boundaryKey,
        options: finalOptions,
        screenWidth: screenWidth,
        screenHeight: screenHeight,
        physicalScreenWidth: physicalScreenWidth,
        physicalScreenHeight: physicalScreenHeight,
        onProgress: onProgress,
        cancellationToken: token,
      );

      // Generate filename and save
      final filename = generateFilename(
        format: effectiveFormat,
        fractalType: fractalType,
      );

      final targetDims = finalOptions.getTargetDimensions(
        screenWidth,
        screenHeight,
        physicalScreenWidth: physicalScreenWidth,
        physicalScreenHeight: physicalScreenHeight,
      );

      token.throwIfCancelled();
      return saveExportBytesCancellable(
        bytes,
        filename: filename,
        format: effectiveFormat,
        width: targetDims.$1,
        height: targetDims.$2,
        cancellationToken: token,
      );
    });
  }
}

/// Result of an export operation
class ExportResult {
  final File? file;
  final Uint8List? bytes;
  final String filename;
  final ExportFormat format;
  final int width;
  final int height;
  final int fileSize;
  final bool galleryCopyFailed;

  const ExportResult({
    required this.file,
    this.bytes,
    String? filename,
    required this.format,
    required this.width,
    required this.height,
    required this.fileSize,
    this.galleryCopyFailed = false,
  }) : filename = filename ?? '';

  String get formattedSize => formatByteSize(fileSize);

  String get resolution => '$width×$height';
}
