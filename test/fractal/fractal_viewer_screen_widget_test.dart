import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_fractals/core/models/export_options.dart';
import 'package:flutter_fractals/core/models/fractal_view_state.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/core/modules/fractal_module.dart';
import 'package:flutter_fractals/core/services/export/export_coordinator.dart';
import 'package:flutter_fractals/core/services/export/export_service.dart';
import 'package:flutter_fractals/core/services/export/export_worker.dart';
import 'package:flutter_fractals/core/services/export/wallpaper_service.dart';
import 'package:flutter_fractals/core/services/platform/accessibility_service.dart';
import 'package:flutter_fractals/core/services/platform/deep_link_service.dart';
import 'package:flutter_fractals/core/theme/app_theme.dart';
import 'package:flutter_fractals/features/viewer/chrome/fractal_view_controls.dart';
import 'package:flutter_fractals/features/renderer/widgets/renderer/fractal_renderer.dart';
import 'package:flutter_fractals/features/catalog/data/catalog_family.dart';
import 'package:flutter_fractals/features/catalog/data/catalog_repository.dart';
import 'package:flutter_fractals/core/services/storage/history_store.dart';
import 'package:flutter_fractals/core/services/storage/preset_store.dart';
import 'package:flutter_fractals/core/services/storage/renderer_settings_service.dart';
import 'package:flutter_fractals/core/services/storage/viewer_session_store.dart';
import 'package:flutter_fractals/features/history/history_provider.dart';
import 'package:flutter_fractals/features/home/home_screen.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/features/viewer/export/viewer_export_overlay.dart';
import 'package:flutter_fractals/features/viewer/fractal_viewer_screen.dart';
import 'package:flutter_fractals/features/viewer/rendering/cpu_fallback_pane.dart';
import 'package:flutter_fractals/features/viewer/chrome/fractal_controls_hud.dart';
import 'package:flutter_fractals/features/auto_explore/auto_explore_service.dart';
import 'package:flutter_fractals/features/looper/looper_sheet.dart';
import 'package:flutter_fractals/features/export/batch_export_dialog.dart';
import 'package:flutter_fractals/features/export/export_options_sheet.dart';
import 'package:flutter_fractals/features/export/video_export_sheet.dart';
import 'package:flutter_fractals/features/looper/looper_controller.dart';
import 'package:flutter_fractals/l10n/app_localizations.dart';
import 'package:flutter_fractals/shared/widgets/app_tool_button.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vector_math/vector_math_64.dart' show Vector2, Vector3;

import '../helpers/viewer_test_app.dart';

Uint8List _cameraBytes(FractalViewState view) {
  final bytes = ByteData(48);
  final values = [
    view.pan.x,
    view.pan.y,
    view.zoom,
    view.rotation.x,
    view.rotation.y,
    view.rotation.z
  ];
  for (var i = 0; i < values.length; i++) {
    bytes.setFloat64(i * 8, values[i]);
  }
  return bytes.buffer.asUint8List();
}

class _CountingSessionPreferences implements SharedPreferences {
  _CountingSessionPreferences(this._preferences);

  final SharedPreferences _preferences;
  int sessionWrites = 0;

  @override
  String? getString(String key) => _preferences.getString(key);

  @override
  Future<bool> setString(String key, String value) {
    if (key == ViewerSessionStore.preferencesKey) sessionWrites++;
    return _preferences.setString(key, value);
  }

  @override
  bool? getBool(String key) => _preferences.getBool(key);

  @override
  Future<bool> setBool(String key, bool value) =>
      _preferences.setBool(key, value);

  @override
  Future<bool> remove(String key) => _preferences.remove(key);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _LooperExportService extends ExportService {
  _LooperExportService({
    this.pickerDelay = Duration.zero,
    this.pickerThrows = false,
    this.pickerResult = true,
    this.shareThrows = false,
    this.galleryCopyFailed = false,
    this.captureWidth = 2,
    this.captureHeight = 2,
    this.cameraController,
    this.onCapture,
  }) : super(
          coordinator: ExportCoordinator(),
          // Exercise the real encoder without racing a worker isolate against
          // the widget test's simulated clock.
          worker: _InlineTestExportWorker(),
        );

  final Duration pickerDelay;
  final bool pickerThrows;
  final bool pickerResult;
  final bool shareThrows;
  final bool galleryCopyFailed;
  final int captureWidth;
  final int captureHeight;
  final FractalController? cameraController;
  final VoidCallback? onCapture;
  final List<FractalViewState> capturedCameraViews = [];
  int saveCalls = 0;
  int pickerCalls = 0;
  Uint8List? savedBytes;
  String? sharedText;

  @override
  Future<bool> chooseLinuxExportDirectory() async {
    pickerCalls++;
    if (pickerDelay > Duration.zero) await Future<void>.delayed(pickerDelay);
    if (pickerThrows) throw StateError('picker unavailable');
    return pickerResult;
  }

  @override
  Future<Uint8List> capturePng(
    GlobalKey key, {
    double pixelRatio = 1.0,
  }) async {
    onCapture?.call();
    final camera = cameraController;
    final capturedView = camera?.view;
    if (capturedView != null) capturedCameraViews.add(capturedView);
    final image = camera == null
        ? img.Image(width: captureWidth, height: captureHeight)
        : img.Image(width: 16, height: 24);
    if (capturedView != null) {
      // A lossless binary camera fingerprint: six float64 values, 384 pixels.
      // This tests the real encoder, not production GPU pixel fidelity.
      final bytes = _cameraBytes(capturedView);
      for (var bit = 0; bit < bytes.length * 8; bit++) {
        final value = (bytes[bit ~/ 8] >> (bit % 8)) & 1;
        image.setPixelRgb(
            bit % 16, bit ~/ 16, value * 255, value * 255, value * 255);
      }
    }
    return Uint8List.fromList(img.encodePng(image));
  }

  @override
  Future<({File file, bool galleryCopyFailed})> saveBytesWithGalleryStatus(
    Uint8List bytes, {
    required String filename,
    ExportCancellationToken? cancellationToken,
  }) async {
    saveCalls++;
    savedBytes = bytes;
    return (file: File('/tmp/$filename'), galleryCopyFailed: galleryCopyFailed);
  }

  @override
  Future<void> shareFile(File file, {String? text}) async {
    sharedText = text;
    if (shareThrows) throw StateError('share unavailable');
  }
}

class _BlockingLooperPublicationExportService extends _LooperExportService {
  final Completer<void> shareStarted = Completer<void>();
  final Completer<void> releaseShare = Completer<void>();

  @override
  Future<void> shareFile(File file, {String? text}) async {
    await super.shareFile(file, text: text);
    shareStarted.complete();
    await releaseShare.future;
  }
}

class _InlineTestExportWorker implements ExportWorker {
  _InlineTestExportWorker({this.waitForCancel = false});

  final bool waitForCancel;
  ExportCancellationToken? token;

  @override
  Future<T> run<T>(
    ExportWorkerTask<T> task, {
    ExportCancellationToken? token,
    void Function()? onSpawned,
  }) async {
    this.token = token;
    if (waitForCancel && token != null) await token.whenCancelled;
    token?.throwIfCancelled();
    return await task();
  }
}

class _BlockingWallpaperExportService extends ExportService {
  _BlockingWallpaperExportService({super.worker})
      : super(coordinator: ExportCoordinator());

  int saveCalls = 0;

  @override
  Future<bool> chooseLinuxExportDirectory() async => true;

  @override
  Future<Uint8List> capturePng(
    GlobalKey key, {
    double pixelRatio = 1.0,
  }) async =>
      Uint8List.fromList(img.encodePng(img.Image(width: 2, height: 2)));

  @override
  Future<({File file, bool galleryCopyFailed})> saveBytesWithGalleryStatus(
    Uint8List bytes, {
    required String filename,
    ExportCancellationToken? cancellationToken,
  }) async {
    saveCalls++;
    return (file: File('/tmp/$filename'), galleryCopyFailed: false);
  }
}

class _BlockingWallpaperService extends WallpaperService {
  final Completer<void> publicationStarted = Completer<void>();
  final Completer<void> releasePublication = Completer<void>();

  @override
  Future<bool> setWallpaper(
    Uint8List pngBytes, {
    required WallpaperTarget target,
  }) async {
    publicationStarted.complete();
    await releasePublication.future;
    return true;
  }
}

class _BatchDirectoryExportService extends ExportService {
  final releaseDirectory = Completer<bool>();
  int pickerCalls = 0;

  @override
  Future<bool> chooseLinuxExportDirectory() {
    pickerCalls++;
    return releaseDirectory.future;
  }
}

class _ScreenSizeExportService extends ExportService {
  _ScreenSizeExportService({this.galleryCopyFailed = false});

  final bool galleryCopyFailed;
  int exportCalls = 0;
  int shareCalls = 0;
  ExportOptions? exportOptions;
  bool? transparentBackgroundAtCapture;
  ExportResult? savedResult;
  ExportResult? sharedResult;
  String? shareText;
  bool failShare = false;
  Completer<void>? saveGate;
  Completer<void>? shareGate;
  double? logicalWidth;
  double? logicalHeight;
  double? physicalScreenWidth;
  double? physicalScreenHeight;

  @override
  Future<bool> chooseLinuxExportDirectory() async => true;

  @override
  Future<ExportResult> exportWithOptions(
    GlobalKey boundaryKey, {
    required ExportOptions options,
    required double screenWidth,
    required double screenHeight,
    required String fractalType,
    required Map<String, Object> parameters,
    double? physicalScreenWidth,
    double? physicalScreenHeight,
    void Function(double progress)? onProgress,
  }) async {
    exportCalls++;
    exportOptions = options;
    transparentBackgroundAtCapture = boundaryKey.currentContext
        ?.read<FractalController>()
        .transparentBackground;
    logicalWidth = screenWidth;
    logicalHeight = screenHeight;
    this.physicalScreenWidth = physicalScreenWidth;
    this.physicalScreenHeight = physicalScreenHeight;
    return ExportResult(
      file: File('/tmp/screen.png'),
      filename: 'screen.png',
      format: ExportFormat.png,
      width: 1080,
      height: 1920,
      fileSize: 0,
      galleryCopyFailed: galleryCopyFailed,
    );
  }

  @override
  Future<void> saveExportResult(ExportResult result) async {
    savedResult = result;
    await saveGate?.future;
  }

  @override
  Future<void> shareExportResult(ExportResult result, {String? text}) async {
    shareCalls++;
    sharedResult = result;
    shareText = text;
    await shareGate?.future;
    if (failShare) throw StateError('share unavailable');
  }
}

class _CountingCaptureExportService extends ExportService {
  int pickerCalls = 0;
  int captures = 0;

  @override
  Future<bool> chooseLinuxExportDirectory() async {
    pickerCalls++;
    return false;
  }

  @override
  Future<Uint8List> capturePng(GlobalKey key, {double pixelRatio = 1.0}) async {
    captures++;
    throw StateError('Unexpected capture');
  }
}

class _FallbackScreenSizeExportService extends ExportService {
  double? capturedPixelRatio;
  (int, int)? resizedDimensions;

  @override
  Future<bool> chooseLinuxExportDirectory() async => true;

  @override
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
    throw StateError('force fallback');
  }

  @override
  Future<Uint8List> capturePng(
    GlobalKey key, {
    double pixelRatio = 1.0,
  }) async {
    capturedPixelRatio = pixelRatio;
    return Uint8List.fromList(<int>[1]);
  }

  @override
  Future<Uint8List> resizePngInWorker(
    Uint8List pngBytes, {
    required int width,
    required int height,
    String? quoteText,
    ExportCancellationToken? cancellationToken,
  }) async {
    cancellationToken?.throwIfCancelled();
    resizedDimensions = (width, height);
    return pngBytes;
  }

  @override
  Future<ExportResult> saveExportBytesCancellable(
    Uint8List bytes, {
    required String filename,
    required ExportFormat format,
    required int width,
    required int height,
    ExportCancellationToken? cancellationToken,
  }) async {
    return ExportResult(
      file: File('/tmp/$filename'),
      filename: filename,
      format: format,
      width: width,
      height: height,
      fileSize: bytes.length,
    );
  }
}

class _CommitBoundaryExportService extends _FallbackScreenSizeExportService {
  final bool forceFallback;
  ExportCancellationToken? saveToken;

  _CommitBoundaryExportService({required this.forceFallback});

  @override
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
    if (forceFallback) throw StateError('force fallback');
    coordinator.cancelActive();
    return ExportResult(
      file: File('${Directory.systemTemp.path}/committed.png'),
      filename: 'committed.png',
      format: ExportFormat.png,
      width: 1,
      height: 1,
      fileSize: 1,
    );
  }

  @override
  Future<ExportResult> saveExportBytesCancellable(
    Uint8List bytes, {
    required String filename,
    required ExportFormat format,
    required int width,
    required int height,
    ExportCancellationToken? cancellationToken,
  }) async {
    saveToken = cancellationToken;
    coordinator.cancelActive();
    cancellationToken?.throwIfCancelled();
    throw StateError('save must be cancelled before commit');
  }
}

class _CancelledExportService extends _FallbackScreenSizeExportService {
  int fallbackCaptures = 0;

  @override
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
    throw const ExportCancelledException();
  }

  @override
  Future<Uint8List> capturePng(
    GlobalKey key, {
    double pixelRatio = 1.0,
  }) async {
    fallbackCaptures++;
    return super.capturePng(key, pixelRatio: pixelRatio);
  }
}

class _BlockingExportService extends ExportService {
  _BlockingExportService() : _coordinator = ExportCoordinator();

  final ExportCoordinator _coordinator;

  @override
  ExportCoordinator get coordinator => _coordinator;

  @override
  bool cancelActiveExport() => _coordinator.cancelActive();

  @override
  Future<bool> chooseLinuxExportDirectory() async => true;

  @override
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
  }) {
    return coordinator.run(ExportKind.image, (token) async {
      await token.whenCancelled;
      token.throwIfCancelled();
      throw StateError('unreachable');
    });
  }
}

class _BlockingFallbackExportService extends ExportService {
  _BlockingFallbackExportService(this.coordinatorOverride)
      : super(coordinator: coordinatorOverride);

  final ExportCoordinator coordinatorOverride;
  final Completer<void> fallbackStarted = Completer<void>();
  final Completer<void> releaseFallbackCapture = Completer<void>();
  int resizeCalls = 0;
  int saveCalls = 0;

  @override
  Future<bool> chooseLinuxExportDirectory() async => true;

  @override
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
    throw StateError('ordinary primary failure');
  }

  @override
  Future<Uint8List> capturePng(
    GlobalKey key, {
    double pixelRatio = 1.0,
  }) async {
    fallbackStarted.complete();
    await releaseFallbackCapture.future;
    return Uint8List.fromList(<int>[1]);
  }

  @override
  Future<Uint8List> resizePngInWorker(
    Uint8List pngBytes, {
    required int width,
    required int height,
    String? quoteText,
    ExportCancellationToken? cancellationToken,
  }) async {
    cancellationToken?.throwIfCancelled();
    resizeCalls++;
    return pngBytes;
  }

  @override
  Future<ExportResult> saveExportBytesCancellable(
    Uint8List bytes, {
    required String filename,
    required ExportFormat format,
    required int width,
    required int height,
    ExportCancellationToken? cancellationToken,
  }) async {
    saveCalls++;
    return ExportResult(
      file: File('/tmp/$filename'),
      filename: filename,
      format: format,
      width: width,
      height: height,
      fileSize: bytes.length,
    );
  }
}

class _BlockingPublicationExportService extends ExportService {
  _BlockingPublicationExportService(this.coordinatorOverride)
      : super(coordinator: coordinatorOverride);

  final ExportCoordinator coordinatorOverride;
  final Completer<void> publicationStarted = Completer<void>();
  final Completer<void> releasePublication = Completer<void>();

  @override
  Future<bool> chooseLinuxExportDirectory() async => true;

  @override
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
    return ExportResult(
      file: null,
      bytes: Uint8List.fromList(<int>[1]),
      filename: 'publication.png',
      format: ExportFormat.png,
      width: 1,
      height: 1,
      fileSize: 1,
    );
  }

  @override
  Future<void> saveExportResult(ExportResult result) async {
    await _blockPublication();
  }

  @override
  Future<void> shareExportResult(ExportResult result, {String? text}) async {
    await _blockPublication();
  }

  Future<void> _blockPublication() async {
    if (!publicationStarted.isCompleted) publicationStarted.complete();
    await releasePublication.future;
  }
}

class _ControlledReplayController extends FractalController {
  _ControlledReplayController(ModuleRegistry registry) : super(registry);

  Completer<void>? gate;

  @override
  Future<bool> loadState({
    FractalModule? module,
    String? moduleId,
    required Map<String, Object> params,
    required FractalViewState view,
    bool transparentBackground = false,
    bool animateModule = false,
    void Function()? onCommitted,
    bool Function()? shouldCommit,
  }) async {
    final pending = gate;
    if (pending != null) await pending.future;
    return super.loadState(
      module: module,
      moduleId: moduleId,
      params: params,
      view: view,
      transparentBackground: transparentBackground,
      animateModule: animateModule,
      onCommitted: onCommitted,
      shouldCommit: shouldCommit,
    );
  }
}

class _TwoModuleExploreRegistry extends ModuleRegistry {
  _TwoModuleExploreRegistry(this._modules);

  final List<FractalModule> _modules;

  @override
  List<FractalModule> get modules => _modules;
}

class _ScriptedExploreController extends FractalController {
  _ScriptedExploreController(super.registry);

  FractalViewState? nextMotionView;

  @override
  void updateView(
    FractalViewState view, {
    bool adaptIterationsForZoom = false,
  }) {
    if (!adaptIterationsForZoom) return super.updateView(view);
    // Let the real service drive the clock, but hold each scripted view until
    // the test supplies another one on a later motion tick.
    if (nextMotionView case final next?) {
      nextMotionView = null;
      super.updateView(next, adaptIterationsForZoom: true);
    }
  }
}

Future<void> pumpAutoExploreMotion(
    WidgetTester tester, AutoExploreService service) async {
  // A real viewer samples the painted boundary before starting a leg.
  // Let the raster read and byte conversion finish outside fake time.
  for (var attempt = 0;
      attempt < 50 && !service.debugHasPendingAnimation;
      attempt++) {
    await tester.pump(const Duration(milliseconds: 32));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
  }
  await tester.pump(const Duration(milliseconds: 32));
}

Color? _railSurface(WidgetTester tester, String key) {
  final cell = find
      .ancestor(of: find.byKey(ValueKey(key)), matching: find.byType(Stack))
      .first;
  final paint =
      find.descendant(of: cell, matching: find.byType(IgnorePointer)).first;
  final surface =
      find.descendant(of: paint, matching: find.byType(Container)).first;
  return (tester.widget<Container>(surface).decoration! as BoxDecoration).color;
}

void main() {
  group('FractalViewerScreen', () {
    late ModuleRegistry registry;
    late FractalController controller;
    late PresetStore presetStore;
    late RendererSettingsService rendererSettings;
    late HistoryStore historyStore;
    late HistoryProvider historyProvider;
    late ViewerSessionStore viewerSessionStore;

    setUp(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      registry = ModuleRegistry();
      controller = FractalController(registry);
      presetStore = await PresetStore.create();
      rendererSettings =
          RendererSettingsService(await SharedPreferences.getInstance());
      historyStore = await HistoryStore.create();
      historyProvider = HistoryProvider(store: historyStore);
      viewerSessionStore = await ViewerSessionStore.create();
    });

    tearDown(() {
      historyProvider.dispose();
      controller.dispose();
      rendererSettings.dispose();
    });

    Future<Widget> buildTestWidget({
      CatalogFamily catalogFamily = CatalogFamily.core,
      Locale locale = const Locale('en'),
      ExportService? exportService,
      WallpaperService? wallpaperService,
      bool provideViewerSessionStore = false,
      bool restoreViewerSession = true,
      bool startAtCatalog = false,
      AccessibilityService? accessibility,
      FutureOr<AutoExploreFrameSample?> Function()? autoExploreFrameSampler,
      ThemeData? theme,
    }) {
      return viewerTestApp(
        controller: controller,
        accessibility: accessibility,
        rendererSettings: rendererSettings,
        locale: locale,
        theme: theme,
        extraProviders: [
          Provider.value(value: presetStore),
          ChangeNotifierProvider.value(value: historyProvider),
          if (provideViewerSessionStore)
            Provider.value(value: viewerSessionStore),
        ],
        home: startAtCatalog
            ? const Scaffold(body: Text('Catalog route'))
            : FractalViewerScreen(
                catalogFamily: catalogFamily,
                exportService: exportService,
                wallpaperService: wallpaperService,
                restoreViewerSession: restoreViewerSession,
                autoExploreFrameSampler: autoExploreFrameSampler,
              ),
      );
    }

    Future<void> tapVisibleAction(WidgetTester tester, String key) async {
      final action = find.byKey(ValueKey(key));
      await tester.ensureVisible(action);
      await tester.pumpAndSettle();
      expect(action.hitTestable(), findsOneWidget);
      await tester.tap(action);
    }

    Future<Finder> revealMoreAction(WidgetTester tester, String key) async {
      await tester
          .ensureVisible(find.byKey(const ValueKey('viewerToolsButton')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('viewerToolsButton')));
      await tester.pumpAndSettle();
      final action = find.byKey(ValueKey(key));
      await tester.ensureVisible(action);
      await tester.pumpAndSettle();
      return action;
    }

    for (final action in ['HUD', 'keyboard', 'context menu']) {
      testWidgets('$action Reset View frames Mandelbrot on a portrait phone',
          (tester) async {
        tester.view.devicePixelRatio = 2.625;
        tester.view.physicalSize = const Size(1080, 2400);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        controller.applyPreset(registry.byId('mandelbrot').defaultPreset);
        await tester.pumpWidget(await buildTestWidget());
        await tester.pumpAndSettle();
        expect(controller.view.zoom, 8.0);
        expect(controller.view.pan, Vector2(-0.747, 0.1));

        final renderer = find.byType(FractalRenderer);
        controller.updateZoom(16);
        await tester.pump();
        if (action == 'keyboard') {
          await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
        } else {
          await tester.longPress(renderer);
          await tester.pumpAndSettle();
          if (action == 'HUD') {
            await tester.tap(find.text('Open Controls'));
            await tester.pumpAndSettle();
          }
          final reset =
              find.text(action == 'HUD' ? 'Reset view' : 'Reset View');
          await tester.ensureVisible(reset);
          await tester.tap(reset);
        }
        await tester.pumpAndSettle();
        final fitted = fitPlaneBounds(const Rect.fromLTRB(-2.5, -1.25, 1, 1.25),
            tester.getSize(renderer));
        expect(controller.view.pan, fitted.pan);
        expect(controller.view.zoom, closeTo(fitted.zoom, 1e-9));
        await tester.pump(const Duration(milliseconds: 400));
      });
    }

    testWidgets('keyboard zoom button respects the export navigation lock',
        (tester) async {
      final accessibility = await AccessibilityService.create();
      addTearDown(accessibility.dispose);
      await accessibility.setZoomButtons(true);
      final exportService = _BlockingExportService();
      await tester.pumpWidget(await buildTestWidget(
          accessibility: accessibility, exportService: exportService));
      await tester.pumpAndSettle();

      final button = find.byKey(const ValueKey('viewerZoomInButton'));
      final gesture =
          find.descendant(of: button, matching: find.byType(GestureDetector));
      Focus.of(tester.element(gesture)).requestFocus();
      await tester.pump();
      final initial = controller.view.zoom;
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      final zoomBeforeExport = controller.view.zoom;
      expect(zoomBeforeExport, closeTo(initial * 1.2, 1e-9));

      final release = Completer<void>();
      final export = exportService.coordinator
          .run(ExportKind.image, (_) => release.future);
      try {
        expect(exportService.coordinator.isBusy, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        expect(controller.view.zoom, zoomBeforeExport);
      } finally {
        release.complete();
        await export;
      }
      await tester.pumpAndSettle();
    });

    testWidgets('zoom buttons stay clear of the entering toolbar',
        (tester) async {
      tester.view.physicalSize = const Size(390, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final accessibility = await AccessibilityService.create();
      addTearDown(accessibility.dispose);
      await accessibility.setZoomButtons(true);
      await tester
          .pumpWidget(await buildTestWidget(accessibility: accessibility));

      final toolbar = find.byKey(const ValueKey('viewerFabColumn'));
      final zoomIn = find.byKey(const ValueKey('viewerZoomInButton'));
      expect(toolbar, findsOneWidget);
      expect(zoomIn, findsOneWidget);
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(
            tester.getRect(zoomIn).overlaps(tester.getRect(toolbar)), isFalse,
            reason: 'frame $i of the toolbar entrance');
      }
      await tester.pumpAndSettle();
    });

    for (final (size, largeTargets) in [
      (const Size(390, 780), false),
      (const Size(914, 411), true),
      (const Size(620, 180), true),
    ]) {
      testWidgets('optional zoom buttons fit and work at $size',
          (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final semantics = tester.ensureSemantics();
        final accessibility = await AccessibilityService.create();
        addTearDown(accessibility.dispose);
        await accessibility.setLargeTargets(largeTargets);
        await tester.pumpWidget(await buildTestWidget(
          accessibility: accessibility,
          startAtCatalog: true,
        ));
        final navigator = tester.state<NavigatorState>(find.byType(Navigator));
        unawaited(navigator.push(MaterialPageRoute<void>(
          builder: (_) => const FractalViewerScreen(),
        )));
        await tester.pumpAndSettle();
        final viewer = find.byType(FractalViewerScreen);
        final l10n = AppLocalizations.of(tester.element(viewer))!;
        final zoomIn = find.byKey(const ValueKey('viewerZoomInButton'));
        final zoomOut = find.byKey(const ValueKey('viewerZoomOutButton'));
        expect(zoomIn, findsNothing);
        expect(zoomOut, findsNothing);

        await accessibility.setZoomButtons(true);
        await tester.pumpAndSettle();
        for (final (button, label, factor) in [
          (zoomIn, l10n.navDockZoomInTooltip, 1.2),
          (zoomOut, l10n.navDockZoomOutTooltip, 1 / 1.2),
        ]) {
          expect(button, findsOneWidget);
          await tester.ensureVisible(button);
          await tester.pumpAndSettle();
          expect(button.hitTestable(), findsOneWidget);
          final bounds = tester.getRect(button);
          final target =
              AccessibleSizing.touchTargetSize(largeTargets: largeTargets);
          expect(bounds.width, greaterThanOrEqualTo(target));
          expect(bounds.height, greaterThanOrEqualTo(target));
          for (final key in [
            'viewerFabColumn',
            'viewerTitleChip',
            'viewerBackToCatalogButton'
          ]) {
            final region = find.byKey(ValueKey(key));
            expect(region, findsOneWidget);
            expect(bounds.overlaps(tester.getRect(region)), isFalse,
                reason: key);
          }
          final named = find.bySemanticsLabel(label);
          expect(named, findsOneWidget);
          expect(
              tester
                  .getSemantics(named)
                  .getSemanticsData()
                  .hasAction(SemanticsAction.tap),
              isTrue);
          expect(find.byTooltip(label), findsOneWidget);
          final zoom = controller.view.zoom;
          await tester.tap(button);
          await tester.pumpAndSettle();
          expect(controller.view.zoom, closeTo(zoom * factor, 1e-9));
        }

        final controls = find.byKey(const ValueKey('viewerControlsButton'));
        await tester.ensureVisible(controls);
        await tester.pumpAndSettle();
        await tester.longPress(controls);
        await tester.pumpAndSettle();
        expect(find.byType(FractalControlsHud), findsOneWidget);
        expect(zoomIn, findsNothing);
        expect(zoomOut, findsNothing);
        expect(tester.takeException(), isNull);
        semantics.dispose();
      });
    }

    testWidgets('Try GPU schedules a fresh GPU health probe', (tester) async {
      await rendererSettings.setBackendMode(RendererBackendMode.cpuOnly);
      await tester.pumpWidget(await buildTestWidget());
      // The CPU renderer keeps refining, so the tree never settles.
      await tester.pump(const Duration(milliseconds: 600));
      final tryGpu = find.text('Try GPU');
      expect(tryGpu, findsOneWidget);
      final viewer = tester
          .state<FractalViewerRouteState>(find.byType(FractalViewerScreen));
      final requestsBefore = viewer.debugGpuHealthCheckRequests;

      await tester.tap(tryGpu);
      await tester.pump();

      expect(rendererSettings.backendMode, RendererBackendMode.auto);
      expect(viewer.debugGpuHealthCheckRequests, requestsBefore + 1,
          reason: 'a GPU retry must be checked by a new health probe');
      await tester.pumpWidget(const SizedBox.shrink());
    });

    for (final (name, physicalSize, topInset) in const [
      ('portrait', Size(1080, 2400), 0.0),
      ('portrait with status bar', Size(1080, 2400), 24.0),
      ('landscape', Size(2400, 1080), 0.0),
    ]) {
      testWidgets('CPU fallback status clears viewer header in $name',
          (tester) async {
        const dpr = 2.625;
        tester.view.devicePixelRatio = dpr;
        tester.view.physicalSize = physicalSize;
        tester.view.padding = FakeViewPadding(top: topInset * dpr);
        tester.view.viewPadding = tester.view.padding;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetPadding);
        addTearDown(tester.view.resetViewPadding);

        await rendererSettings.setBackendMode(RendererBackendMode.cpuOnly);
        await tester.pumpWidget(await buildTestWidget(startAtCatalog: true));
        tester.state<NavigatorState>(find.byType(Navigator)).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    const FractalViewerScreen(restoreViewerSession: false),
              ),
            );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));

        final status = find.text('Stable renderer active');
        expect(status, findsOneWidget);
        final rect = tester.getRect(status);
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(physicalSize.width / dpr));
        expect(rect.top, greaterThanOrEqualTo(topInset));
        expect(rect.bottom, lessThanOrEqualTo(physicalSize.height / dpr));
        for (final key in ['viewerTitleChip', 'viewerBackToCatalogButton']) {
          final header = find.byKey(Key(key));
          expect(header, findsOneWidget);
          expect(rect.overlaps(tester.getRect(header)), isFalse,
              reason: 'the renderer status must not overlap $key');
        }
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }

    testWidgets('viewer protects system bars with opaque readable surfaces',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 780);
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
      tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 48);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.view.resetViewPadding);
      await tester.pumpWidget(await buildTestWidget(theme: AppTheme.dark));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 600));
      final top = find.byKey(const Key('viewerStatusBarSurface'));
      final bottom = find.byKey(const Key('viewerNavigationBarSurface'));
      expect(tester.getRect(top), const Rect.fromLTWH(0, 0, 360, 24));
      expect(tester.getRect(bottom), const Rect.fromLTWH(0, 732, 360, 48));
      for (final surface in [top, bottom]) {
        final color = tester.widget<ColoredBox>(surface).color;
        expect(color.a, 1);
        final whiteContrast = 1.05 / (color.computeLuminance() + 0.05);
        expect(whiteContrast, greaterThanOrEqualTo(4.5));
      }
      final overlay = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
          find.byKey(const Key('viewerSystemUi')));
      expect(overlay.value.statusBarIconBrightness, Brightness.light);
      expect(overlay.value.systemNavigationBarIconBrightness, Brightness.light);
      expect(tester.takeException(), isNull);
    });

    testWidgets('viewer title opens Mandelbrot math and dismisses in place',
        (tester) async {
      await tester.pumpWidget(await buildTestWidget(startAtCatalog: true));
      tester.state<NavigatorState>(find.byType(Navigator)).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  const FractalViewerScreen(restoreViewerSession: false),
            ),
          );
      await tester.pumpAndSettle();
      controller.updateZoom(2);
      controller.updatePan(Vector2(0.2, -0.1));
      controller.updateParam('iterations', 123);
      await tester.pumpAndSettle();
      final view = _cameraBytes(controller.view);
      final params = Map.of(controller.params);
      final module = controller.module;
      final formula = find.byKey(const Key('currentMathematicalFormula'));
      final titleChip = find.byKey(const Key('viewerTitleChip'));

      for (final dismiss in ['Back', 'close button', 'outside tap']) {
        await tester.tap(titleChip);
        await tester.pumpAndSettle();
        expect(find.text('Formula and limits'), findsOneWidget);
        expect(formula, findsOneWidget);
        expect(
            tester.widget<Text>(formula).data, contains('z(n+1) = z(n)^2 + c'));
        switch (dismiss) {
          case 'Back':
            await tester.binding.handlePopRoute();
          case 'close button':
            await tester.tap(find.byTooltip('Close'));
          case 'outside tap':
            await tester.tapAt(const Offset(2, 2));
        }
        await tester.pumpAndSettle();
        expect(formula, findsNothing, reason: dismiss);
        expect(titleChip.hitTestable(), findsOneWidget, reason: dismiss);
        expect(find.text('Catalog route'), findsNothing);
        expect(controller.module, same(module));
        expect(controller.params, params);
        expect(_cameraBytes(controller.view), view);
      }
    });

    testWidgets('viewer title displays the edited Julia constant',
        (tester) async {
      controller.selectModule(registry.byId('julia'), animate: false);
      controller.updateParam('juliaCReal', 0.375);
      controller.updateParam('juliaCImag', -0.25);
      await tester
          .pumpWidget(await buildTestWidget(restoreViewerSession: false));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('viewerTitleChip')));
      await tester.pumpAndSettle();
      final formula = find.byKey(const Key('currentMathematicalFormula'));
      expect(tester.widget<Text>(formula).data, contains('c = (0.375, -0.25)'));
    });

    testWidgets('viewer title has an opaque surface and readable two-line copy',
        (tester) async {
      await tester.pumpWidget(await buildTestWidget(theme: AppTheme.dark));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 600));
      final title = find.byKey(const Key('viewerTitleChip'));
      final surface = tester.widget<Container>(find
          .descendant(
            of: title,
            matching: find.byWidgetPredicate((widget) =>
                widget is Container && widget.decoration is BoxDecoration),
          )
          .first);
      expect((surface.decoration! as BoxDecoration).color!.a, 1);
      final text =
          tester.widget<Text>(find.byKey(const Key('viewerTitleChipText')));
      expect(text.maxLines, 2);
      expect(text.style!.fontSize, greaterThanOrEqualTo(14));
      expect(tester.takeException(), isNull);
    });

    for (final size in const [Size(1280, 720), Size(360, 800)]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('Lorenz status clears the viewer header at $size/$scale',
            (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = size;
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          controller.selectModule(registry.byId('lorenz_2d'), animate: false);
          await tester.pumpWidget(await buildTestWidget(startAtCatalog: true));
          tester.state<NavigatorState>(find.byType(Navigator)).push(
                MaterialPageRoute<void>(
                  builder: (_) => const FractalViewerScreen(
                    restoreViewerSession: false,
                  ),
                ),
              );
          await tester.pumpAndSettle();

          final status = find.text('Finite RK4 trajectory');
          expect(status, findsOneWidget);
          final rect = tester.getRect(status);
          for (final key in ['viewerBackToCatalogButton', 'viewerTitleChip']) {
            final header = tester.getRect(find.byKey(Key(key)));
            expect(rect.top, greaterThanOrEqualTo(header.bottom),
                reason: 'Lorenz status $rect must clear $key $header');
          }
          expect(rect.right, lessThanOrEqualTo(size.width));
          expect(rect.bottom, lessThanOrEqualTo(size.height));
        });
      }
    }

    for (final locale in const [Locale('en'), Locale('es')]) {
      for (final width in const [320.0, 768.0, 1024.0, 1440.0]) {
        testWidgets('compact catalog Back ${locale.languageCode} at $width',
            (tester) async {
          await tester.binding.setSurfaceSize(Size(width, 800));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          await tester.pumpWidget(
            await buildTestWidget(locale: locale, startAtCatalog: true),
          );
          final navigator =
              tester.state<NavigatorState>(find.byType(Navigator));
          navigator.push(MaterialPageRoute<void>(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(2),
                padding: const EdgeInsets.only(top: 24),
              ),
              child: const FractalViewerScreen(restoreViewerSession: false),
            ),
          ));
          await tester.pumpAndSettle();

          final back = find.byKey(const Key('viewerBackToCatalogButton'));
          final button = tester.widget<IconButton>(back);
          final label =
              AppLocalizations.of(tester.element(back))!.viewerBackToCatalog;
          expect(button.tooltip, label);
          expect(tester.getSize(back), const Size(48, 48));
          expect(tester.getTopLeft(back).dy, greaterThanOrEqualTo(24));
          expect(find.descendant(of: back, matching: find.byType(Text)),
              findsNothing);
          expect(tester.takeException(), isNull);

          await tester.tap(back);
          await tester.pumpAndSettle();
          expect(find.text('Catalog route'), findsOneWidget);
          expect(find.byType(FractalViewerScreen), findsNothing);
        });
      }
    }

    for (final locale in const [Locale('en'), Locale('es')]) {
      for (final width in const [320.0, 768.0, 1024.0, 1440.0]) {
        for (final landscape in [false, true]) {
          for (final textScale in [1.0, 2.0]) {
            for (final highContrast in [false, true]) {
              for (final largeTargets in [false, true]) {
                testWidgets(
                    'catalog Back layout ${locale.languageCode} width=$width '
                    'landscape=$landscape scale=$textScale '
                    'contrast=$highContrast large=$largeTargets',
                    (tester) async {
                  final size = Size(width, width * (landscape ? 0.625 : 1.25));
                  final padding = EdgeInsets.fromLTRB(
                    landscape ? 44 : 16,
                    24,
                    landscape ? 0 : 16,
                    16,
                  );
                  await tester.binding.setSurfaceSize(size);
                  addTearDown(() => tester.binding.setSurfaceSize(null));
                  final l10n = await AppLocalizations.delegate.load(locale);
                  final longestTitleModule = registry.modules.reduce((a, b) =>
                      a.displayName(l10n).length >= b.displayName(l10n).length
                          ? a
                          : b);
                  final title = longestTitleModule.displayName(l10n);
                  expect(title.length, greaterThan(30));
                  controller.selectModule(longestTitleModule);
                  final accessibility = await AccessibilityService.create();
                  addTearDown(accessibility.dispose);
                  await accessibility.setLargeTargets(largeTargets);
                  await tester.pumpWidget(await buildTestWidget(
                    locale: locale,
                    startAtCatalog: true,
                    accessibility: accessibility,
                    theme: highContrast ? AppTheme.highContrast : AppTheme.dark,
                  ));
                  tester.state<NavigatorState>(find.byType(Navigator)).push(
                        MaterialPageRoute<void>(
                          builder: (context) => MediaQuery(
                            data: MediaQuery.of(context).copyWith(
                              size: size,
                              textScaler: TextScaler.linear(textScale),
                              padding: padding,
                            ),
                            child: const FractalViewerScreen(
                              restoreViewerSession: false,
                            ),
                          ),
                        ),
                      );
                  await tester.pumpAndSettle();
                  final back =
                      find.byKey(const Key('viewerBackToCatalogButton'));
                  final rect = tester.getRect(back);
                  expect(rect.size, Size.square(largeTargets ? 56 : 48));
                  expect(rect.top, greaterThanOrEqualTo(padding.top));
                  expect(rect.bottom,
                      lessThanOrEqualTo(size.height - padding.bottom));
                  expect(rect.left, greaterThanOrEqualTo(padding.left));
                  expect(rect.right,
                      lessThanOrEqualTo(size.width - padding.right));
                  final titleChip = find.byKey(const Key('viewerTitleChip'));
                  final titleText = tester.widget<Text>(
                      find.byKey(const Key('viewerTitleChipText')));
                  expect(titleText.data, title);
                  expect(titleText.maxLines, size.height < 320 ? 1 : 2);
                  expect(titleText.overflow, TextOverflow.ellipsis);
                  final titleRect = tester.getRect(titleChip);
                  expect(titleRect.left, greaterThanOrEqualTo(padding.left));
                  expect(titleRect.right,
                      lessThanOrEqualTo(size.width - padding.right));
                  expect(titleRect.top, greaterThanOrEqualTo(padding.top));
                  expect(titleRect.bottom,
                      lessThanOrEqualTo(size.height - padding.bottom));
                  expect(rect.overlaps(titleRect), isFalse);
                  final overflow =
                      find.byKey(const Key('viewerControlsButton'));
                  final target = largeTargets ? 56.0 : 48.0;
                  expect(tester.getSize(overflow).width,
                      greaterThanOrEqualTo(target));
                  expect(tester.getSize(overflow).height,
                      greaterThanOrEqualTo(target));
                  expect(
                      tester
                          .widget<FloatingActionButtonWidget>(overflow)
                          .onPressed,
                      isNotNull);
                  final actions = <Finder>[
                    for (final action
                        in find.byType(FloatingActionButtonWidget).evaluate())
                      find.byWidget(action.widget),
                  ];
                  expect(actions.length, inInclusiveRange(1, 7));
                  for (final action in actions) {
                    await tester.ensureVisible(action);
                    await tester.pumpAndSettle();
                    final actionRect = tester.getRect(action);
                    expect(action.hitTestable(), findsOneWidget,
                        reason: '$actionRect back=$rect title=$titleRect');
                    expect(actionRect.left, greaterThanOrEqualTo(padding.left),
                        reason: '$action left safe bound');
                    expect(actionRect.right,
                        lessThanOrEqualTo(size.width - padding.right),
                        reason: '$action right safe bound');
                    expect(actionRect.top, greaterThanOrEqualTo(padding.top),
                        reason: '$action top safe bound');
                    expect(actionRect.bottom,
                        lessThanOrEqualTo(size.height - padding.bottom),
                        reason: '$action bottom safe bound');
                    expect(tester.getRect(back).overlaps(actionRect), isFalse,
                        reason: 'Back overlaps $action');
                    expect(
                        tester.getRect(titleChip).overlaps(actionRect), isFalse,
                        reason: 'Title overlaps $action');
                  }
                  final suppressed = [
                    for (final key in const [
                      'viewerPlayButton',
                      'viewerControlsButton',
                      'viewerPaletteButton',
                      'viewerRandomFractalFab'
                    ])
                      if (find.byKey(ValueKey(key)).evaluate().isEmpty) key,
                  ];
                  if (suppressed.isNotEmpty) {
                    await tester.ensureVisible(overflow);
                    await tester.pumpAndSettle();
                    await tester.longPress(overflow);
                    await tester.pumpAndSettle();
                    for (final key in suppressed) {
                      final action = find.byKey(ValueKey(key));
                      expect(action, findsOneWidget);
                      await tester.ensureVisible(action);
                      await tester.pumpAndSettle();
                      expect(action.hitTestable(), findsOneWidget);
                      expect(tester.getSize(action).width,
                          greaterThanOrEqualTo(target));
                      expect(tester.getSize(action).height,
                          greaterThanOrEqualTo(target));
                    }
                    await tester.binding.handlePopRoute();
                    await tester.pumpAndSettle();
                  }
                  expect(tester.takeException(), isNull);
                  await tester.ensureVisible(back);
                  await tester.pumpAndSettle();
                  await tester.tap(back);
                  await tester.pumpAndSettle();
                  expect(find.text('Catalog route'), findsOneWidget);
                  expect(tester.takeException(), isNull);
                });
              }
            }
          }
        }
      }
    }

    testWidgets('catalog Back grows in large-target mode and accepts Enter',
        (tester) async {
      final accessibility = await AccessibilityService.create();
      addTearDown(accessibility.dispose);
      await tester.pumpWidget(await buildTestWidget(
        startAtCatalog: true,
        accessibility: accessibility,
      ));
      tester.state<NavigatorState>(find.byType(Navigator)).push(
            MaterialPageRoute<void>(
              builder: (_) => const FractalViewerScreen(),
            ),
          );
      await tester.pumpAndSettle();
      final back = find.byKey(const Key('viewerBackToCatalogButton'));
      expect(tester.getSize(back), const Size(48, 48));
      await accessibility.setLargeTargets(true);
      await tester.pumpAndSettle();
      expect(tester.getSize(back), const Size(56, 56));
      expect(tester.widget<IconButton>(back).style!.shape!.resolve({}),
          isA<CircleBorder>());
      final semantics = tester.ensureSemantics();
      expect(
          tester.getSemantics(back),
          matchesSemantics(
            label: 'Back to catalog',
            isButton: true,
            hasEnabledState: true,
            isEnabled: true,
            isFocusable: true,
            hasTapAction: true,
            hasFocusAction: true,
          ));
      semantics.dispose();
      Focus.of(tester.element(
        find.descendant(of: back, matching: find.byType(Icon)),
      )).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Catalog route'), findsOneWidget);
    });

    for (final systemBack in [false, true]) {
      testWidgets(
          '${systemBack ? 'system' : 'catalog'} Back with the controls HUD open',
          (tester) async {
        await tester.pumpWidget(await buildTestWidget(startAtCatalog: true));
        tester.state<NavigatorState>(find.byType(Navigator)).push(
              MaterialPageRoute<void>(
                builder: (_) => const FractalViewerScreen(),
              ),
            );
        await tester.pumpAndSettle();
        await tester
            .longPress(find.byKey(const ValueKey('viewerControlsButton')));
        await tester.pumpAndSettle();
        expect(find.byType(FractalControlsHud), findsOneWidget);

        if (systemBack) {
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(find.byType(FractalControlsHud), findsNothing);
          expect(find.byType(FractalViewerScreen), findsOneWidget);
          await tester.binding.handlePopRoute();
        } else {
          await tester.tap(find.byKey(const Key('viewerBackToCatalogButton')));
        }
        await tester.pumpAndSettle();
        expect(find.text('Catalog route'), findsOneWidget);
        expect(find.byType(FractalViewerScreen), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('catalog Back is disabled until system Back cancels export',
        (tester) async {
      final exportService = _BlockingExportService();
      await tester.pumpWidget(await buildTestWidget(startAtCatalog: true));
      tester.state<NavigatorState>(find.byType(Navigator)).push(
            MaterialPageRoute<void>(
              builder: (_) => FractalViewerScreen(exportService: exportService),
            ),
          );
      await tester.pumpAndSettle();
      await tester.longPress(find.byKey(const ValueKey('viewerExportButton')));
      await tester.pumpAndSettle();
      await tapVisibleAction(tester, 'viewerOpenExportAction');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('exportSaveButton')));
      await tester.pump();

      final back = find.byKey(const Key('viewerBackToCatalogButton'));
      expect(exportService.coordinator.isBusy, isTrue);
      expect(tester.widget<IconButton>(back).onPressed, isNull);
      expect(find.byType(FractalViewerScreen), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(exportService.coordinator.isBusy, isFalse);
      expect(find.byType(FractalViewerScreen), findsOneWidget);
      expect(tester.widget<IconButton>(back).onPressed, isNotNull);
      await tester.tap(back);
      await tester.pumpAndSettle();
      expect(find.text('Catalog route'), findsOneWidget);
      expect(find.byType(FractalViewerScreen), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('catalog Back stays hidden in capture mode', (tester) async {
      await tester.pumpWidget(await buildTestWidget(startAtCatalog: true));
      tester.state<NavigatorState>(find.byType(Navigator)).push(
            MaterialPageRoute<void>(
              builder: (_) => const FractalViewerScreen(captureMode: true),
            ),
          );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('viewerBackToCatalogButton')), findsNothing);
    });

    Future<_CountingSessionPreferences> countSessionWrites() async {
      final preferences =
          _CountingSessionPreferences(await SharedPreferences.getInstance());
      viewerSessionStore = ViewerSessionStore(preferences);
      return preferences;
    }

    for (final moduleId in ['mandelbrot', 'langton_ant']) {
      testWidgets('$moduleId coalesces 60 view updates into one trailing save',
          (tester) async {
        final preferences = await countSessionWrites();
        controller.selectModule(registry.byId(moduleId), animate: false);
        await tester
            .pumpWidget(await buildTestWidget(provideViewerSessionStore: true));
        await tester.pump();
        final baseline = preferences.sessionWrites;
        final before = controller.view.pan.x;

        for (var i = 1; i <= 60; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          controller.updateView(controller.view.copyWith(
            pan: Vector2(before + i * 0.01, controller.view.pan.y),
          ));
        }
        await tester.pump(const Duration(milliseconds: 499));
        expect(preferences.sessionWrites, baseline);
        await tester.pump(const Duration(milliseconds: 1));
        expect(preferences.sessionWrites, baseline + 1);
        expect(viewerSessionStore.load()!.view.pan.x, controller.view.pan.x);
      });
    }

    testWidgets('opening export does not drop the pending viewer session',
        (tester) async {
      final preferences = await countSessionWrites();
      await tester
          .pumpWidget(await buildTestWidget(provideViewerSessionStore: true));
      await tester.pumpAndSettle();
      await tester.longPress(find.byKey(const ValueKey('viewerExportButton')));
      await tester.pumpAndSettle();
      final action = find.byKey(const ValueKey('viewerOpenExportAction'));
      await tester.ensureVisible(action);
      await tester.pumpAndSettle();
      final baseline = preferences.sessionWrites;

      controller.updateZoom(3);
      await tester.tap(action);
      await tester.pump();
      expect(find.byType(ExportOptionsSheet), findsOneWidget);
      expect(preferences.sessionWrites, baseline);
      // The export flow can temporarily mutate the controller.
      controller.updateZoom(9);
      await tester.pump(const Duration(milliseconds: 500));

      expect(preferences.sessionWrites, baseline + 1);
      expect(viewerSessionStore.load()!.view.zoom, 3);
    });

    testWidgets('closing with a pending save leaves the viewer inactive',
        (tester) async {
      final preferences = await countSessionWrites();
      await tester
          .pumpWidget(await buildTestWidget(provideViewerSessionStore: true));
      await tester.pump();
      final baseline = preferences.sessionWrites;
      final savedZoom = viewerSessionStore.load()!.view.zoom;

      controller.updateView(controller.view.copyWith(zoom: savedZoom * 2));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 500));

      expect(preferences.sessionWrites, baseline + 1); // Marked inactive only.
      final closed = viewerSessionStore.load()!;
      expect(closed.viewerActive, isFalse);
      expect(closed.view.zoom, savedZoom);
    });

    testWidgets('lifecycle pause durably saves the exact viewer state',
        (tester) async {
      final preferences = await countSessionWrites();
      await tester.pumpWidget(
        await buildTestWidget(provideViewerSessionStore: true),
      );
      await tester.pumpAndSettle();
      final baseline = preferences.sessionWrites;

      controller.selectModule(registry.byId('julia'), animate: false);
      controller.updateParam('iterations', 321);
      controller.updatePan(Vector2(-0.5, 0.25));
      controller.updateZoom(8.0);
      controller.setGlowEnabled(true);
      final expectedIterations = controller.params['iterations'];
      await tester.pump();
      expect(preferences.sessionWrites, baseline);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(preferences.sessionWrites, baseline + 1);

      final restored = viewerSessionStore.load();
      expect(restored, isNotNull);
      expect(restored!.viewerActive, isTrue);
      expect(restored.moduleId, 'julia');
      expect(restored.params['iterations'], expectedIterations);
      expect(restored.params['colorScheme'], controller.params['colorScheme']);
      expect(restored.view.pan.x, -0.5);
      expect(restored.view.pan.y, 0.25);
      expect(restored.view.zoom, 8.0);
      expect(restored.glowEnabled, isTrue);
      await tester.pump(const Duration(milliseconds: 500));
      expect(preferences.sessionWrites, baseline + 1);
      historyProvider.cancelPendingRecord();
    });

    testWidgets(
        'restores a durable session before the viewer is rendered with Controls closed',
        (tester) async {
      final snapshot = ViewerSessionSnapshot(
        moduleId: 'julia',
        params: <String, Object>{
          ...registry.byId('julia').defaultPreset.params,
          'iterations': 444,
          'colorScheme': 5,
        },
        view: FractalViewState(
          pan: Vector2(0.125, -0.75),
          zoom: 12,
          rotation: Vector3.zero(),
        ),
        transparentBackground: false,
        rotationLocked: true,
        glowEnabled: true,
        glowSigma: 1.5,
        glowIntensity: 0.7,
        fluidModeEnabled: false,
        fluidStrength: 1,
        kaleidoscopeEnabled: false,
        kaleidoscopeSectors: 8,
        kaleidoscopeMirror: true,
        kaleidoscopeRotation: 0,
        kaleidoscopeMirrorMode: 0,
        controlsVisible: true,
        fullscreenUnobtrusive: false,
        viewerActive: true,
      );
      await viewerSessionStore.save(snapshot);

      String? moduleAtFirstPostFrame;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        moduleAtFirstPostFrame = controller.module.id;
      });

      await tester.pumpWidget(
        await buildTestWidget(provideViewerSessionStore: true),
      );

      expect(moduleAtFirstPostFrame, snapshot.moduleId);
      await tester.pumpAndSettle();
      expect(controller.module.id, snapshot.moduleId);
      expect(controller.params, snapshot.params);
      expect(controller.view.zoom, snapshot.view.zoom);
      expect(controller.view.pan, snapshot.view.pan);
      expect(controller.view.rotation, snapshot.view.rotation);
      expect(controller.rotationLocked, isTrue);
      expect(controller.glowEnabled, isTrue);
      expect(find.text('Julia'), findsOneWidget);
      expect(find.byType(FractalControlsHud), findsNothing);
      await tester.pump(const Duration(milliseconds: 600));
    });

    testWidgets(
        'unknown restored module is rejected without mutating the viewer',
        (tester) async {
      final initialZoom = controller.view.zoom;
      await viewerSessionStore.save(
        ViewerSessionSnapshot(
          moduleId: 'removed_fractal_module',
          params: const <String, Object>{'iterations': 999},
          view: FractalViewState(
            pan: Vector2(4, 5),
            zoom: 77,
            rotation: Vector3.zero(),
          ),
          transparentBackground: false,
          rotationLocked: false,
          glowEnabled: false,
          glowSigma: 1,
          glowIntensity: 1,
          fluidModeEnabled: false,
          fluidStrength: 1,
          kaleidoscopeEnabled: false,
          kaleidoscopeSectors: 6,
          kaleidoscopeMirror: true,
          kaleidoscopeRotation: 0,
          kaleidoscopeMirrorMode: 0,
          controlsVisible: true,
          fullscreenUnobtrusive: false,
          viewerActive: true,
        ),
      );

      await tester.pumpWidget(
        await buildTestWidget(provideViewerSessionStore: true),
      );
      await tester.pump(const Duration(milliseconds: 600));

      expect(controller.module.id, 'mandelbrot');
      expect(controller.view.zoom, initialZoom);
    });

    testWidgets(
        'replacement of a pending wall restore persists the committed view',
        (tester) async {
      final wall = registry.byId('number_wall');
      await viewerSessionStore.save(ViewerSessionSnapshot(
        moduleId: wall.id,
        params: {
          ...wall.defaultPreset.params,
          'prime': '170141183460469231731687303715884105727'
        },
        view: wall.defaultPreset.view,
        transparentBackground: false,
        rotationLocked: false,
        glowEnabled: false,
        glowSigma: 1,
        glowIntensity: 1,
        fluidModeEnabled: false,
        fluidStrength: 1,
        kaleidoscopeEnabled: false,
        kaleidoscopeSectors: 6,
        kaleidoscopeMirror: false,
        kaleidoscopeRotation: 0,
        kaleidoscopeMirrorMode: 0,
        controlsVisible: true,
        fullscreenUnobtrusive: false,
        viewerActive: true,
      ));
      await tester
          .pumpWidget(await buildTestWidget(provideViewerSessionStore: true));
      expect(controller.numberWallPending, isTrue);
      await controller.loadState(
          moduleId: 'julia',
          params: const {'iterations': 123},
          view: controller.view.copyWith(zoom: 9));
      await tester.pump(const Duration(milliseconds: 20));
      expect(controller.module.id, 'julia');
      expect(find.byType(FractalControlsHud), findsNothing);
      await tester.pump(const Duration(milliseconds: 500));
      final saved = viewerSessionStore.load()!;
      expect(saved.moduleId, 'julia');
      expect(saved.params['iterations'], 123);
      expect(saved.view.zoom, 9);
      historyProvider.cancelPendingRecord();
    });

    for (final owner in ['modal', 'export', 'looper editor']) {
      testWidgets('pending viewer wall snapshot yields to $owner ownership',
          (tester) async {
        final wall = registry.byId('number_wall');
        final before = Map<String, Object>.from(controller.params);
        await viewerSessionStore.save(ViewerSessionSnapshot(
          moduleId: wall.id,
          params: {
            ...wall.defaultPreset.params,
            'prime': '97',
            'rows': 4,
            'columns': 16,
          },
          view: wall.defaultPreset.view,
          transparentBackground: true,
          rotationLocked: true,
          glowEnabled: true,
          glowSigma: 1,
          glowIntensity: 1,
          fluidModeEnabled: false,
          fluidStrength: 1,
          kaleidoscopeEnabled: false,
          kaleidoscopeSectors: 6,
          kaleidoscopeMirror: false,
          kaleidoscopeRotation: 0,
          kaleidoscopeMirrorMode: 0,
          controlsVisible: true,
          fullscreenUnobtrusive: false,
          viewerActive: true,
        ));
        await tester
            .pumpWidget(await buildTestWidget(provideViewerSessionStore: true));
        expect(controller.numberWallPending, isTrue);
        final release = Completer<void>();
        Future<void>? exporting;
        try {
          if (owner == 'export') {
            exporting = ExportCoordinator.shared
                .run(ExportKind.image, (token) async => release.future);
          } else if (owner == 'looper editor') {
            // Dispatch the toolbar's long-press action before advancing the
            // clock, while number-wall certification is still pending.
            tester
                .widget<FloatingActionButtonWidget>(
                    find.byKey(const ValueKey('viewerPlayButton')))
                .onLongPress!();
          } else {
            unawaited(showDialog<void>(
              context: tester.element(find.byType(FractalViewerScreen)),
              builder: (_) =>
                  const AlertDialog(title: Text('Covering operation')),
            ));
          }
          for (var i = 0; i < 200 && controller.numberWallPending; i++) {
            await tester.pump(const Duration(milliseconds: 10));
          }
          expect(controller.numberWallPending, isFalse);
          await tester.pumpAndSettle();
          expect(controller.module.id, 'mandelbrot',
              reason: 'viewer snapshot must recheck ownership before commit');
          expect(controller.params, before);
          expect(controller.numberWallGrid, isNull);
          expect(controller.glowEnabled, isFalse);
          expect(controller.transparentBackground, isFalse);
          expect(controller.rotationLocked, isFalse);
          expect(find.byType(FractalControlsHud), findsNothing);
          if (owner == 'looper editor') {
            expect(find.byType(LooperSheet), findsOneWidget);
          }
        } finally {
          if (!release.isCompleted) release.complete();
          await exporting;
        }
        historyProvider.cancelPendingRecord();
      });
    }

    testWidgets('launch deep link suppresses a stale viewer snapshot',
        (tester) async {
      await viewerSessionStore.save(
        ViewerSessionSnapshot(
          moduleId: 'julia',
          params: const <String, Object>{'iterations': 444},
          view: FractalViewState(
            pan: Vector2(0.125, -0.75),
            zoom: 12,
            rotation: Vector3.zero(),
          ),
          transparentBackground: false,
          rotationLocked: false,
          glowEnabled: false,
          glowSigma: 1,
          glowIntensity: 1,
          fluidModeEnabled: false,
          fluidStrength: 1,
          kaleidoscopeEnabled: false,
          kaleidoscopeSectors: 8,
          kaleidoscopeMirror: true,
          kaleidoscopeRotation: 0,
          kaleidoscopeMirrorMode: 0,
          controlsVisible: false,
          fullscreenUnobtrusive: false,
          viewerActive: true,
        ),
      );
      controller.loadState(
        module: registry.byId('domain_coloring'),
        params: const <String, Object>{'iterations': 77},
        view: FractalViewState(
          pan: Vector2(-0.25, 0.5),
          zoom: 3,
          rotation: Vector3.zero(),
        ),
        animateModule: false,
      );

      await tester.pumpWidget(await buildTestWidget(
        provideViewerSessionStore: true,
        restoreViewerSession: false,
      ));
      await tester.pumpAndSettle();

      expect(controller.module.id, 'domain_coloring');
      expect(controller.params['iterations'], 77);
      expect(controller.view.zoom, 3);
      historyProvider.cancelPendingRecord();
    });

    testWidgets('displays current module name in app bar', (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      expect(find.text('Mandelbrot'), findsOneWidget);
      // This value-provided fixture outlives the widget's fakeAsync scope.
      historyProvider.cancelPendingRecord();
    });

    testWidgets('does not show renderer status chip', (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('viewerStatusChip')), findsNothing);
      expect(find.byKey(const Key('viewerStatusChipText')), findsNothing);
      // This value-provided fixture outlives the widget's fakeAsync scope.
      historyProvider.cancelPendingRecord();
    });

    testWidgets('back FAB is not shown', (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      expect(find.byTooltip('Back'), findsNothing);
      // This value-provided fixture outlives the widget's fakeAsync scope.
      historyProvider.cancelPendingRecord();
    });

    testWidgets('fullscreen action is discoverable in More', (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      await revealMoreAction(tester, 'viewerFullscreenButton');
      expect(find.byTooltip('Fullscreen view'), findsOneWidget);
    });

    testWidgets(
        'responsive action hierarchy keeps primary actions visible and secondary actions discoverable',
        (tester) async {
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      for (final configuration in const [
        (size: Size(320, 568), textScale: 1.0),
        (size: Size(568, 320), textScale: 1.0),
        (size: Size(768, 1024), textScale: 1.0),
        (size: Size(320, 568), textScale: 2.0),
      ]) {
        await tester.binding.setSurfaceSize(configuration.size);
        tester.platformDispatcher.textScaleFactorTestValue =
            configuration.textScale;
        await tester.pumpWidget(await buildTestWidget());
        await tester.pumpAndSettle();

        for (final key in const [
          'viewerControlsButton',
          'viewerPaletteButton',
          'viewerRandomFractalFab',
          'viewerSaveShareButton',
        ]) {
          final finder = find.byKey(ValueKey(key));
          final suppressed = finder.evaluate().isEmpty;
          if (suppressed) await revealMoreAction(tester, key);
          await tester.ensureVisible(finder);
          await tester.pumpAndSettle();
          expect(finder, findsOneWidget,
              reason: '$key missing from toolbar and More at $configuration');
          final rect = tester.getRect(finder);
          expect(rect.left, greaterThanOrEqualTo(0),
              reason: '$key is left of the viewport at $configuration');
          expect(rect.top, greaterThanOrEqualTo(0),
              reason: '$key is above the viewport at $configuration');
          expect(rect.right, lessThanOrEqualTo(configuration.size.width),
              reason: '$key is right of the viewport at $configuration');
          expect(rect.bottom, lessThanOrEqualTo(configuration.size.height),
              reason: '$key is below the viewport at $configuration');
          expect(rect.width, greaterThanOrEqualTo(48));
          expect(rect.height, greaterThanOrEqualTo(48));
          if (suppressed) {
            await tester.binding.handlePopRoute();
            await tester.pumpAndSettle();
          }
        }
        for (final key in const [
          'viewerRandomOptionsAction',
          'viewerColorCycleButton',
          'viewerFullscreenButton',
          'viewerKaleidoscopeFab',
          'viewerTextOverlayFab',
          'viewerFourierFab',
        ]) {
          final action = await revealMoreAction(tester, key);
          expect(action.hitTestable(), findsOneWidget,
              reason: '$key is not reachable at $configuration');
          final rect = tester.getRect(action);
          expect(rect.left, greaterThanOrEqualTo(0));
          expect(rect.top, greaterThanOrEqualTo(0));
          expect(rect.right, lessThanOrEqualTo(configuration.size.width));
          expect(rect.bottom, lessThanOrEqualTo(configuration.size.height));
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('auto-explore is reachable from the viewer chrome',
        (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      final autoExplore =
          await revealMoreAction(tester, 'viewerAutoExploreButton');
      expect(autoExplore, findsOneWidget);
      expect(tester.widget<FloatingActionButtonWidget>(autoExplore).tooltip,
          'Start auto-explore');
      expect(
        tester.getRect(autoExplore).overlaps(
              tester.getRect(find.text('Mandelbrot')),
            ),
        isFalse,
      );
    });

    const resetChipSettle = Duration(milliseconds: 500);
    final resetChip = find.text('Reset View');

    Future<void> doubleTapCanvas(WidgetTester tester) async {
      final point = tester.getCenter(find.byType(FractalRenderer));
      await tester.tapAt(point);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(point);
      await tester.pumpAndSettle();
    }

    AutoExploreFrameSample uniformFrame() => AutoExploreFrameSample(
          width: 2,
          height: 2,
          brightness: const [0, 0, 0, 0],
        );

    for (final locale in const [Locale('en'), Locale('es')]) {
      testWidgets(
          'Reset view chip recovers a flat frame in ${locale.languageCode}',
          (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(360, 780);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        controller.resetView(viewport: const Size(360, 780));
        final reset = controller.view;
        var samples = 0;
        await tester.pumpWidget(await buildTestWidget(
          locale: locale,
          autoExploreFrameSampler: () {
            samples++;
            return uniformFrame();
          },
        ));
        final label =
            locale.languageCode == 'es' ? 'Restablecer vista' : 'Reset View';
        final chip = find.text(label);
        await tester.pumpAndSettle();
        await tester.pump(resetChipSettle);
        expect(samples, 0,
            reason: 'opening at the reset view is not a gesture');
        expect(chip, findsNothing);

        await doubleTapCanvas(tester);
        final zoomed = controller.view;
        expect(zoomed.zoom, greaterThan(reset.zoom));
        expect(chip, findsNothing);
        expect(samples, 0);
        await tester.pump(resetChipSettle);
        await tester.pump();
        expect(chip.hitTestable(), findsOneWidget);
        expect(samples, 1);
        final buttonRect = tester.getRect(find.ancestor(
          of: chip,
          matching: find.byType(FilledButton),
        ));
        final toolsRect =
            tester.getRect(find.byKey(const Key('viewerFabColumn')));
        expect(buttonRect.overlaps(toolsRect), isFalse);
        final button = tester.getSemantics(chip).getSemanticsData();
        expect(button.label, label);
        expect(button.flagsCollection.isButton, isTrue);
        expect(button.hasAction(SemanticsAction.tap), isTrue);

        await tester.pump(const Duration(seconds: 7));
        expect(chip, findsOneWidget);
        expect(samples, 1);
        expect(controller.view.zoom, zoomed.zoom);
        expect(controller.view.pan, zoomed.pan);

        await tester.tap(chip);
        await tester.pumpAndSettle();
        expect(controller.view.zoom, reset.zoom);
        expect(controller.view.pan, reset.pan);
        expect(controller.view.rotation, reset.rotation);
        expect(chip, findsNothing);
      });
    }

    final undoView = find.byKey(const ValueKey('viewerPreviousFractalButton'));

    testWidgets('Reset view chip returns when Undo restores the flat frame',
        (tester) async {
      await tester.pumpWidget(await buildTestWidget(
        autoExploreFrameSampler: uniformFrame,
      ));
      await tester.pumpAndSettle();
      controller.resetView(
          viewport: tester.getSize(find.byType(FractalRenderer)));
      final reset = controller.view;
      await tester.pump(resetChipSettle);

      await doubleTapCanvas(tester);
      final zoomed = controller.view;
      await tester.pump(resetChipSettle);
      await tester.pump();
      expect(resetChip.hitTestable(), findsOneWidget);
      await tester.tap(resetChip);
      await tester.pumpAndSettle();
      await tester.pump(resetChipSettle);
      expect(_cameraBytes(controller.view), _cameraBytes(reset));
      expect(resetChip, findsNothing);

      await tester.tap(undoView);
      await tester.pumpAndSettle();
      expect(_cameraBytes(controller.view), _cameraBytes(zoomed));
      expect(resetChip, findsNothing);
      await tester.pump(resetChipSettle);
      await tester.pump();
      expect(resetChip.hitTestable(), findsOneWidget);
    });

    testWidgets('Palette change cancels the pending Undo reset hint',
        (tester) async {
      var samples = 0;
      await tester.pumpWidget(await buildTestWidget(
        autoExploreFrameSampler: () {
          samples++;
          return uniformFrame();
        },
      ));
      await tester.pumpAndSettle();
      await tester.pump(resetChipSettle);
      await doubleTapCanvas(tester);
      final flat = controller.view;
      await tester.pump(resetChipSettle);
      await tester.pump();
      await tester.tap(resetChip.hitTestable());
      await tester.pumpAndSettle();
      await tester.pump(resetChipSettle);

      await tester.tap(undoView);
      await tester.pump();
      expect(_cameraBytes(controller.view), _cameraBytes(flat));
      final palette = controller.params['colorScheme'];
      await tester.tap(find.byKey(const ValueKey('viewerPaletteButton')));
      await tester.pump(resetChipSettle);
      await tester.pump();
      expect(controller.params['colorScheme'], isNot(palette));
      expect(resetChip, findsNothing);
      expect(samples, 1, reason: 'only the gesture frame was sampled');
    });

    testWidgets('Reset view chip follows frame detail on Undo and Redo',
        (tester) async {
      final detailed = controller.view;
      final sampledZooms = <double>[];
      await tester.pumpWidget(await buildTestWidget(
        autoExploreFrameSampler: () {
          sampledZooms.add(controller.view.zoom);
          return controller.view.zoom == detailed.zoom
              ? AutoExploreFrameSample(
                  width: 2,
                  height: 2,
                  brightness: const [0, 1, 1, 0],
                )
              : uniformFrame();
        },
      ));
      await tester.pumpAndSettle();
      await tester.pump(resetChipSettle);
      await doubleTapCanvas(tester);
      final flat = controller.view;
      expect(flat.zoom, greaterThan(detailed.zoom));
      await tester.pump(resetChipSettle);
      await tester.pump();
      expect(resetChip, findsOneWidget);
      sampledZooms.clear();

      await tester.tap(undoView);
      await tester.pumpAndSettle();
      await tester.pump(resetChipSettle);
      await tester.pump();
      expect(_cameraBytes(controller.view), _cameraBytes(detailed));
      expect(resetChip, findsNothing);

      await tester.tap(await revealMoreAction(tester, 'viewerRedoButton'));
      await tester.pumpAndSettle();
      expect(_cameraBytes(controller.view), _cameraBytes(flat));
      expect(resetChip, findsNothing);
      await tester.pump(resetChipSettle);
      await tester.pump();
      expect(resetChip.hitTestable(), findsOneWidget);
      expect(sampledZooms, [detailed.zoom, flat.zoom]);
    });

    testWidgets(
        'Reset view chip waits for a held gesture to end before sampling',
        (tester) async {
      controller.selectModule(registry.byId('mandelbulb'), animate: false);
      controller.setRotationLocked(true);
      var samples = 0;
      await tester
          .pumpWidget(await buildTestWidget(autoExploreFrameSampler: () {
        samples++;
        return uniformFrame();
      }));
      await tester.pumpAndSettle();
      final originalZoom = controller.view.zoom;
      await doubleTapCanvas(tester);
      final zoomed = controller.view;
      expect(zoomed.zoom, greaterThan(originalZoom));
      expect(samples, 0);

      // A drag with rotation locked leaves the zoomed camera alone, but
      // sampling must still wait until the gesture has settled.
      final drag = await tester.startGesture(
        tester.getCenter(find.byType(FractalRenderer)),
      );
      await drag.moveBy(const Offset(90, 0));
      expect(_cameraBytes(controller.view), _cameraBytes(zoomed));
      await tester.pump(resetChipSettle);
      expect(samples, 0);
      expect(resetChip, findsNothing);

      await drag.up();
      await tester.pumpAndSettle();
      await tester.pump(resetChipSettle);
      await tester.pump();
      expect(samples, 1);
      expect(resetChip, findsOneWidget);
    });

    testWidgets('Reset view chip is hidden when resizing makes the view reset',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(400, 800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      controller.selectModule(registry.byId('mandelbulb'), animate: false);
      await tester.pumpWidget(await buildTestWidget(
        autoExploreFrameSampler: uniformFrame,
      ));
      await tester.pumpAndSettle();
      controller.resetView(
          viewport: tester.getSize(find.byType(FractalRenderer)));
      await tester.pump();
      // Double the portrait-fit zoom to reach the default landscape camera.
      await doubleTapCanvas(tester);
      await tester.pump(resetChipSettle);
      await tester.pump();
      expect(resetChip, findsOneWidget);

      tester.view.physicalSize = const Size(800, 400);
      await tester.pumpAndSettle();
      final viewport = tester.getSize(find.byType(FractalRenderer));
      expect(_cameraBytes(controller.view),
          _cameraBytes(controller.viewForReset(viewport: viewport)));
      expect(resetChip, findsNothing);
    });

    testWidgets('Reset view chip is not shown for structured frames',
        (tester) async {
      var samples = 0;
      await tester
          .pumpWidget(await buildTestWidget(autoExploreFrameSampler: () {
        samples++;
        return AutoExploreFrameSample(
          width: 2,
          height: 2,
          brightness: const [0, 1, 1, 0],
        );
      }));
      await tester.pumpAndSettle();
      await doubleTapCanvas(tester);
      await tester.pump(resetChipSettle);
      expect(samples, 1);
      expect(resetChip, findsNothing);
    });

    testWidgets(
        'Reset view chip clears on camera movement, including during a read',
        (tester) async {
      var sample = Completer<AutoExploreFrameSample>();
      var samples = 0;
      await tester
          .pumpWidget(await buildTestWidget(autoExploreFrameSampler: () {
        samples++;
        return sample.future;
      }));
      await tester.pumpAndSettle();
      await doubleTapCanvas(tester);
      await tester.pump(resetChipSettle);
      expect(samples, 1);
      final zoom = controller.view.zoom;
      controller.updateZoom(zoom + 1);
      controller.updateZoom(zoom);
      sample.complete(uniformFrame());
      await tester.pump();
      expect(resetChip, findsNothing, reason: 'an in-flight read is stale');

      sample = Completer<AutoExploreFrameSample>()..complete(uniformFrame());
      await tester.drag(find.byType(FractalRenderer), const Offset(100, 0));
      await tester.pumpAndSettle();
      await tester.pump(resetChipSettle);
      await tester.pump();
      expect(resetChip, findsOneWidget);
      controller.updateZoom(controller.view.zoom + 1);
      await tester.pump();
      expect(resetChip, findsNothing);
      await tester.pump(resetChipSettle);
      expect(samples, 2, reason: 'programmatic view changes do not sample');
    });

    testWidgets(
        'Reset view chip does not sample after returning to the reset view',
        (tester) async {
      var samples = 0;
      await tester
          .pumpWidget(await buildTestWidget(autoExploreFrameSampler: () {
        samples++;
        return uniformFrame();
      }));
      await tester.pumpAndSettle();
      controller.resetView(
          viewport: tester.getSize(find.byType(FractalRenderer)));
      final reset = controller.view;
      controller.updateZoom(reset.zoom / 2);
      await doubleTapCanvas(tester);
      expect(controller.view.zoom, reset.zoom);
      expect(controller.view.pan, reset.pan);
      await tester.pump(resetChipSettle);
      expect(samples, 0);
      expect(resetChip, findsNothing);
    });

    testWidgets('Reset view chip does not sample while auto-explore is running',
        (tester) async {
      final sample = Completer<AutoExploreFrameSample>();
      var samples = 0;
      await tester
          .pumpWidget(await buildTestWidget(autoExploreFrameSampler: () {
        samples++;
        return sample.future;
      }));
      await tester.pumpAndSettle();
      final start = await revealMoreAction(tester, 'viewerAutoExploreButton');
      final service = tester.element(start).read<AutoExploreService>();
      await tester.tap(start);
      await tester.pumpAndSettle();
      expect(service.isExploring, isTrue);
      await doubleTapCanvas(tester);
      await tester.pump(resetChipSettle);
      expect(service.isExploring, isTrue);
      expect(samples, 1, reason: 'only the auto-explore read');
      sample.complete(uniformFrame());
      await tester.pump();
      expect(resetChip, findsNothing);
      service.stop();
      await tester.pumpAndSettle();
    });

    const explorePill = Key('viewerAutoExplorePill');
    const exploreStop = Key('viewerAutoExploreStopButton');

    for (final action in ['expire', 'outside tap', 'pause', 'save']) {
      testWidgets('Save this view: $action', (tester) async {
        tester.binding
            .handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        final save = action == 'save';
        await rendererSettings.setAutoExploreContinueToNext(save);
        final accessibility = await AccessibilityService.create();
        addTearDown(accessibility.dispose);
        await accessibility.setReducedMotion(save);
        final sample = Completer<AutoExploreFrameSample>();
        await tester.pumpWidget(await buildTestWidget(
          locale: Locale(save ? 'es' : 'en'),
          accessibility: accessibility,
          autoExploreFrameSampler: () => sample.future,
        ));
        const playKey = 'viewerPlayButton';
        const saveKey = 'viewerSaveShareButton';
        final colors =
            Theme.of(tester.element(find.byKey(const ValueKey(playKey))))
                .colorScheme;
        expect(_railSurface(tester, playKey), colors.primary);
        expect(_railSurface(tester, saveKey), Colors.transparent);
        final label = save ? 'Guardar esta vista' : 'Save this view';
        final chip = find.text(label);
        final start = await revealMoreAction(tester, 'viewerAutoExploreButton');
        final service = tester.element(start).read<AutoExploreService>();
        await tester.tap(start);
        await tester.pumpAndSettle();
        expect(chip, findsNothing);
        if (save) {
          // Let continuous playback hide the chrome before the read returns.
          await tester.pump(const Duration(seconds: 4));
          final tools = find.byKey(const Key('viewerToolsButton'));
          final ambient = find.ancestor(
            of: tools,
            matching: find.byKey(const Key('viewerAmbientChrome')),
          );
          expect(tester.widget<Opacity>(ambient).opacity, 0);
          expect(tools.hitTestable(), findsNothing);
          expect(find.byKey(exploreStop).hitTestable(), findsNothing);
          expect(chip, findsNothing);
        }
        sample.complete(AutoExploreFrameSample(
          width: 2,
          height: 2,
          brightness: const [0, 1, 1, 0],
        ));
        await tester.pump(); // Deliver the pending sample and schedule a frame.
        await tester
            .pump(); // Paint at the same fake time, with no entrance fade.
        expect(chip.hitTestable(), findsOneWidget);
        expect(_railSurface(tester, playKey), colors.secondaryContainer);
        expect(_railSurface(tester, saveKey), colors.primary);
        final button = tester.getSemantics(chip).getSemanticsData();
        expect(button.label, label);
        expect(button.hasAction(SemanticsAction.tap), isTrue);
        final style = tester
            .widget<FilledButton>(find.ancestor(
              of: chip,
              matching: find.byType(FilledButton),
            ))
            .style!;
        expect(style.enableFeedback, isFalse);
        expect(style.animationDuration, Duration.zero);
        expect(historyProvider.favorites, isEmpty);

        if (save) {
          // The continuously changing view is newer than the history cursor.
          controller.updateZoom(2);
          expect(historyProvider.currentEntry?.view.zoom, isNot(2));
          final touch = await tester.startGesture(tester.getCenter(chip));
          // Let the chrome rebuild on pointer-down before completing the tap.
          await tester.pump();
          await touch.up();
          await tester.pumpAndSettle();
          final favorite = historyStore.loadFavorites().single;
          expect(favorite.name, 'Mandelbrot');
          expect(favorite.view.zoom, 2);
          expect(historyProvider.favorites, hasLength(1));
          expect(find.text('Añadido a favoritos'), findsOneWidget);
          expect(service.isExploring && !service.isPaused, isTrue);
        } else if (action == 'outside tap') {
          await tester.tapAt(const Offset(400, 275));
          await tester.pump();
          expect(chip, findsNothing);
          // Finish the canvas's normal double-tap recognition window.
          await tester.pump(kDoubleTapTimeout);
          expect(historyProvider.favorites, isEmpty);
        } else if (action == 'pause') {
          service.pause();
          await tester.pump();
        } else {
          await tester.pump(const Duration(milliseconds: 5999));
          expect(chip, findsOneWidget);
          await tester.pump(const Duration(milliseconds: 1));
          expect(historyProvider.favorites, isEmpty);
        }
        expect(chip, findsNothing);
        expect(_railSurface(tester, playKey),
            service.isPaused ? colors.primary : colors.secondaryContainer);
        expect(_railSurface(tester, saveKey), Colors.transparent);
        service.stop();
        await tester.pumpWidget(const SizedBox.shrink());
        historyProvider.cancelPendingRecord();
      });
    }

    for (final locale in const [Locale('en'), Locale('es')]) {
      testWidgets(
          'auto-explore pill pauses the camera in ${locale.languageCode}',
          (tester) async {
        tester.binding
            .handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        final accessibility = await AccessibilityService.create();
        addTearDown(accessibility.dispose);
        final largeTargets = locale.languageCode == 'es';
        await accessibility.setLargeTargets(largeTargets);
        await tester.pumpWidget(
          await buildTestWidget(locale: locale, accessibility: accessibility),
        );
        final pill = find.byKey(explorePill);
        final stop = find.byKey(exploreStop);
        expect(pill, findsNothing);

        final start = await revealMoreAction(tester, 'viewerAutoExploreButton');
        final service = tester.element(start).read<AutoExploreService?>()!;
        await tester.tap(start);
        await tester.pump();
        expect(pill, findsOneWidget);
        await tester.pumpAndSettle();

        final l10n = AppLocalizations.of(tester.element(pill))!;
        final status = find.descendant(
          of: pill,
          matching: find.text(l10n.statusExploring),
        );
        expect(status, findsOneWidget);
        if (largeTargets) expect(l10n.statusExploring, 'Explorando...');
        expect(
            tester
                .getSemantics(status)
                .getSemanticsData()
                .flagsCollection
                .isLiveRegion,
            isTrue);
        final pauseSemantics = tester.getSemantics(stop).getSemanticsData();
        expect(pauseSemantics.label, l10n.tooltipPauseExplore);
        expect(pauseSemantics.hasAction(SemanticsAction.tap), isTrue);
        expect(
          find.descendant(
            of: pill,
            matching: find.byTooltip(l10n.tooltipPauseExplore),
          ),
          findsOneWidget,
        );
        expect(stop.hitTestable(), findsOneWidget);
        final target = largeTargets ? 56.0 : 48.0;
        expect(tester.getSize(stop).width, greaterThanOrEqualTo(target));
        expect(tester.getSize(stop).height, greaterThanOrEqualTo(target));

        await tester.tap(stop);
        await tester.pump();
        expect(service.isPaused, isTrue);
        expect(pill, findsNothing);
        final zoom = controller.view.zoom;
        await tester.pump(const Duration(seconds: 1));
        expect(controller.view.zoom, zoom);
      });
    }

    testWidgets(
        'auto-explore pill stays idle until requested in Reduced Motion',
        (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      SharedPreferences.setMockInitialValues(
          {'accessibility_reduced_motion': true});
      final accessibility = await AccessibilityService.create();
      addTearDown(accessibility.dispose);
      expect(accessibility.reducedMotionEnabled, isTrue);
      await tester
          .pumpWidget(await buildTestWidget(accessibility: accessibility));
      await tester.pump(const Duration(seconds: 1));
      final service = tester
          .element(find.byType(FractalViewControls))
          .read<AutoExploreService>();
      expect(service.isExploring, isFalse);
      expect(find.byKey(explorePill), findsNothing);

      await tester
          .tap(await revealMoreAction(tester, 'viewerAutoExploreButton'));
      await tester.pumpAndSettle();
      expect(service.isExploring, isTrue);
      expect(find.byKey(explorePill), findsOneWidget);
    });

    for (final size in const [Size(390, 844), Size(844, 390)]) {
      testWidgets('auto-explore pill clears viewer chrome at $size',
          (tester) async {
        tester.binding
            .handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final insets =
            EdgeInsets.fromLTRB(size.width > size.height ? 44 : 0, 24, 0, 24);
        await tester.pumpWidget(await buildTestWidget(startAtCatalog: true));
        tester.state<NavigatorState>(find.byType(Navigator)).push(
              MaterialPageRoute<void>(
                builder: (context) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(padding: insets),
                  child: const FractalViewerScreen(restoreViewerSession: false),
                ),
              ),
            );
        await tester.pumpAndSettle();
        await tester
            .tap(await revealMoreAction(tester, 'viewerAutoExploreButton'));
        await tester.pumpAndSettle();

        final rect = tester.getRect(find.byKey(explorePill));
        final safeView = insets.deflateRect(Offset.zero & size);
        expect(rect.intersect(safeView), rect);
        for (final key in const [
          'viewerTitleChip',
          'viewerBackToCatalogButton',
          'viewerFabColumn',
        ]) {
          final chrome = find.byKey(Key(key));
          expect(chrome, findsOneWidget);
          expect(rect.overlaps(tester.getRect(chrome)), isFalse, reason: key);
        }
        expect(find.byKey(exploreStop).hitTestable(), findsOneWidget);
      });
    }

    testWidgets('auto-explore pill stays tappable beside scrollable chrome',
        (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(630, 390);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(await buildTestWidget());
      final start = await revealMoreAction(tester, 'viewerAutoExploreButton');
      final service = tester.element(start).read<AutoExploreService?>()!;
      await tester.tap(start);
      await tester.pumpAndSettle();
      // This height fits a rail below the header without the pill, but not
      // with it. A swipe on the rail must scroll the header away too.
      tester.view.physicalSize = const Size(630, 200);
      await tester.pumpAndSettle();

      final pill = find.byKey(explorePill);
      final title = find.byKey(const Key('viewerTitleChip'));
      expect(title.hitTestable(), findsOneWidget);
      expect(tester.getRect(pill).overlaps(tester.getRect(title)), isFalse);
      final tools = find.byKey(const Key('viewerToolsButton'));
      final toolbar = find.byKey(const Key('viewerFabColumn'));
      expect(tools.hitTestable(), findsNothing);
      final swipeStart = Offset(tester.getCenter(toolbar).dx, 115);
      for (var swipe = 0;
          swipe < 8 && tools.hitTestable().evaluate().isEmpty;
          swipe++) {
        await tester.dragFrom(swipeStart, const Offset(0, -70));
        await tester.pumpAndSettle();
      }
      expect(title.hitTestable(), findsNothing);
      expect(tools.hitTestable(), findsOneWidget);
      final viewport = find.ancestor(
        of: toolbar,
        matching: find.byType(SingleChildScrollView),
      );
      final visibleRail =
          tester.getRect(toolbar).intersect(tester.getRect(viewport));
      expect(tester.getRect(pill).overlaps(visibleRail), isFalse);
      await tester.tap(find.byKey(exploreStop).hitTestable());
      await tester.pump();
      expect(service.isPaused, isTrue);
    });

    testWidgets(
        'zoom out redirects auto-explore beside short scrollable chrome',
        (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.binding.setSurfaceSize(const Size(630, 200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final accessibility = await AccessibilityService.create();
      addTearDown(accessibility.dispose);
      await accessibility.setZoomButtons(true);
      await tester
          .pumpWidget(await buildTestWidget(accessibility: accessibility));
      final start = await revealMoreAction(tester, 'viewerAutoExploreButton');
      final service = tester.element(start).read<AutoExploreService?>()!;
      await tester.tap(start);
      await tester.pumpAndSettle();

      final zoomOut = find.byKey(const ValueKey('viewerZoomOutButton'));
      await tester.ensureVisible(zoomOut);
      await tester.pumpAndSettle();
      final pill = find.byKey(explorePill);
      expect(pill, findsOneWidget);
      expect(tester.getRect(zoomOut).overlaps(tester.getRect(pill)), isFalse);
      expect(zoomOut.hitTestable(), findsOneWidget);
      await pumpAutoExploreMotion(tester, service);
      final zoom = controller.view.zoom;
      expect(service.debugHasPendingAnimation, isTrue);
      await tester.tap(zoomOut);
      expect(controller.view.zoom, closeTo(zoom / 1.2, 1e-9));
      expect(service.debugHasPendingAnimation, isFalse,
          reason: 'The button cancels the leg planned at the old zoom');
      await pumpAutoExploreMotion(tester, service);
      expect(service.debugHasPendingAnimation, isTrue);
      expect(find.byKey(exploreStop).hitTestable(), findsOneWidget);
    });

    testWidgets('auto-explore pill clears the CPU banner in a short window',
        (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester
          .pumpWidget(await buildTestWidget(locale: const Locale('es')));
      await tester
          .tap(await revealMoreAction(tester, 'viewerAutoExploreButton'));
      await tester.pumpAndSettle();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 270);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await rendererSettings.setBackendMode(RendererBackendMode.cpuOnly);
      controller.updateZoom(2);
      await tester.pump();
      historyProvider.cancelPendingRecord();

      final banner = find.ancestor(
        of: find.byType(CpuFallbackBanner),
        matching: find.byType(SingleChildScrollView),
      );
      expect(banner, findsOneWidget);
      expect(tester.getSize(banner).height, greaterThan(0));
      expect(
          tester
              .getRect(find.byKey(explorePill))
              .overlaps(tester.getRect(banner)),
          isFalse);
      expect(
          tester
              .getRect(find.byKey(const Key('viewerFabColumn')))
              .overlaps(tester.getRect(banner)),
          isFalse);
      expect(find.byKey(exploreStop).hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('landscape CPU banner clears the optional zoom buttons',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 240);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final accessibility = await AccessibilityService.create();
      addTearDown(accessibility.dispose);
      await accessibility.setLargeTargets(true);
      await accessibility.setZoomButtons(true);
      await rendererSettings.setBackendMode(RendererBackendMode.cpuOnly);
      await tester
          .pumpWidget(await buildTestWidget(accessibility: accessibility));
      await tester.pump(const Duration(milliseconds: 600));

      final banner = find.ancestor(
        of: find.byType(CpuFallbackBanner),
        matching: find.byType(SingleChildScrollView),
      );
      expect(banner, findsOneWidget);
      final zoom = find.byKey(const ValueKey('viewerZoomOutButton'));
      expect(zoom.hitTestable(), findsOneWidget);
      expect(tester.getRect(banner).height, greaterThan(0));
      expect(tester.getRect(banner).overlaps(tester.getRect(zoom)), isFalse);
      final tryGpu = find.text('Try GPU');
      await tester.ensureVisible(tryGpu);
      await tester.pump();
      expect(tryGpu.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('auto-explore pill stays on the canvas above the controls HUD',
        (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.binding.setSurfaceSize(const Size(844, 390));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(await buildTestWidget());
      final start = await revealMoreAction(tester, 'viewerAutoExploreButton');
      final service = tester.element(start).read<AutoExploreService?>()!;
      await tester.tap(start);
      await tester.pumpAndSettle();
      await tester.longPress(find.byKey(const Key('viewerControlsButton')));
      await tester.pumpAndSettle();

      final hud = find.byType(FractalControlsHud);
      final stop = find.byKey(exploreStop);
      expect(hud, findsOneWidget);
      expect(
          tester.getRect(find.byKey(explorePill)).overlaps(tester.getRect(hud)),
          isFalse);
      expect(stop.hitTestable(), findsOneWidget);
      await tester.tap(stop);
      await tester.pump();
      expect(service.isPaused, isTrue);
      expect(find.byKey(explorePill), findsNothing);
    });

    testWidgets('auto-explore pill can stop a run after switching modules',
        (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpWidget(await buildTestWidget());
      final start = await revealMoreAction(tester, 'viewerAutoExploreButton');
      final service = tester.element(start).read<AutoExploreService?>()!;
      await tester.tap(start);
      await tester.pumpAndSettle();

      // The built-in modules with hidden effect controls also stop the run
      // by ID. Isolate the flag from that separate viewer behavior.
      final current = controller.module;
      controller.selectModule(
        FractalModule(
          id: 'test_hidden_effect_controls',
          displayName: current.displayName,
          dimension: current.dimension,
          shaderAsset: current.shaderAsset,
          parameters: current.parameters,
          defaultPreset: current.defaultPreset,
          builtInPresets: current.builtInPresets,
          setUniforms: current.setUniforms,
          hidesEffectControls: true,
        ),
        animate: false,
      );
      await tester.pumpAndSettle();
      historyProvider.cancelPendingRecord();
      expect(service.isExploring && !service.isPaused, isTrue);
      expect(find.byKey(explorePill), findsOneWidget);
      await tester.tap(find.byKey(exploreStop).hitTestable());
      await tester.pump();
      expect(service.isPaused, isTrue);
      expect(find.byKey(explorePill), findsNothing);
    });

    testWidgets(
        'auto-explore pill can stop a fullscreen run during touch yield',
        (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.binding.setSurfaceSize(const Size(320, 568));
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(() => tester.binding.setSurfaceSize(null));
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final accessibility = await AccessibilityService.create();
      addTearDown(accessibility.dispose);
      await accessibility.setLargeTargets(true);
      await tester.pumpWidget(await buildTestWidget(
          locale: const Locale('es'), accessibility: accessibility));
      final start = await revealMoreAction(tester, 'viewerAutoExploreButton');
      final service = tester.element(start).read<AutoExploreService?>()!;
      await tester.tap(start);
      await tester.pumpAndSettle();
      await tester
          .tap(await revealMoreAction(tester, 'viewerFullscreenButton'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('viewerFabColumn')), findsNothing);
      final pill = find.byKey(explorePill);
      expect(pill, findsOneWidget);
      final l10n = AppLocalizations.of(tester.element(pill))!;
      final exitFullscreen = find.byTooltip(l10n.tooltipExitFullscreen);
      expect(exitFullscreen.hitTestable(), findsOneWidget);
      expect(tester.getRect(pill).overlaps(tester.getRect(exitFullscreen)),
          isFalse);

      service.onUserInteractionStart();
      await tester.pump();
      expect(service.pausedByUserCorrection, isTrue);
      expect(find.byKey(explorePill), findsOneWidget);
      await tester.tap(find.byKey(exploreStop).hitTestable());
      service.onUserInteractionEnd();
      await tester.pump();
      expect(service.isPaused, isTrue);
      expect(find.byKey(explorePill), findsNothing);
    });

    for (final visibility in ['visible', 'hidden', 'returned']) {
      testWidgets(
          'preset batch owns auto-explore and persistence while $visibility',
          (tester) async {
        tester.binding
            .handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        final exports = _BatchDirectoryExportService();
        await tester.pumpWidget(await buildTestWidget(
          exportService: exports,
          provideViewerSessionStore: true,
        ));
        await tester.pumpAndSettle();
        final autoButton =
            await revealMoreAction(tester, 'viewerAutoExploreButton');
        final service = tester.element(autoButton).read<AutoExploreService>();
        await tester.tap(autoButton);
        await tester.pump(const Duration(milliseconds: 32));
        expect(service.isPaused, isFalse);
        await tester.binding.handlePopRoute();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tapAt(const Offset(400, 200),
            buttons: kSecondaryMouseButton, kind: PointerDeviceKind.mouse);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Open Presets'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.byKey(const ValueKey('presetBatchExportButton')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(BatchExportDialog), findsOneWidget);
        expect(exports.pickerCalls, 1);
        expect(service.isPaused, isTrue);
        final routeState = tester
            .state<FractalViewerRouteState>(find.byType(FractalViewerScreen));
        expect(routeState.isNavigationBlocked, isTrue);
        final frozenView = _cameraBytes(controller.view);
        await tester.pump(const Duration(seconds: 1));
        expect(_cameraBytes(controller.view), frozenView);
        final prefs = await SharedPreferences.getInstance();
        final savedSession = prefs.getString(ViewerSessionStore.preferencesKey);
        final historyCount = historyProvider.historyCount;
        // Replay the same controller notifications emitted by batch presets.
        controller.applyPreset(controller.module.builtInPresets.last);
        await tester.pump(const Duration(seconds: 1));
        expect(
            prefs.getString(ViewerSessionStore.preferencesKey), savedSession);
        expect(historyProvider.historyCount, historyCount);

        if (visibility != 'visible') {
          tester.binding
              .handleAppLifecycleStateChanged(AppLifecycleState.inactive);
          tester.binding
              .handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        }
        if (visibility == 'returned') {
          tester.binding
              .handleAppLifecycleStateChanged(AppLifecycleState.inactive);
          tester.binding
              .handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        }
        exports.releaseDirectory.complete(false);
        await tester.pump();
        // Force a frame so Back can be exercised while the app is hidden too.
        tester.binding.scheduleForcedFrame();
        await tester.pump();
        await tester.binding.handlePopRoute();
        tester.binding.scheduleForcedFrame();
        await tester.pump(const Duration(milliseconds: 400));
        expect(service.isPaused, visibility != 'visible');
        expect(routeState.isNavigationBlocked, isFalse);
        if (visibility == 'hidden') {
          tester.binding
              .handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        }
        tester.binding
            .handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pumpWidget(const SizedBox.shrink());
        historyProvider.cancelPendingRecord();
      });
    }

    testWidgets('hidden auto-explore waits for explicit visible Resume',
        (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pumpWidget(await buildTestWidget());
      // Build the initial hidden viewer without enabling normal app frames.
      tester.binding.scheduleForcedFrame();
      await tester.pumpAndSettle();
      final service = tester
          .element(find.byType(FractalViewControls))
          .read<AutoExploreService>();
      service.start();
      service.resume();
      await tester.pump(const Duration(milliseconds: 32));
      expect(service.isExploring, isFalse);
      expect(service.debugHasPendingAnimation, isFalse);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(service.isExploring, isFalse);
      service.speed = 2;
      await tester
          .tap(await revealMoreAction(tester, 'viewerAutoExploreButton'));
      await pumpAutoExploreMotion(tester, service);
      expect(service.debugHasPendingAnimation, isTrue);

      var writes = 0;
      controller.addListener(() => writes++);
      final view = controller.view;
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.detached,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
        await tester.pump(const Duration(seconds: 1));
        expect(_cameraBytes(controller.view), _cameraBytes(view));
        expect(writes, 0, reason: 'auto-explore wrote while $state');
        expect(service.debugHasPendingAnimation, isFalse);
      }
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(seconds: 1));
      expect(writes, 0);
      expect(service.isPaused, isTrue);
      expect(service.speed, 2);

      await tester
          .tap(await revealMoreAction(tester, 'viewerAutoExploreButton'));
      await pumpAutoExploreMotion(tester, service);
      expect(writes, greaterThan(0));
      expect(service.isPaused, isFalse);
      await tester.pumpWidget(const SizedBox.shrink());
      final writesAtDisposal = writes;
      await tester.pump(const Duration(seconds: 1));
      expect(writes, writesAtDisposal);
      expect(service.debugHasPendingAnimation, isFalse);
    });

    testWidgets(
        'exports resume only while they retain visible playback ownership',
        (tester) async {
      // Export completion awaits native haptics; resolve that platform boundary.
      tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));
      for (final visibility in ['hidden', 'returned', 'visible']) {
        tester.binding
            .handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        final exportService =
            _BlockingPublicationExportService(ExportCoordinator());
        await tester
            .pumpWidget(await buildTestWidget(exportService: exportService));
        await tester.pumpAndSettle();
        final button =
            await revealMoreAction(tester, 'viewerAutoExploreButton');
        final service = tester.element(button).read<AutoExploreService?>()!;
        await tester.tap(button);
        await pumpAutoExploreMotion(tester, service);
        await tester
            .longPress(find.byKey(const ValueKey('viewerExportButton')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tapVisibleAction(tester, 'viewerOpenExportAction');
        final view = _cameraBytes(controller.view);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('exportSaveButton')));
        await tester.pump();
        await exportService.publicationStarted.future;
        var writes = 0;
        void recordWrite() => writes++;
        controller.addListener(recordWrite);

        if (visibility != 'visible') {
          tester.binding
              .handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        }
        if (visibility == 'returned') {
          tester.binding
              .handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        }
        exportService.releasePublication.complete();
        for (var frame = 0; frame < 5; frame++) {
          await tester.pump(const Duration(milliseconds: 200));
        }
        expect(exportService.coordinator.isBusy, isFalse);
        if (visibility == 'visible') {
          await pumpAutoExploreMotion(tester, service);
          expect(writes, greaterThan(0));
          expect(service.isPaused, isFalse);
        } else {
          expect(writes, 0, reason: visibility);
          expect(_cameraBytes(controller.view), view);
          expect(service.isPaused, isTrue);
          tester.binding
              .handleAppLifecycleStateChanged(AppLifecycleState.resumed);
          await tester.pumpAndSettle();
          expect(find.textContaining('Export saved'), findsOneWidget);
          // Let the saved-image snackbar clear the bottom viewer controls.
          await tester.pump(const Duration(seconds: 5));
          await tester.pumpAndSettle();
          expect(writes, 0);
          await tester
              .tap(await revealMoreAction(tester, 'viewerAutoExploreButton'));
          await pumpAutoExploreMotion(tester, service);
          expect(writes, greaterThan(0));
        }
        controller.removeListener(recordWrite);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      }
    });

    testWidgets('primary viewer actions expose explicit semantic and tab order',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final title = find.byKey(const Key('viewerTitleChipText'));
      expect(Focus.of(tester.element(title)).hasFocus, isTrue,
          reason: 'the title button precedes the main viewer tools');

      const orderedKeys = [
        'viewerPreviousFractalButton',
        'viewerPlayButton',
        'viewerControlsButton',
        'viewerPaletteButton',
        'viewerRandomFractalFab',
        'viewerSaveShareButton',
      ];
      for (var index = 0; index < orderedKeys.length; index++) {
        if (find.byKey(ValueKey(orderedKeys[index])).evaluate().isEmpty)
          continue;
        final finder = find.byKey(ValueKey(orderedKeys[index]));
        final semanticWidget = tester.widget<Semantics>(
          find.descendant(
            of: finder,
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Semantics && widget.properties.sortKey != null,
            ),
          ),
        );
        final sortKey = semanticWidget.properties.sortKey;
        expect(sortKey, isA<OrdinalSortKey>());
        expect((sortKey! as OrdinalSortKey).order, index);
        expect(tester.getSize(finder).width, greaterThanOrEqualTo(48));
        expect(tester.getSize(finder).height, greaterThanOrEqualTo(48));
        final tool = tester.widget<FloatingActionButtonWidget>(finder);
        if (tool.onPressed == null && tool.onLongPress == null) {
          // Previous fractal stays disabled until history has an earlier entry.
          continue;
        }

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final focusable = find.descendant(
          of: finder,
          matching: find.byType(FocusableActionDetector),
        );
        expect(Focus.of(tester.element(focusable)).hasFocus, isTrue,
            reason: '${orderedKeys[index]} was not tab stop ${index + 1}');
      }
      semantics.dispose();
      historyProvider.cancelPendingRecord();
    });

    testWidgets('promoted actions expose localized labels and hints',
        (tester) async {
      for (final locale in const [Locale('en'), Locale('es')]) {
        await tester.pumpWidget(await buildTestWidget(locale: locale));
        await tester.pumpAndSettle();

        await revealMoreAction(tester, 'viewerFourierFab');
        final expectedLabel =
            locale.languageCode == 'es' ? 'Vista de Fourier' : 'Fourier view';
        final expectedHint = locale.languageCode == 'es'
            ? 'Muestra el fractal actual en los dominios espacial y de frecuencia. '
                'Mantén pulsado para abrir la acción secundaria.'
            : 'View the current fractal in spatial and frequency domains. '
                'Long press opens the secondary action.';
        final semantics = tester.widget<Semantics>(
          find.descendant(
            of: find.byKey(const ValueKey('viewerFourierFab')),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Semantics &&
                  widget.properties.label == expectedLabel,
            ),
          ),
        );
        expect(semantics.properties.hint, expectedHint);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('Julia camera looper stays open while setting a moved view',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(411, 914);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      controller.selectModule(registry.byId('julia'), animate: false);
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      final play = find.byKey(const ValueKey('viewerPlayButton'));
      final sheet = find.byType(LooperSheet);
      final setA = find.byKey(const ValueKey('looperSetAButton'));
      final setB = find.byKey(const ValueKey('looperSetBButton'));
      await tester.longPress(play);
      await tester.pumpAndSettle();
      expect(tester.widget<OutlinedButton>(setB).onPressed, isNull);
      await tester.tap(setA);
      await tester.pumpAndSettle();
      final before = controller.view.pan.clone();
      await tester.dragFrom(const Offset(205, 200), const Offset(80, 60));
      await tester.pumpAndSettle();
      expect(controller.view.pan, isNot(before));
      expect(setB, findsOneWidget);

      await tester.tap(setB);
      await tester.pumpAndSettle();
      final looper = tester.widget<LooperSheet>(sheet).controller;
      expect(looper.canLoop, isTrue);
      expect(looper.points[0].view.pan, before);
      expect(looper.points[1].view.pan, controller.view.pan);
      expect(tester.getTopLeft(sheet).dy, greaterThanOrEqualTo(457));
      expect(play, findsNothing);

      final viewBeforePinch = controller.view;
      final left = await tester.startGesture(const Offset(165, 200));
      final right = await tester.startGesture(const Offset(245, 200));
      await left.moveTo(const Offset(115, 200));
      await right.moveTo(const Offset(285, 200));
      await left.moveTo(const Offset(135, 135));
      await right.moveTo(const Offset(275, 280));
      await left.up();
      await right.up();
      await tester.pumpAndSettle();
      expect(controller.view.zoom, isNot(viewBeforePinch.zoom));
      expect(controller.view.rotation.z, isNot(viewBeforePinch.rotation.z));
      expect(sheet, findsOneWidget);

      final beforeDoubleTap = controller.view.zoom;
      await tester.tapAt(const Offset(205, 200));
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(const Offset(205, 200));
      await tester.pumpAndSettle();
      expect(controller.view.zoom, greaterThan(beforeDoubleTap));
      expect(sheet, findsOneWidget);

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(play, findsOneWidget);
      expect(sheet, findsNothing);
    });

    testWidgets('the looper stays below the canvas midpoint at large text',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(411, 914);
      tester.platformDispatcher.textScaleFactorTestValue = 4;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      controller.selectModule(registry.byId('julia'), animate: false);
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();
      await tester.longPress(find.byKey(const ValueKey('viewerPlayButton')));
      await tester.pumpAndSettle();

      final sheet = find.byType(LooperSheet);
      expect(tester.getTopLeft(sheet).dy, greaterThanOrEqualTo(457));
      final close =
          find.descendant(of: sheet, matching: find.byTooltip('Close'));
      final closePosition = tester.getTopLeft(close);
      await tapVisibleAction(tester, 'looperSetAButton');
      await tester.pumpAndSettle();
      expect(find.text('Move to the next view, then set B.'), findsOneWidget);
      expect(close.hitTestable(), findsOneWidget);
      expect(tester.getTopLeft(close), closePosition);
    });

    testWidgets('Back and Escape close the looper without leaving the viewer',
        (tester) async {
      await tester.pumpWidget(await buildTestWidget(startAtCatalog: true));
      final viewer = MaterialPageRoute<void>(
        builder: (_) => const FractalViewerScreen(restoreViewerSession: false),
      );
      unawaited(
          tester.state<NavigatorState>(find.byType(Navigator)).push(viewer));
      await tester.pumpAndSettle();

      final play = find.byKey(const ValueKey('viewerPlayButton'));
      for (final escape in [false, true]) {
        await tester.longPress(play);
        await tester.pumpAndSettle();
        expect(find.byType(LooperSheet), findsOneWidget);
        expect(viewer.isCurrent, isTrue);
        if (escape) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pumpAndSettle();
          expect(
            FocusManager.instance.primaryFocus?.context
                ?.findAncestorWidgetOfExactType<LooperSheet>(),
            isNotNull,
          );
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        } else {
          await tester.binding.handlePopRoute();
        }
        await tester.pumpAndSettle();
        expect(viewer.isCurrent, isTrue);
        expect(find.byType(LooperSheet), findsNothing);
        expect(play, findsOneWidget);
        final pan = controller.view.pan.clone();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        expect(controller.view.pan, isNot(pan));
      }
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Catalog route'), findsOneWidget);
    });

    testWidgets('the looper editor and Controls replace each other',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(411, 914));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();
      final play = find.byKey(const ValueKey('viewerPlayButton'));
      final openLooper =
          tester.widget<FloatingActionButtonWidget>(play).onLongPress!;
      await tester.longPress(play);
      await tester.pumpAndSettle();

      await tester.longPressAt(const Offset(205, 200));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open Controls'));
      await tester.pumpAndSettle();
      expect(find.byType(LooperSheet), findsNothing);
      expect(find.byType(FractalControlsHud), findsOneWidget);

      // Controls hides Play, so invoke the same toolbar command directly.
      openLooper();
      await tester.pumpAndSettle();
      expect(find.byType(LooperSheet), findsOneWidget);
      expect(find.byType(FractalControlsHud), findsNothing);
    });

    Future<void> buildLoop(WidgetTester tester) async {
      await tester.longPress(find.byKey(const ValueKey('viewerPlayButton')));
      await tester.pumpAndSettle();
      expect(find.byType(LooperSheet), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('looperSetAButton')));
      controller.updateZoom(3);
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('looperSetBButton')));
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    testWidgets(
        'backgrounding stops the loop and foregrounding does not restart it',
        (tester) async {
      controller.selectModule(registry.byId('julia'), animate: false);
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();
      await buildLoop(tester);
      await tester.tap(find.byKey(const ValueKey('viewerPlayButton')));
      await tester.pump(const Duration(seconds: 1));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      final stopped = controller.view.zoom;
      await tester.pump(const Duration(seconds: 2));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(seconds: 2));
      expect(controller.view.zoom, stopped);
      final play = find.byKey(const ValueKey('viewerPlayButton'));
      expect(tester.widget<FloatingActionButtonWidget>(play).icon,
          Icons.play_arrow_rounded);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('an explicit Play runs the loop under reduced motion',
        (tester) async {
      final accessibility = await AccessibilityService.create();
      addTearDown(accessibility.dispose);
      await accessibility.setReducedMotion(true);
      controller.selectModule(registry.byId('julia'), animate: false);
      await tester
          .pumpWidget(await buildTestWidget(accessibility: accessibility));
      await tester.pumpAndSettle();
      await buildLoop(tester);
      final play = find.byKey(const ValueKey('viewerPlayButton'));
      // Playback is user-requested, so reduce-motion does not disable it.
      expect(
          tester.widget<FloatingActionButtonWidget>(play).onPressed, isNotNull);
      final before = controller.view.zoom;
      await tester.tap(play);
      await tester.pump(const Duration(seconds: 1));
      expect(controller.view.zoom, isNot(closeTo(before, 1e-6)));
      expect(tester.widget<FloatingActionButtonWidget>(play).icon,
          Icons.pause_rounded);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets(
        'the loop saves the frozen session once, not every animation tick',
        (tester) async {
      final preferences = await countSessionWrites();
      controller.selectModule(registry.byId('julia'), animate: false);
      await tester.pumpWidget(await buildTestWidget(
          provideViewerSessionStore: true, restoreViewerSession: false));
      await tester.pumpAndSettle();
      await buildLoop(tester);
      final baseline = preferences.sessionWrites;
      await tester.tap(find.byKey(const ValueKey('viewerPlayButton')));
      await tester.pump(const Duration(seconds: 2));
      expect(preferences.sessionWrites, baseline);
      // Stopping persists the frozen frame without waiting for the debounce.
      await tester.tap(find.byKey(const ValueKey('viewerPlayButton')));
      await tester.pump();
      expect(preferences.sessionWrites, baseline + 1);
      expect(viewerSessionStore.load()!.view.zoom, controller.view.zoom);
      historyProvider.cancelPendingRecord();
      await tester.pumpWidget(const SizedBox.shrink());
    });

    for (final size in const [Size(914, 411), Size(390, 844), Size(914, 500)]) {
      for (final (scale, largeTargets) in [(1.0, false), (2.0, true)]) {
        testWidgets('viewer tool direction on $size at ${scale}x',
            (tester) async {
          final sideRail = size == const Size(914, 411);
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = size;
          tester.view.viewPadding = FakeViewPadding(
              left: sideRail ? 44 : 0, right: sideRail ? 44 : 0);
          tester.view.systemGestureInsets =
              FakeViewPadding(bottom: sideRail ? 24 : 0);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetViewPadding);
          addTearDown(tester.view.resetSystemGestureInsets);
          final accessibility = await AccessibilityService.create();
          addTearDown(accessibility.dispose);
          await accessibility.setLargeTargets(largeTargets);
          await tester.pumpWidget(await buildTestWidget(
            startAtCatalog: true,
            accessibility: accessibility,
            theme: AppTheme.dark,
          ));
          tester.state<NavigatorState>(find.byType(Navigator)).push(
                MaterialPageRoute<void>(
                  builder: (context) => MediaQuery.withClampedTextScaling(
                    minScaleFactor: scale,
                    maxScaleFactor: scale,
                    child:
                        const FractalViewerScreen(restoreViewerSession: false),
                  ),
                ),
              );
          await tester.pumpAndSettle();

          final toolbar =
              tester.getRect(find.byKey(const Key('viewerFabColumn')));
          final scroll = tester.widget<SingleChildScrollView>(
              find.byKey(const Key('viewerToolbarScroll')));
          if (sideRail) {
            expect(toolbar.height, greaterThan(toolbar.width));
            expect(scroll.scrollDirection, Axis.vertical);
            expect(toolbar.left, greaterThanOrEqualTo(44));
            expect(toolbar.right, lessThanOrEqualTo(size.width - 44));
            expect(toolbar.bottom, lessThanOrEqualTo(size.height - 24));
            expect(
                toolbar.overlaps(Rect.fromCenter(
                    center: const Offset(457, 205.5), width: 411, height: 411)),
                isFalse);
            for (final key in [
              'viewerTitleChip',
              'viewerBackToCatalogButton'
            ]) {
              expect(toolbar.overlaps(tester.getRect(find.byKey(Key(key)))),
                  isFalse,
                  reason: key);
            }
          } else {
            expect(toolbar.width, greaterThan(toolbar.height));
            expect(scroll.scrollDirection, Axis.horizontal);
          }

          final tools = [
            for (final key in const [
              'viewerPreviousFractalButton',
              'viewerPlayButton',
              'viewerControlsButton',
              'viewerPaletteButton',
              'viewerRandomFractalFab',
              'viewerSaveShareButton',
              'viewerToolsButton',
            ])
              find.byKey(Key(key)),
          ];
          expect(find.byKey(const Key('viewerExportButton')), findsOneWidget);
          var previous = double.negativeInfinity;
          for (final tool in tools) {
            expect(tool, findsOneWidget);
            final center = tester.getCenter(tool);
            final offset = sideRail ? center.dy : center.dx;
            expect(offset, greaterThan(previous), reason: '$tool');
            previous = offset;
          }
          for (final tool in tools) {
            await tester.ensureVisible(tool);
            await tester.pumpAndSettle();
            expect(tool.hitTestable(), findsOneWidget);
            final rect = tester.getRect(tool);
            expect(rect.width, greaterThanOrEqualTo(largeTargets ? 56 : 48));
            expect(rect.height, greaterThanOrEqualTo(largeTargets ? 56 : 48));
          }
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('toolbar and More stay bounded on short viewports',
        (tester) async {
      // Simulate a short viewport (e.g. landscape phone / small web window)
      // where the stacked FAB column is taller than the available height.
      tester.view.physicalSize = const Size(400, 360);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      // The stacked column must not overflow its parent.
      expect(tester.takeException(), isNull);

      // The top-most quick-control FAB must stay within the viewport instead of
      // being pushed above the top edge (the pre-fix overflow symptom).
      final fullscreen =
          await revealMoreAction(tester, 'viewerFullscreenButton');
      expect(fullscreen, findsOneWidget);
      expect(tester.getRect(fullscreen).top, greaterThanOrEqualTo(0.0),
          reason: 'top FAB was pushed off the top of the viewport');

      // The scroll container is height-bounded (so it can actually scroll)
      // rather than expanding to its full natural content height.
      final column = find.byKey(const ValueKey('viewerFabColumn'));
      expect(column, findsOneWidget);
      expect(tester.getSize(column).height, lessThan(360.0),
          reason: 'FAB column is unbounded and cannot scroll');
    });

    testWidgets('random fractal FAB switches module with palette',
        (tester) async {
      // Keep a known flat default in the registry. Mix must skip it, leaving
      // Julia as the only eligible destination for the palette check.
      const ids = {'mandelbrot', 'julia', 'mix_half_2_3'};
      registry.modules.removeWhere((module) => !ids.contains(module.id));
      final publishedPalettes = <Object?>[];
      void recordPublishedPalette() {
        if (controller.module.id != 'mandelbrot') {
          publishedPalettes.add(controller.params['colorScheme']);
        }
      }

      try {
        await tester.pumpWidget(await buildTestWidget());
        await tester.pumpAndSettle(
          const Duration(milliseconds: 100),
          EnginePhase.sendSemanticsUpdate,
          const Duration(seconds: 5),
        );

        expect(controller.module.id, equals('mandelbrot'));
        controller.addListener(recordPublishedPalette);

        final randomButton =
            find.byKey(const ValueKey('viewerRandomFractalFab'));
        if (randomButton.evaluate().isEmpty)
          await revealMoreAction(tester, 'viewerRandomFractalFab');
        await tester.tap(randomButton);
        await tester.pumpAndSettle(
          const Duration(milliseconds: 100),
          EnginePhase.sendSemanticsUpdate,
          const Duration(seconds: 5),
        );

        expect(controller.module.id, equals('julia'));
        final paletteParam = controller.module.parameters.firstWhere(
          (param) => param.id == 'colorScheme',
        );
        final selectedPalette = controller.params['colorScheme'];
        expect(
          selectedPalette,
          isNot(paletteParam.defaultValue),
          reason: 'Random fractal must also choose a new palette',
        );
        expect(publishedPalettes, isNotEmpty);
        expect(
          publishedPalettes.first,
          selectedPalette,
          reason:
              'The first published frame must already use the chosen palette',
        );
        expect(
          publishedPalettes,
          everyElement(selectedPalette),
          reason: 'No intermediate default-palette frame may be published',
        );
        expect(tester.takeException(), isNull);
      } finally {
        // Clean up inside the widget fakeAsync scope, even if an assertion fails.
        controller.removeListener(recordPublishedPalette);
        historyProvider.cancelPendingRecord();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      }
    });

    testWidgets('random fractal FAB switches module without palette',
        (tester) async {
      registry.modules.removeWhere(
        (module) => module.id != 'mandelbrot' && module.id != 'perron_tree',
      );
      try {
        await tester.pumpWidget(await buildTestWidget());
        await tester.pumpAndSettle(
          const Duration(milliseconds: 100),
          EnginePhase.sendSemanticsUpdate,
          const Duration(seconds: 5),
        );

        expect(controller.module.id, equals('mandelbrot'));
        if (find
            .byKey(const ValueKey('viewerRandomFractalFab'))
            .evaluate()
            .isEmpty) await revealMoreAction(tester, 'viewerRandomFractalFab');
        await tester.tap(find.byKey(const ValueKey('viewerRandomFractalFab')));
        await tester.pumpAndSettle(
          const Duration(milliseconds: 100),
          EnginePhase.sendSemanticsUpdate,
          const Duration(seconds: 5),
        );

        expect(controller.module.id, equals('perron_tree'));
        expect(
          controller.module.parameters
              .where((param) => param.id == 'colorScheme'),
          isEmpty,
        );
        expect(controller.params, isNot(contains('colorScheme')));
        expect(tester.takeException(), isNull);
      } finally {
        historyProvider.cancelPendingRecord();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      }
    });

    testWidgets('camera FAB is not shown (feature removed)', (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.camera_rounded), findsNothing);
      // This value-provided fixture outlives the widget's fakeAsync scope.
      historyProvider.cancelPendingRecord();
    });

    testWidgets('fullscreen FAB collapses controls and restores them',
        (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      expect(
          find.byKey(const ValueKey('viewerControlsButton')), findsOneWidget);
      expect(find.byTooltip('Back'), findsNothing);
      expect(find.byKey(const Key('viewerStatusChip')), findsNothing);

      await tester
          .tap(await revealMoreAction(tester, 'viewerFullscreenButton'));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Exit fullscreen view'), findsOneWidget);
      expect(find.byTooltip('Back'), findsNothing);
      expect(find.byKey(const ValueKey('viewerControlsButton')), findsNothing);
      expect(find.byKey(const Key('viewerStatusChip')), findsNothing);

      await tester.tap(find.byTooltip('Exit fullscreen view'));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Back'), findsNothing);
      expect(
          find.byKey(const ValueKey('viewerControlsButton')), findsOneWidget);
      expect(find.byKey(const Key('viewerStatusChip')), findsNothing);
    });

    testWidgets('Android viewer hides the debug report FAB', (tester) async {
      final previousPlatform = debugDefaultTargetPlatformOverride;
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = previousPlatform);

      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      final tools = find.byKey(const ValueKey('viewerToolsButton'));
      await tester.ensureVisible(tools);
      await tester.tap(tools);
      await tester.pumpAndSettle();
      expect(
          find.byKey(const ValueKey('viewerReportFractalFab')), findsNothing);
      expect(find.byKey(const ValueKey('viewerExportButton')), findsOneWidget);
      debugDefaultTargetPlatformOverride = previousPlatform;
      // This value-provided fixture outlives the widget's fakeAsync scope.
      historyProvider.cancelPendingRecord();
    });

    testWidgets('quick save exports one screen PNG and offers to share it',
        (tester) async {
      tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));
      final gate = Completer<void>();
      addTearDown(() {
        if (!gate.isCompleted) gate.complete();
      });
      final exportService = _ScreenSizeExportService()..saveGate = gate;
      controller.setTransparentBackground(true);
      await tester
          .pumpWidget(await buildTestWidget(exportService: exportService));
      await tester.pumpAndSettle();

      final save = find.byKey(const ValueKey('viewerSaveShareButton'));
      final l10n = AppLocalizations.of(tester.element(save))!;
      await tester.tap(save);
      await tester.pump();

      await tester.pump(const Duration(milliseconds: 100));
      expect(exportService.exportCalls, 1);
      expect(exportService.exportOptions?.format, ExportFormat.png);
      expect(exportService.exportOptions?.resolution, ExportResolution.screen);
      expect(exportService.transparentBackgroundAtCapture, isFalse);
      final busySave = tester.widget<AppToolButton>(save);
      expect(busySave.onPressed, isNull);
      expect(busySave.onLongPress, isNull);
      await tester.tap(save, warnIfMissed: false);
      await tester.longPress(save, warnIfMissed: false);
      expect(exportService.exportCalls, 1);
      expect(
          find.byKey(const ValueKey('viewerOpenExportAction')), findsNothing);

      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text(l10n.exportSaved), findsOneWidget);
      expect(exportService.shareCalls, 0);
      final action = find.widgetWithText(SnackBarAction, l10n.actionShare);
      expect(action, findsOneWidget);
      await tester.tap(action);
      await tester.pumpAndSettle();
      expect(exportService.shareCalls, 1);
      expect(exportService.sharedResult, same(exportService.savedResult));
      expect(exportService.shareText,
          contains(controller.module.displayName(l10n)));
      final captionLink = exportService.shareText!.split('\n')[1];
      final data = DeepLinkService.parseIncomingLink(captionLink)!;
      expect(data.transparentBackground ?? false, isFalse);
      expect(controller.transparentBackground, isTrue);
      expect(exportService.exportCalls, 1);
    });

    for (final (size, accessibleNavigation) in const [
      (Size(360, 780), false),
      (Size(360, 780), true),
      (Size(914, 411), false),
    ]) {
      testWidgets(
          'quick save stays clear of the toolbar '
          '($size, accessible navigation: $accessibleNavigation)',
          (tester) async {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform, (_) async => null);
        addTearDown(() => tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null));
        final sideRail = size.width > size.height;
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        tester.view.viewPadding =
            FakeViewPadding(left: sideRail ? 44 : 0, right: sideRail ? 44 : 0);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetViewPadding);
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            FakeAccessibilityFeatures(
                accessibleNavigation: accessibleNavigation);
        addTearDown(
            tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
        final exportService = _ScreenSizeExportService();
        await tester.pumpWidget(await buildTestWidget(startAtCatalog: true));
        final navigator = tester.state<NavigatorState>(find.byType(Navigator));
        navigator.push(MaterialPageRoute<void>(
          builder: (_) => FractalViewerScreen(exportService: exportService),
        ));
        await tester.pumpAndSettle();

        final save = find.byKey(const ValueKey('viewerSaveShareButton'));
        final l10n = AppLocalizations.of(tester.element(save))!;
        await tester.ensureVisible(save);
        await tester.tap(save);
        await tester.pumpAndSettle();
        final notice = find.text(l10n.exportSaved);
        final surface = find
            .descendant(
              of: find.byType(SnackBar),
              matching: find.byType(Material),
            )
            .first;
        // FractalViewControls also owns layout space above its painted toolbar,
        // and SnackBar's outer bounds include the transparent margin.
        final toolbar = find.descendant(
          of: find.byType(FractalViewControls),
          matching: find.byKey(const ValueKey('viewerFabColumn')),
        );
        void expectNoticeClearOfToolbar() {
          expect(notice, findsOneWidget);
          final noticeRect = tester.getRect(surface);
          final toolbarRect = tester.getRect(toolbar);
          if (sideRail) {
            expect(noticeRect.left, greaterThanOrEqualTo(toolbarRect.right));
          } else {
            expect(noticeRect.bottom, lessThanOrEqualTo(toolbarRect.top));
          }
        }

        expectNoticeClearOfToolbar();
        if (accessibleNavigation) {
          await tester.pump(const Duration(seconds: 10));
          expectNoticeClearOfToolbar();
        }

        final before = controller.view;
        final edit = find.byKey(const ValueKey('viewerControlsButton'));
        await tester.ensureVisible(edit);
        await tester.tapAt(tester.getCenter(edit));
        await tester.pumpAndSettle();
        expect((controller.view.pan, controller.view.zoom),
            isNot((before.pan, before.zoom)));
        expect(exportService.shareCalls, 0);
        expect(notice, findsOneWidget);

        navigator.pop();
        await tester.pumpAndSettle();
        expect(find.text('Catalog route'), findsOneWidget);
        expect(notice, findsNothing);
      });
    }

    testWidgets('quick save reports a share failure after leaving the viewer',
        (tester) async {
      tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));
      final shareGate = Completer<void>();
      final exportService = _ScreenSizeExportService()
        ..failShare = true
        ..shareGate = shareGate;
      await tester.pumpWidget(await buildTestWidget(startAtCatalog: true));
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.push(MaterialPageRoute<void>(
        builder: (_) => FractalViewerScreen(exportService: exportService),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('viewerSaveShareButton')));
      await tester.pumpAndSettle();

      final action = find.byType(SnackBarAction);
      expect(action, findsOneWidget);
      final l10n = AppLocalizations.of(tester.element(action))!;
      await tester.tap(action);
      await tester.pumpAndSettle();
      expect(exportService.shareCalls, 1);
      expect(exportService.sharedResult, same(exportService.savedResult));

      navigator.pop();
      await tester.pumpAndSettle();
      expect(find.byType(FractalViewerScreen), findsNothing);
      expect(find.text(l10n.exportSavedShareFailed), findsNothing);
      shareGate.complete();
      await tester.pumpAndSettle();
      expect(find.text(l10n.exportSavedShareFailed), findsOneWidget);
    });

    for (final fromTools in [false, true]) {
      testWidgets(
          'quick save options open ${fromTools ? 'from Tools' : 'on hold'}',
          (tester) async {
        if (fromTools) {
          await tester.binding.setSurfaceSize(const Size(320, 225));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          tester.platformDispatcher.textScaleFactorTestValue = 3.0;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        }
        await tester.pumpWidget(await buildTestWidget(
          locale: Locale(fromTools ? 'es' : 'en'),
        ));
        await tester.pumpAndSettle();
        final save = find.byKey(const ValueKey('viewerSaveShareButton'));
        if (fromTools) {
          final row = await revealMoreAction(tester, 'viewerSaveShareOptions');
          expect(save, findsOneWidget);
          expect(row.hitTestable(), findsOneWidget);
          final l10n = AppLocalizations.of(tester.element(row))!;
          expect(find.text(l10n.viewerActionSectionSaveShare), findsOneWidget);
          await tester.tap(row);
        } else {
          await tester.longPress(save);
        }
        await tester.pumpAndSettle();
        for (final key in [
          'viewerOpenExportAction',
          'viewerShareLinkAction',
          'viewerShareImageAction',
        ]) {
          expect(find.byKey(ValueKey(key)), findsOneWidget);
        }
      });
    }

    testWidgets('quick save recovers when the directory picker fails',
        (tester) async {
      final exportService = _LooperExportService(pickerThrows: true);
      await tester
          .pumpWidget(await buildTestWidget(exportService: exportService));
      await tester.pumpAndSettle();
      final save = find.byKey(const ValueKey('viewerSaveShareButton'));
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text('Export failed: Bad state: picker unavailable'),
          findsOneWidget);
      expect(find.byType(SnackBarAction), findsNothing);
      expect(tester.widget<AppToolButton>(save).onPressed, isNotNull);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(exportService.pickerCalls, 2);
    });

    testWidgets('combined share and export FAB rejects share re-entry',
        (tester) async {
      final exportService = _LooperExportService(
        pickerDelay: const Duration(milliseconds: 250),
        pickerResult: false,
      );
      await tester
          .pumpWidget(await buildTestWidget(exportService: exportService));
      await tester.pumpAndSettle();

      final combined = find.byKey(const ValueKey('viewerExportButton'));
      await tester.longPress(combined);
      await tester.pumpAndSettle();
      await tapVisibleAction(tester, 'viewerShareImageAction');
      await tester.pump();

      final combinedGesture = tester.widget<GestureDetector>(find.descendant(
        of: combined,
        matching: find.byType(GestureDetector),
      ));
      expect(combinedGesture.onTap, isNull);
      await tester.tap(combined, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      expect(exportService.pickerCalls, 1);
    });

    testWidgets('image caption and share sheet carry the same viewer state',
        (tester) async {
      final exportService = _ScreenSizeExportService();
      controller
        ..updateZoom(2)
        ..setRotationLocked(true)
        ..setGlowEnabled(true)
        ..setGlowSigma(1.5)
        ..setGlowIntensity(0.5)
        ..setFluidModeEnabled(true)
        ..setFluidStrength(1.4)
        ..setKaleidoscopeEnabled(true)
        ..setKaleidoscopeSectors(12)
        ..setKaleidoscopeMirror(false)
        ..setKaleidoscopeRotation(0.25)
        ..setKaleidoscopeMirrorMode(2);
      await tester
          .pumpWidget(await buildTestWidget(exportService: exportService));
      await tester.pumpAndSettle();

      final saveShare = find.byKey(const ValueKey('viewerSaveShareButton'));
      await tester.longPress(saveShare);
      await tester.pumpAndSettle();
      await tapVisibleAction(tester, 'viewerShareLinkAction');
      await tester.pumpAndSettle();
      final sheet = find.byType(ShareSheet);
      final viewerUri = tester.widget<ShareSheet>(sheet).uri;
      Navigator.of(tester.element(sheet)).pop();
      await tester.pumpAndSettle();

      await tester.longPress(saveShare);
      await tester.pumpAndSettle();
      await tapVisibleAction(tester, 'viewerShareImageAction');
      await tester.pumpAndSettle();
      expect(exportService.shareCalls, 1);
      final captionLink = exportService.shareText!.split('\n')[1];
      final viewer = DeepLinkService.parseIncomingLink(viewerUri.toString())!;
      final image = DeepLinkService.parseIncomingLink(captionLink)!;
      expect(viewer.fluidModeEnabled, isTrue);
      expect(viewer.fluidStrength, 1.4);
      expect(image.fluidModeEnabled, viewer.fluidModeEnabled);
      expect(image.fluidStrength, viewer.fluidStrength);
      expect(image.type, viewer.type);
      expect(image.zoom, viewer.zoom);
      expect(image.x, viewer.x);
      expect(image.y, viewer.y);
      expect(image.rotX, viewer.rotX);
      expect(image.rotY, viewer.rotY);
      expect(image.rotZ, viewer.rotZ);
      expect(image.iterations, viewer.iterations);
      expect(image.bailout, viewer.bailout);
      expect(image.colorScheme, viewer.colorScheme);
      expect(image.power, viewer.power);
      expect(image.juliaX, viewer.juliaX);
      expect(image.juliaY, viewer.juliaY);
      expect(image.extraParams, viewer.extraParams);
      expect(image.transparentBackground, viewer.transparentBackground);
      expect(image.rotationLocked, viewer.rotationLocked);
      expect(image.glowEnabled, viewer.glowEnabled);
      expect(image.glowSigma, viewer.glowSigma);
      expect(image.glowIntensity, viewer.glowIntensity);
      expect(image.kaleidoscopeEnabled, viewer.kaleidoscopeEnabled);
      expect(image.kaleidoscopeSectors, viewer.kaleidoscopeSectors);
      expect(image.kaleidoscopeMirror, viewer.kaleidoscopeMirror);
      expect(image.kaleidoscopeRotation, viewer.kaleidoscopeRotation);
      expect(image.kaleidoscopeMirrorMode, viewer.kaleidoscopeMirrorMode);
      expect(captionLink, viewerUri.toString());
      historyProvider.cancelPendingRecord();
    });

    testWidgets('screen export receives the view physical pixel dimensions',
        (tester) async {
      tester.view.devicePixelRatio = 2.625;
      tester.view.physicalSize = const Size(1080, 1920);
      addTearDown(tester.view.reset);
      final exportService = _ScreenSizeExportService();

      await tester
          .pumpWidget(await buildTestWidget(exportService: exportService));
      await tester.pumpAndSettle();
      await tester.longPress(find.byKey(const ValueKey('viewerExportButton')));
      await tester.pumpAndSettle();
      await tapVisibleAction(tester, 'viewerOpenExportAction');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('exportSaveButton')));
      await tester.pumpAndSettle();

      expect(exportService.logicalWidth, closeTo(1080 / 2.625, 0.001));
      expect(exportService.logicalHeight, closeTo(1920 / 2.625, 0.001));
      expect(exportService.physicalScreenWidth, 1080);
      expect(exportService.physicalScreenHeight, 1920);
    });

    Future<void> submitCustomImageExport(
        WidgetTester tester, String width, String height) async {
      await tester.longPress(find.byKey(const ValueKey('viewerExportButton')));
      await tester.pumpAndSettle();
      await tapVisibleAction(tester, 'viewerOpenExportAction');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Customize'));
      await tester.pumpAndSettle();
      final scrollable = find
          .descendant(
            of: find.byType(ExportOptionsSheet),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(find.text('Custom'), 100,
          scrollable: scrollable);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Custom').hitTestable());
      await tester.pumpAndSettle();
      for (final (label, value) in [('Width', width), ('Height', height)]) {
        final field = find.widgetWithText(TextField, label);
        await tester.scrollUntilVisible(field, 100, scrollable: scrollable);
        await tester.pumpAndSettle();
        await tester.enterText(field, value);
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byKey(const ValueKey('exportSaveButton')));
      await tester.pumpAndSettle();
    }

    testWidgets(
        'oversized custom export shows the size error before the picker or capture',
        (tester) async {
      final exportService = _CountingCaptureExportService();
      await tester
          .pumpWidget(await buildTestWidget(exportService: exportService));
      await tester.pumpAndSettle();

      await submitCustomImageExport(tester, '10000', '10000');

      expect(
        find.textContaining('Export is too large: 10000×10000 exceeds '
            '${ExportSizePolicy.maxPixelCount} pixels.'),
        findsOneWidget,
      );
      expect(exportService.pickerCalls, 0);
      expect(exportService.captures, 0);
    });

    testWidgets('PNG fallback caps the capture for a wide custom export',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(412, 915);
      addTearDown(tester.view.reset);
      final exportService = _FallbackScreenSizeExportService();
      await tester
          .pumpWidget(await buildTestWidget(exportService: exportService));
      await tester.pumpAndSettle();

      await submitCustomImageExport(tester, '4096', '1024');

      final ratio = exportService.capturedPixelRatio!;
      expect((412 * ratio).ceil() * (915 * ratio).ceil(),
          lessThanOrEqualTo(ExportSizePolicy.maxPixelCount));
      expect(exportService.resizedDimensions, (4096, 1024));
    });

    testWidgets('fallback screen export keeps the physical pixel dimensions',
        (tester) async {
      tester.view.devicePixelRatio = 2.625;
      tester.view.physicalSize = const Size(1080, 1920);
      addTearDown(tester.view.reset);
      final exportService = _FallbackScreenSizeExportService();

      await tester
          .pumpWidget(await buildTestWidget(exportService: exportService));
      await tester.pumpAndSettle();
      await tester.longPress(find.byKey(const ValueKey('viewerExportButton')));
      await tester.pumpAndSettle();
      await tapVisibleAction(tester, 'viewerOpenExportAction');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('exportSaveButton')));
      await tester.pumpAndSettle();

      expect(exportService.capturedPixelRatio, closeTo(2.625, 0.0001));
      expect(exportService.resizedDimensions, (1080, 1920));
    });

    testWidgets('PNG fallback passes cancellation through its save boundary',
        (tester) async {
      final exportService = _CommitBoundaryExportService(forceFallback: true);
      await tester
          .pumpWidget(await buildTestWidget(exportService: exportService));
      await tester.pumpAndSettle();
      await tester.longPress(find.byKey(const ValueKey('viewerExportButton')));
      await tester.pumpAndSettle();
      await tapVisibleAction(tester, 'viewerOpenExportAction');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('exportSaveButton')));
      await tester.pumpAndSettle();

      expect(exportService.saveToken, isNotNull);
      expect(exportService.saveToken!.isCancelled, isTrue);
      expect(find.textContaining('Export saved'), findsNothing);
    });

    testWidgets(
        'native committed image keeps saved feedback after cancellation',
        (tester) async {
      tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));
      final exportService = _CommitBoundaryExportService(forceFallback: false);
      await tester
          .pumpWidget(await buildTestWidget(exportService: exportService));
      await tester.pumpAndSettle();
      await tester.longPress(find.byKey(const ValueKey('viewerExportButton')));
      await tester.pumpAndSettle();
      await tapVisibleAction(tester, 'viewerOpenExportAction');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('exportSaveButton')));
      await tester.pumpAndSettle();

      expect(find.textContaining('Export saved'), findsOneWidget);
    });

    testWidgets('Save reports that the PNG is only in the app folder',
        (tester) async {
      tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));
      await tester.pumpWidget(await buildTestWidget(
        exportService: _ScreenSizeExportService(galleryCopyFailed: true),
      ));
      await tester.pumpAndSettle();
      await tester.longPress(find.byKey(const ValueKey('viewerExportButton')));
      await tester.pumpAndSettle();
      await tapVisibleAction(tester, 'viewerOpenExportAction');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('exportSaveButton')));
      await tester.pumpAndSettle();

      expect(find.text('Saved in the app folder only.'), findsOneWidget);
      expect(find.text('Export saved'), findsNothing);
    });

    testWidgets('cancelled image export never starts the PNG fallback',
        (tester) async {
      final exportService = _CancelledExportService();

      await tester
          .pumpWidget(await buildTestWidget(exportService: exportService));
      await tester.pumpAndSettle();
      await tester.longPress(find.byKey(const ValueKey('viewerExportButton')));
      await tester.pumpAndSettle();
      await tapVisibleAction(tester, 'viewerOpenExportAction');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('exportSaveButton')));
      await tester.pumpAndSettle();

      expect(exportService.fallbackCaptures, 0);
    });

    testWidgets(
        'ordinary failure fallback retains the image lease and honours Back cancellation',
        (tester) async {
      final coordinator = ExportCoordinator();
      final exportService = _BlockingFallbackExportService(coordinator);

      await tester
          .pumpWidget(await buildTestWidget(exportService: exportService));
      await tester.pumpAndSettle();
      await tester.longPress(find.byKey(const ValueKey('viewerExportButton')));
      await tester.pumpAndSettle();
      await tapVisibleAction(tester, 'viewerOpenExportAction');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('exportSaveButton')));
      await tester.pump();
      await exportService.fallbackStarted.future;

      expect(coordinator.activeKind, ExportKind.image);
      await expectLater(
        coordinator.run(ExportKind.video, (_) async => 1),
        throwsA(isA<ExportBusyException>()),
      );

      await tester.binding.handlePopRoute();
      exportService.releaseFallbackCapture.complete();
      await tester.pumpAndSettle();

      expect(coordinator.isBusy, isFalse);
      expect(exportService.resizeCalls, 0);
      expect(exportService.saveCalls, 0);
      expect(find.byKey(const Key('fractalViewerRoot')), findsOneWidget);
    });

    testWidgets('publication retains the image lease and honours cancellation',
        (tester) async {
      final coordinator = ExportCoordinator();
      final exportService = _BlockingPublicationExportService(coordinator);

      await tester
          .pumpWidget(await buildTestWidget(exportService: exportService));
      await tester.pumpAndSettle();
      await tester.longPress(find.byKey(const ValueKey('viewerExportButton')));
      await tester.pumpAndSettle();
      await tapVisibleAction(tester, 'viewerOpenExportAction');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('exportSaveButton')));
      await tester.pump();
      await exportService.publicationStarted.future;

      expect(coordinator.activeKind, ExportKind.image);
      await expectLater(
        coordinator.run(ExportKind.video, (_) async => 1),
        throwsA(isA<ExportBusyException>()),
      );

      await tester.binding.handlePopRoute();
      exportService.releasePublication.complete();
      await tester.pumpAndSettle();

      expect(coordinator.isBusy, isFalse);
      expect(find.byKey(const Key('fractalViewerRoot')), findsOneWidget);
    });

    Future<void> openWallpaperOptions(
      WidgetTester tester,
      ExportService exportService,
      WallpaperService wallpaperService,
    ) async {
      await tester.pumpWidget(await buildTestWidget(
        exportService: exportService,
        wallpaperService: wallpaperService,
      ));
      await tester.pumpAndSettle();
      await tester.longPress(find.byKey(const ValueKey('viewerExportButton')));
      await tester.pumpAndSettle();
      await tapVisibleAction(tester, 'viewerOpenExportAction');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('exportWallpaperButton')));
      await tester.pumpAndSettle();
    }

    testWidgets('applying an optimized wallpaper finishes with the real worker',
        (tester) async {
      tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));
      final exportService = _BlockingWallpaperExportService();
      final wallpaperService = _BlockingWallpaperService();

      await tester.binding.setSurfaceSize(const Size(800, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      wallpaperService.releasePublication.complete();
      await openWallpaperOptions(tester, exportService, wallpaperService);
      final lockOptimized = find.text('Lock optimized');
      expect(lockOptimized.hitTestable(), findsOneWidget);
      await tester.tap(lockOptimized);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply'));
      await tester.pump();
      for (var attempt = 0;
          attempt < 100 && exportService.coordinator.isBusy;
          attempt++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();

      expect(exportService.saveCalls, 1);
      expect(exportService.coordinator.isBusy, isFalse);
      expect(find.text('Wallpaper ready'), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('Cancel during wallpaper styling prevents copy and publication',
        (tester) async {
      final worker = _InlineTestExportWorker(waitForCancel: true);
      final exportService = _BlockingWallpaperExportService(worker: worker);
      final wallpaperService = _BlockingWallpaperService();
      // Do not leave the platform stand-in pending if styling is bypassed.
      wallpaperService.releasePublication.complete();

      await openWallpaperOptions(tester, exportService, wallpaperService);
      await tester.tap(find.text('Apply'));
      await tester.pump();
      final cancel = find.byKey(const ValueKey('cancelActiveExportButton'));

      expect(worker.token, isNotNull);
      expect(exportService.coordinator.activeKind, ExportKind.image);
      await expectLater(
        exportService.coordinator.run(ExportKind.video, (_) async => 1),
        throwsA(isA<ExportBusyException>()),
      );
      expect(cancel.hitTestable(), findsOneWidget);
      await tester.tap(cancel);
      await tester.pumpAndSettle();

      expect(worker.token!.isCancelled, isTrue);
      expect(exportService.saveCalls, 0);
      expect(wallpaperService.publicationStarted.isCompleted, isFalse);
      expect(exportService.coordinator.isBusy, isFalse);
      expect(cancel, findsNothing);
      expect(find.byKey(const Key('fractalViewerRoot')), findsOneWidget);
      expect(find.text('Wallpaper ready'), findsNothing);
      expect(find.textContaining('Couldn’t apply wallpaper'), findsNothing);
      expect(tester.takeException(), isNull);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets(
        'wallpaper persistence and publication retain the image lease and cancel',
        (tester) async {
      final exportService =
          _BlockingWallpaperExportService(worker: _InlineTestExportWorker());
      final wallpaperService = _BlockingWallpaperService();

      await openWallpaperOptions(tester, exportService, wallpaperService);
      await tester.tap(find.text('Apply'));
      await tester.pump();
      expect(wallpaperService.publicationStarted.isCompleted, isTrue);

      expect(exportService.saveCalls, 1);
      expect(exportService.coordinator.activeKind, ExportKind.image);
      await expectLater(
        exportService.coordinator.run(ExportKind.video, (_) async => 1),
        throwsA(isA<ExportBusyException>()),
      );

      await tester.binding.handlePopRoute();
      wallpaperService.releasePublication.complete();
      await tester.pumpAndSettle();
      expect(exportService.coordinator.isBusy, isFalse);
      expect(find.text('Wallpaper ready'), findsNothing);
      expect(find.byKey(const Key('fractalViewerRoot')), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('system Back cancels an active image export before route pop',
        (tester) async {
      final exportService = _BlockingExportService();

      await tester
          .pumpWidget(await buildTestWidget(exportService: exportService));
      await tester.pumpAndSettle();
      await tester.longPress(find.byKey(const ValueKey('viewerExportButton')));
      await tester.pumpAndSettle();
      await tapVisibleAction(tester, 'viewerOpenExportAction');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('exportSaveButton')));
      await tester.pump();

      expect(exportService.coordinator.isBusy, isTrue);
      expect(find.byKey(const Key('fractalViewerRoot')), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(exportService.coordinator.isBusy, isFalse);
      expect(find.byKey(const Key('fractalViewerRoot')), findsOneWidget);
    });

    testWidgets('performance family route hides core viewer chrome',
        (tester) async {
      await tester.pumpWidget(
        await buildTestWidget(catalogFamily: CatalogFamily.performance),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('fractalTestSurface')), findsOneWidget);
      expect(
          find.byKey(const ValueKey('viewerRandomFractalFab')), findsNothing);
      expect(find.byKey(const ValueKey('viewerRandomOptionsAction')),
          findsNothing);
      expect(find.byKey(const ValueKey('viewerPlayButton')), findsNothing);
      expect(find.byTooltip('Randomize parameters'), findsNothing);
      expect(find.text('Mandelbrot'), findsNothing);

      historyProvider.cancelPendingRecord();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
    });

    testWidgets('displays fractal renderer surface', (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      // Test surface is rendered in test mode
      expect(find.byKey(const Key('fractalTestSurface')), findsOneWidget);
      // This value-provided fixture outlives the widget's fakeAsync scope.
      historyProvider.cancelPendingRecord();
    });

    testWidgets('updates title when module changes', (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      expect(find.text('Mandelbrot'), findsOneWidget);

      controller.selectModule(registry.byId('julia'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 700));

      expect(find.text('Julia'), findsOneWidget);
    });

    testWidgets('displays Julia module correctly', (tester) async {
      controller.selectModule(registry.byId('julia'));
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      expect(find.text('Julia'), findsOneWidget);
      // This value-provided fixture outlives the widget's fakeAsync scope.
      historyProvider.cancelPendingRecord();
    });

    testWidgets('displays Burning Ship module correctly', (tester) async {
      controller.selectModule(registry.byId('burning_ship'));
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      expect(find.text('Burning Ship'), findsOneWidget);
      // This value-provided fixture outlives the widget's fakeAsync scope.
      historyProvider.cancelPendingRecord();
    });

    testWidgets('displays Phoenix module correctly', (tester) async {
      controller.selectModule(registry.byId('phoenix'));
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      expect(find.text('Phoenix'), findsOneWidget);
      // This value-provided fixture outlives the widget's fakeAsync scope.
      historyProvider.cancelPendingRecord();
    });

    testWidgets('displays Mandelbulb module correctly', (tester) async {
      controller.selectModule(registry.byId('mandelbulb'));
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      expect(find.text('Mandelbulb'), findsOneWidget);
      // This value-provided fixture outlives the widget's fakeAsync scope.
      historyProvider.cancelPendingRecord();
    });

    testWidgets('controls FAB is shown', (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      expect(
          find.byKey(const ValueKey('viewerControlsButton')), findsOneWidget);
      historyProvider.cancelPendingRecord();
    });

    // ADR 0007: a quick press on Edit randomizes; hold opens Controls.
    testWidgets('Edit tap randomizes and Edit hold opens Controls',
        (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();
      final before = controller.view;
      final edit = find.byKey(const ValueKey('viewerControlsButton'));

      try {
        await tester.tap(edit);
        await tester.pumpAndSettle();

        expect(find.byType(FractalControlsHud), findsNothing);
        expect((controller.view.pan, controller.view.zoom),
            isNot((before.pan, before.zoom)));

        await tester.longPress(edit);
        await tester.pumpAndSettle();

        expect(find.byType(FractalControlsHud), findsOneWidget);
      } finally {
        // The randomize tap queues a history-record debounce timer.
        await tester.pump(const Duration(milliseconds: 400));
        historyProvider.cancelPendingRecord();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
      }
    });

    testWidgets(
        'Random parameters keeps HUD closed and Tools still opens Controls',
        (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      await tester
          .tap(await revealMoreAction(tester, 'viewerRandomOptionsAction'));
      await tester.pumpAndSettle();
      final params = find.byKey(const ValueKey('randomOption_params'));
      await tester.ensureVisible(params);
      await tester.tap(params);
      await tester.pumpAndSettle();
      expect(find.byType(FractalControlsHud), findsNothing);

      await tester
          .tap(await revealMoreAction(tester, 'viewerEditParametersAction'));
      await tester.pumpAndSettle();

      expect(find.byType(FractalControlsHud), findsOneWidget);

      // The randomize tap queues a history-record debounce timer; drain it so
      // the test harness does not see a pending timer at teardown.
      await tester.pump(const Duration(milliseconds: 400));
      historyProvider.cancelPendingRecord();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
    });

    testWidgets('controls HUD supports modules without core params',
        (tester) async {
      controller.selectModule(registry.byId('test_minimal'));
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      await tester
          .longPress(find.byKey(const ValueKey('viewerControlsButton')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(FractalControlsHud), findsOneWidget);
      expect(find.text('Transparent background'), findsNothing);
      expect(find.text('Iterations'), findsNothing);
      expect(find.text('Bailout'), findsNothing);
    });

    testWidgets('keyboard arrow keys pan view', (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      final initialX = controller.view.pan.x;
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));

      expect(controller.view.pan.x, greaterThan(initialX));
    });

    testWidgets('keyboard plus and minus keys adjust zoom', (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      final initialZoom = controller.view.zoom;
      await tester.sendKeyDownEvent(LogicalKeyboardKey.equal);
      await tester.pump();
      final zoomedIn = controller.view.zoom;

      expect(zoomedIn, greaterThan(initialZoom));

      await tester.sendKeyDownEvent(LogicalKeyboardKey.minus);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));

      expect(controller.view.zoom, lessThan(zoomedIn));
    });

    testWidgets('keyboard R keeps the neutral reset for unlisted 2D modules',
        (tester) async {
      controller.selectModule(registry.byId('julia'), animate: false);
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      controller.updatePan(Vector2(0.5, -0.25));
      controller.updateZoom(4.0);
      await tester.pump();

      expect(controller.view.zoom, equals(4.0));

      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyR);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));

      expect(controller.view.zoom, equals(1.0));
      expect(controller.view.pan.x, equals(0.0));
      expect(controller.view.pan.y, equals(0.0));
    });

    testWidgets(
        'keyboard arrow keys pan in screen-relative direction on a rotated '
        'view', (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();

      // A 90-degree view rotation swaps which world axis "screen-right"
      // maps to. Pressing the right arrow must still pan the *screen*
      // rightward, i.e. follow the rotation, not silently move along the
      // unrotated world x-axis (regression: pans in the wrong direction
      // once the view is rotated).
      controller.updateRotation(Vector3(0, 0, math.pi / 2));
      final initialPan = controller.view.pan;
      await tester.pump();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));

      expect(controller.view.pan.x, closeTo(initialPan.x, 1e-9));
      expect(controller.view.pan.y, lessThan(initialPan.y));
    });

    testWidgets('looper sheet preview pauses running auto-explore',
        (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();
      final service = tester
          .element(find.byType(FractalViewControls))
          .read<AutoExploreService>();
      service.start();
      await tester.pump();
      expect(service.isExploring, isTrue);
      expect(service.isPaused, isFalse);

      // Auto-explore keeps running behind the editor until preview begins.
      await tester.longPress(find.byKey(const ValueKey('viewerPlayButton')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      final looper =
          tester.widget<LooperSheet>(find.byType(LooperSheet)).controller;
      await tester.tap(find.byKey(const ValueKey('looperSetAButton')));
      controller.updateZoom(2);
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('looperSetBButton')));
      await tester.pump();
      expect(looper.canLoop, isTrue);
      expect(service.isPaused, isFalse);

      final preview = find.byKey(const ValueKey('looperPreviewButton'));
      await tester.ensureVisible(preview);
      await tester.pump();
      await tester.tap(preview);
      await tester.pump();

      expect(looper.isPlaying, isTrue);
      expect(service.isExploring, isTrue);
      expect(service.isPaused, isTrue,
          reason: 'only one motion driver may write the camera');

      looper.stop();
      service.stop();
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('seamless GIF requires confirmation before the picker',
        (tester) async {
      final exportService = _LooperExportService();
      controller.selectModule(registry.byId('mandelbrot'), animate: false);
      await tester
          .pumpWidget(await buildTestWidget(exportService: exportService));
      await tester.pumpAndSettle();
      final viewer = tester
          .state<FractalViewerRouteState>(find.byType(FractalViewerScreen));
      await tester.longPress(find.byKey(const ValueKey('viewerPlayButton')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Seamless zoom'));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('looperSetAButton')));
      controller.updateZoom(controller.view.zoom * 2);
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('looperSetBButton')));
      await tester.pumpAndSettle();
      await tapVisibleAction(tester, 'looperExportGifButton');
      await tester.pumpAndSettle();

      final confirmation = find.byType(VideoExportSheet);
      expect(confirmation, findsOneWidget);
      expect(find.text('GIF · 6s · Repeats forever'), findsOneWidget);
      expect(viewer.isNavigationBlocked, isTrue);
      expect(exportService.pickerCalls, 0);
      Navigator.of(tester.element(confirmation)).pop();
      await tester.pumpAndSettle();

      expect(viewer.isNavigationBlocked, isFalse);
      expect(find.byType(LooperSheet), findsOneWidget);
      expect(exportService.pickerCalls, 0);
      historyProvider.cancelPendingRecord();
      await tester.pumpWidget(const SizedBox.shrink());
    });

    Future<double> exportLooper(
      WidgetTester tester,
      _LooperExportService exportService, {
      bool previewBeforeExport = false,
      bool settleAfterExport = true,
      int extraPoints = 0,
      VoidCallback? afterPointA,
    }) async {
      await tester.pumpWidget(await buildTestWidget(
        locale: const Locale('es'),
        exportService: exportService,
      ));
      await tester.pumpAndSettle();

      await tester.longPress(find.byKey(const ValueKey('viewerPlayButton')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('looperSetAButton')));
      afterPointA?.call();
      controller.updateZoom(2);
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('looperSetBButton')));
      await tester.pump();
      for (var i = 0; i < extraPoints; i++) {
        tester
            .widget<LooperSheet>(find.byType(LooperSheet))
            .controller
            .addPointFromCurrent();
        await tester.pump();
      }
      final duration = find.byKey(const ValueKey('looperDurationSlider'));
      await tester.ensureVisible(duration);
      await tester.pump();
      await tester.drag(duration, const Offset(-500, 0));
      await tester.pump();
      if (previewBeforeExport) {
        await tapVisibleAction(tester, 'looperPreviewButton');
        await tester.pump();
      }
      final export = find.byKey(const ValueKey('looperExportGifButton'));
      await tester.ensureVisible(export);
      await tester.pump();
      final zoomAtExport = controller.view.zoom;
      await tester.tap(export);
      expect(exportService.pickerCalls, 1,
          reason: 'the GIF export must reach the directory picker');
      await tester.pump();
      expect(find.byType(LooperSheet), findsNothing);
      if (settleAfterExport) await tester.pumpAndSettle();
      return zoomAtExport;
    }

    testWidgets(
        'random looper points preview and export the exact captured plan frames',
        (tester) async {
      late LooperController looper;
      final exportService = _LooperExportService(
        cameraController: controller,
        onCapture: () {
          expect(looper.canRandomizePoints, isFalse);
          expect(looper.randomizePoint(0), isFalse);
          expect(looper.addRandomPoint(), isFalse);
        },
      );
      await tester
          .pumpWidget(await buildTestWidget(exportService: exportService));
      await tester.pumpAndSettle();
      await tester.longPress(find.byKey(const ValueKey('viewerPlayButton')));
      await tester.pumpAndSettle();

      looper = tester.widget<LooperSheet>(find.byType(LooperSheet)).controller;
      final viewerBeforeA = controller.view;
      await tester.tap(find.byKey(const ValueKey('looperRandomizeAButton')));
      await tester.pump();
      expect(looper.points, hasLength(1));
      expect(controller.view.zoom, viewerBeforeA.zoom);
      expect(controller.view.pan.x, viewerBeforeA.pan.x);
      expect(controller.view.pan.y, viewerBeforeA.pan.y);

      await tester.tap(find.byKey(const ValueKey('looperRandomizeBButton')));
      await tester.pump();
      await tester
          .tap(find.byKey(const ValueKey('looperAddRandomPointButton')));
      await tester.pump();

      final plan = looper.plan!;
      final generatedPoints = List.of(looper.points);
      expect(generatedPoints, hasLength(3));
      expect(looper.duration, plan.duration);
      for (var i = 0; i < generatedPoints.length; i++) {
        expect(plan.points[i], same(generatedPoints[i]));
      }
      final preview = find.byKey(const ValueKey('looperPreviewButton'));
      await tester.ensureVisible(preview);
      await tester.pump();
      await tester.tap(preview);
      await tester.pump(const Duration(milliseconds: 330));
      expect(looper.isPlaying, isTrue);
      expect(_cameraBytes(controller.view),
          _cameraBytes(plan.stateAtPhase(330 / 6000).view));
      for (var i = 0; i < generatedPoints.length; i++) {
        expect(looper.points[i], same(generatedPoints[i]));
      }
      await tester.tap(preview);
      await tester.pump();

      await tapVisibleAction(tester, 'looperExportGifButton');
      await tester.pumpAndSettle();

      expect(exportService.coordinator.isBusy, isFalse);
      expect(exportService.capturedCameraViews, hasLength(plan.frameCount));
      for (var i = 0; i < plan.frameCount; i++) {
        final expected = plan.stateAtFrame(i).view;
        final captured = exportService.capturedCameraViews[i];
        expect(captured.zoom, closeTo(expected.zoom, 1e-9), reason: 'frame $i');
        expect(captured.pan.x, closeTo(expected.pan.x, 1e-9),
            reason: 'frame $i');
        expect(captured.pan.y, closeTo(expected.pan.y, 1e-9),
            reason: 'frame $i');
      }
      final gif = img.decodeGif(exportService.savedBytes!)!;
      expect(gif.numFrames, 48);
      expect(gif.width, 16);
      expect(gif.height, 24);
      for (var i = 0; i < gif.numFrames; i++) {
        final decoded = Uint8List(48);
        for (var bit = 0; bit < 384; bit++) {
          final pixel = gif.frames[i].getPixel(bit % 16, bit ~/ 16);
          expect(pixel.r.toInt(), anyOf(0, 255));
          if (pixel.r == 255) decoded[bit ~/ 8] |= 1 << (bit % 8);
        }
        expect(decoded, _cameraBytes(plan.stateAtFrame(i).view),
            reason: 'decoded camera bits of GIF frame $i');
        expect(_cameraBytes(exportService.capturedCameraViews[i]), decoded);
        expect(gif.frames[i].frameDuration, 120);
      }
      historyProvider.cancelPendingRecord();
    });

    testWidgets('looper export localizes feedback and shares keyframe A',
        (tester) async {
      controller
        ..selectModule(registry.byId('kaleidoscope_basic'), animate: false)
        ..setKaleidoscopeSectors(12)
        ..setKaleidoscopeMirrorMode(2)
        ..setFluidModeEnabled(true)
        ..setFluidStrength(1.4);
      final frameKaleidoscope = <(int, int)>[];
      final exportService = _LooperExportService(onCapture: () {
        frameKaleidoscope.add((
          controller.kaleidoscopeSectors,
          controller.kaleidoscopeMirrorMode,
        ));
      });
      final viewA = controller.view;
      final paramsA = controller.params;
      final zoomAtExport = await exportLooper(tester, exportService,
          afterPointA: () => controller.updateParam('bailout', 5.0));
      expect(zoomAtExport, isNot(viewA.zoom));

      expect(exportService.saveCalls, 1);
      final gif = img.decodeGif(exportService.savedBytes!);
      expect(gif, isNotNull);
      expect(gif!.numFrames, 8);
      expect(gif.frames.every((frame) => frame.frameDuration == 120), isTrue);
      expect(find.text('GIF en bucle exportado'), findsOneWidget);
      expect(find.text('Looper GIF exported'), findsNothing);
      final sharedUrl = exportService.sharedText!
          .split('\n')
          .firstWhere((line) => line.startsWith('https://'));
      final data = DeepLinkService.parseIncomingLink(sharedUrl)!;
      expect(data.toViewState().zoom, closeTo(viewA.zoom, viewA.zoom * 5e-7));
      expect((data.toViewState().pan - viewA.pan).length,
          lessThan(0.01 / (viewA.zoom * 4096)));
      expect(data.toViewState().rotation, viewA.rotation);
      final loop = data.loop!;
      expect(loop.duration, const Duration(seconds: 1));
      expect(loop.points, hasLength(2));
      expect(loop.points.first.view.zoom, data.toViewState().zoom);
      expect(loop.points.last.view.zoom, 2);
      expect(loop.points.last.params['bailout'], 5);
      expect(controller.params['bailout'], 5);
      expect(loop.points.first.params.keys, unorderedEquals(paramsA.keys));
      for (final entry in paramsA.entries) {
        final value = entry.value;
        expect(loop.points.first.params[entry.key],
            value is double ? closeTo(value, value.abs() * 5e-12) : value);
      }
      expect(data.fluidModeEnabled, isTrue);
      expect(data.fluidStrength, 1.4);
      expect(data.kaleidoscopeSectors, 12);
      expect(data.kaleidoscopeMirrorMode, 2);
      expect(frameKaleidoscope, List.filled(gif.numFrames, (12, 2)));
      expect(controller.kaleidoscopeSectors, 12);
      expect(controller.kaleidoscopeMirrorMode, 2);
      historyProvider.cancelPendingRecord();
    });

    testWidgets('an oversized GIF loop caption explains the omitted loop',
        (tester) async {
      final exportService = _LooperExportService();
      await exportLooper(tester, exportService, extraPoints: 7);

      expect(exportService.saveCalls, 1);
      expect(exportService.sharedText!.split('\n').last,
          'El bucle era demasiado grande para el enlace.');
      final data = DeepLinkService.parseIncomingLink(
          exportService.sharedText!.split('\n')[1])!;
      expect(data.loop, isNull);
      historyProvider.cancelPendingRecord();
    });

    testWidgets('looper reports an app-only copy even when sharing opens',
        (tester) async {
      final exportService = _LooperExportService(galleryCopyFailed: true);
      await exportLooper(tester, exportService);

      expect(exportService.saveCalls, 1);
      expect(exportService.sharedText, isNotNull);
      expect(find.text('Guardado solo en la carpeta de la aplicación.'),
          findsOneWidget);
      expect(find.text('GIF en bucle exportado'), findsNothing);
      historyProvider.cancelPendingRecord();
    });

    testWidgets('looper GIF caps its longest side at 480 pixels',
        (tester) async {
      final exportService = _LooperExportService(
        captureWidth: 600,
        captureHeight: 1000,
      );
      await exportLooper(tester, exportService);

      expect(exportService.saveCalls, 1,
          reason: 'the resized GIF must be saved');
      final gif = img.decodeGif(exportService.savedBytes!)!;
      expect(gif.width, 288);
      expect(gif.height, 480);
      historyProvider.cancelPendingRecord();
    });

    testWidgets('looper keeps a completed save when sharing fails',
        (tester) async {
      final exportService = _LooperExportService(shareThrows: true);
      await exportLooper(tester, exportService);

      expect(exportService.saveCalls, 1);
      expect(
        find.text(
          'GIF en bucle guardado. No se abrió compartir; comparte el archivo guardado manualmente.',
        ),
        findsOneWidget,
      );
      historyProvider.cancelPendingRecord();
    });

    testWidgets('looper publication retains its lease and honours cancellation',
        (tester) async {
      final exportService = _BlockingLooperPublicationExportService();
      await exportLooper(tester, exportService);
      expect(exportService.shareStarted.isCompleted, isTrue,
          reason: 'the GIF export must reach the blocked share step');

      expect(exportService.coordinator.activeKind, ExportKind.looper);
      await expectLater(
        exportService.coordinator.run(ExportKind.video, (_) async => 1),
        throwsA(isA<ExportBusyException>()),
      );

      await tester.binding.handlePopRoute();
      exportService.releaseShare.complete();
      await tester.pumpAndSettle();

      expect(exportService.coordinator.isBusy, isFalse);
      expect(find.text('Looper GIF exported'), findsNothing);
      expect(find.byKey(const Key('fractalViewerRoot')), findsOneWidget);
      historyProvider.cancelPendingRecord();
    });

    testWidgets('looper export frames never enter navigation history',
        (tester) async {
      final initialZoom = controller.view.zoom;
      final exportService = _BlockingLooperPublicationExportService();
      final zoomAtExport = await exportLooper(tester, exportService);
      expect(exportService.shareStarted.isCompleted, isTrue,
          reason: 'the GIF export must reach the blocked share step');

      void expectOnlyUserLocations() {
        expect(
          historyProvider.history.map((entry) => entry.view.zoom),
          everyElement(anyOf(initialZoom, zoomAtExport)),
        );
      }

      // Longer than the history debounce while the share sheet is still open.
      await tester.pump(const Duration(milliseconds: 600));
      expectOnlyUserLocations();

      exportService.releaseShare.complete();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 600));
      expectOnlyUserLocations();
      expect(controller.view.zoom, zoomAtExport);
      historyProvider.cancelPendingRecord();
    });

    testWidgets('keyboard navigation is ignored while an export is running',
        (tester) async {
      final exportService = _BlockingLooperPublicationExportService();
      await exportLooper(tester, exportService);
      expect(exportService.shareStarted.isCompleted, isTrue,
          reason: 'the GIF export must reach the blocked share step');

      final panBefore = controller.view.pan.x;
      final zoomBefore = controller.view.zoom;
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.equal);
      await tester.pump();
      expect(controller.view.pan.x, panBefore);
      expect(controller.view.zoom, zoomBefore);

      exportService.releaseShare.complete();
      await tester.pumpAndSettle();
      historyProvider.cancelPendingRecord();
    });

    testWidgets('quick share recovers when the directory picker fails',
        (tester) async {
      final exportService = _LooperExportService(pickerThrows: true);
      await tester
          .pumpWidget(await buildTestWidget(exportService: exportService));
      await tester.pumpAndSettle();

      for (var attempt = 1; attempt <= 2; attempt++) {
        await tester
            .longPress(find.byKey(const ValueKey('viewerExportButton')));
        await tester.pumpAndSettle();
        await tapVisibleAction(tester, 'viewerShareImageAction');
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(exportService.pickerCalls, attempt);
        expect(find.textContaining('picker unavailable'), findsOneWidget);
        // Let the failure message leave before the next attempt.
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
      }
      historyProvider.cancelPendingRecord();
    });

    testWidgets('looper reports a directory picker failure', (tester) async {
      final exportService = _LooperExportService(pickerThrows: true);
      await exportLooper(tester, exportService);

      expect(tester.takeException(), isNull);
      expect(exportService.saveCalls, 0);
      expect(
        find.textContaining('Error al exportar el GIF en bucle'),
        findsOneWidget,
      );
      expect(find.textContaining('Exportación de video fallida'), findsNothing);
      historyProvider.cancelPendingRecord();
    });

    testWidgets('looper stops preview when the directory picker fails',
        (tester) async {
      final exportService = _LooperExportService(
        pickerDelay: const Duration(milliseconds: 200),
        pickerThrows: true,
      );
      final zoomAtExport = await exportLooper(
        tester,
        exportService,
        previewBeforeExport: true,
        settleAfterExport: false,
      );

      await tester.pump(const Duration(milliseconds: 300));
      expect(controller.view.zoom, zoomAtExport);
      historyProvider.cancelPendingRecord();
    });

    testWidgets('looper export restores the state visible before the picker',
        (tester) async {
      final exportService = _LooperExportService(
        pickerDelay: const Duration(milliseconds: 200),
      );
      final zoomAtExport = await exportLooper(
        tester,
        exportService,
        previewBeforeExport: true,
      );

      expect(controller.view.zoom, zoomAtExport);
      historyProvider.cancelPendingRecord();
    });

    testWidgets('Play starts and pauses auto-explore when no loop is saved',
        (tester) async {
      controller.selectModule(registry.byId('julia'), animate: false);
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();
      final play = find.byKey(const ValueKey('viewerPlayButton'));
      final service = tester.element(play).read<AutoExploreService>();
      final initialZoom = controller.view.zoom;

      await tester.tap(play);
      await tester.pump();
      expect(find.byType(LooperSheet), findsNothing);
      expect(service.isExploring, isTrue);
      expect(service.isPaused, isFalse);
      var button = tester.widget<FloatingActionButtonWidget>(play);
      expect(button.icon, Icons.pause_rounded);
      expect(button.tooltip, 'Pause auto-explore');
      expect(button.selected, isTrue);
      await pumpAutoExploreMotion(tester, service);
      // Flat frames can start with a zoom-out leg instead.
      expect(controller.view.zoom, isNot(initialZoom));

      await tester.tap(play);
      await tester.pump();
      expect(service.isPaused, isTrue);
      button = tester.widget<FloatingActionButtonWidget>(play);
      expect(button.icon, Icons.play_arrow_rounded);
      expect(button.tooltip, 'Start auto-explore');
      expect(button.selected, isFalse);
      final pausedZoom = controller.view.zoom;
      await tester.pump(const Duration(seconds: 1));
      expect(controller.view.zoom, pausedZoom);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('Play resumes auto-explore from a temporary yield',
        (tester) async {
      controller.selectModule(registry.byId('julia'), animate: false);
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();
      final play = find.byKey(const ValueKey('viewerPlayButton'));
      final service = tester.element(play).read<AutoExploreService>();
      service.start();
      service.onUserInteractionStart();
      await tester.pump();
      expect(tester.widget<FloatingActionButtonWidget>(play).tooltip, 'Resume');

      await tester.tap(play);
      await tester.pump();
      expect(service.pausedByUserCorrection, isFalse);
      expect(service.isPaused, isFalse);
      expect(tester.widget<FloatingActionButtonWidget>(play).tooltip,
          'Pause auto-explore');
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('Play runs the camera looper and long press edits it',
        (tester) async {
      controller.selectModule(registry.byId('julia'), animate: false);
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();
      final play = find.byKey(const ValueKey('viewerPlayButton'));
      final service = tester.element(play).read<AutoExploreService>();
      final module = controller.module.id;
      await buildLoop(tester);
      service.start();
      await tester.pump();
      expect(service.isPaused, isFalse);
      expect(tester.widget<FloatingActionButtonWidget>(play).tooltip,
          'Play camera loop');
      expect(_railSurface(tester, 'viewerPlayButton'), Colors.transparent,
          reason: 'Auto-explore is moving even though Play targets the loop');

      final before = controller.view.zoom;
      await tester.tap(play);
      await tester.pump();
      expect(service.isPaused, isTrue);
      final active = tester.widget<FloatingActionButtonWidget>(play);
      expect(active.icon, Icons.pause_rounded);
      expect(active.tooltip, 'Pause camera loop');
      expect(active.selected, isTrue);
      final colors = Theme.of(tester.element(play)).colorScheme;
      expect(
          _railSurface(tester, 'viewerPlayButton'), colors.secondaryContainer);
      expect(_railSurface(tester, 'viewerSaveShareButton'), Colors.transparent);
      await tester.pump(const Duration(seconds: 1));
      expect(controller.module.id, module);
      expect(controller.view.zoom, isNot(closeTo(before, 1e-6)));

      await tester.tap(play);
      await tester.pump();
      final stopped = controller.view.zoom;
      await tester.pump(const Duration(seconds: 1));
      expect(controller.view.zoom, stopped);
      expect(tester.widget<FloatingActionButtonWidget>(play).icon,
          Icons.play_arrow_rounded);

      await tester.tap(play);
      await tester.pump();
      await tester.longPress(play);
      await tester.pumpAndSettle();
      final editor = tester.widget<LooperSheet>(find.byType(LooperSheet));
      expect(editor.controller.isPlaying, isFalse);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      historyProvider.cancelPendingRecord();
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('Color randomizes and long press opens picker', (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();
      final palette = find.byKey(const ValueKey('viewerPaletteButton'));
      final before = controller.params['colorScheme'];
      await tester.tap(palette);
      await tester.pump();
      expect(controller.params['colorScheme'], isNot(before));
      expect(find.byKey(const ValueKey('paletteChoice0')), findsNothing);
      await tester.longPress(palette);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('palettePickerScroll')).hitTestable(),
          findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      historyProvider.cancelPendingRecord();
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('random category filter limits later random picks',
        (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();
      await tester
          .longPress(find.byKey(const ValueKey('viewerRandomFractalFab')));
      await tester.pumpAndSettle();
      final option = find.byKey(const ValueKey('randomOption_categories'));
      await tester.ensureVisible(option);
      await tester.tap(option);
      await tester.pumpAndSettle();
      expect(find.text('Random categories'), findsOneWidget);
      final catalog = CatalogRepository.fromFamilies(
        coreModules: registry.modules,
      );
      final categoriesById = {
        for (final entry in catalog.entries)
          if (ViewerRandomFractalCandidate.fromModule(
            entry.module,
            currentModuleId: '',
          ).isEligible)
            entry.module.id: entry.category,
      };
      const target = 'Procedural and artistic systems';
      final tiles = tester
          .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
          .toList();
      expect(
          find.byKey(const ValueKey('randomCategory:$target')), findsOneWidget);
      // Keep even Unclassified when the core catalog has eligible entries in it.
      final expectedKeys = {
        for (final category in categoriesById.values)
          ValueKey('randomCategory:$category'),
      };
      expect(tiles, hasLength(expectedKeys.length));
      expect(tiles.map((tile) => tile.key).toSet(), expectedKeys);
      for (final tile in tiles) {
        final key = tile.key! as ValueKey<String>;
        if (key.value == 'randomCategory:$target') continue;
        await tester.ensureVisible(find.byKey(key));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(key));
        await tester.pumpAndSettle();
      }
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      for (var i = 0; i < 3; i++) {
        final previousId = controller.module.id;
        await tester.tap(find.byKey(const ValueKey('viewerRandomFractalFab')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 700));
        expect(controller.module.id, isNot(previousId));
        expect(categoriesById[controller.module.id], target);
        historyProvider.cancelPendingRecord();
      }
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('random category labels use the Spanish catalog translation',
        (tester) async {
      await tester
          .pumpWidget(await buildTestWidget(locale: const Locale('es')));
      await tester.pumpAndSettle();
      await tester
          .longPress(find.byKey(const ValueKey('viewerRandomFractalFab')));
      await tester.pumpAndSettle();
      final option = find.byKey(const ValueKey('randomOption_categories'));
      await tester.ensureVisible(option);
      await tester.tap(option);
      await tester.pumpAndSettle();

      expect(find.text('Sistemas procedurales y artísticos'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
    });

    for (final outcome in ['accepted', 'rejected', 'unmount', 'controller']) {
      testWidgets('previous fractal controlled replay: $outcome',
          (tester) async {
        controller.dispose();
        final controlled = _ControlledReplayController(registry);
        controller = controlled;
        await tester.pumpWidget(await buildTestWidget());
        await tester.pumpAndSettle();
        historyProvider.cancelPendingRecord();
        await historyProvider.clearHistory();
        historyProvider.recordLocation(
            moduleId: outcome == 'rejected' ? 'number_wall' : 'julia',
            view: controller.view,
            params: outcome == 'rejected'
                ? const {'prime': '15'}
                : controller.params);
        await tester.pump(const Duration(milliseconds: 501));
        controller.updateZoom(2);
        await tester.pump(const Duration(milliseconds: 601));
        final committed = historyProvider.currentEntry;
        expect(historyProvider.historyCount, 2);
        controlled.gate = Completer<void>();
        await tester
            .tap(find.byKey(const ValueKey('viewerPreviousFractalButton')));
        await tester.pump();
        expect(historyProvider.currentEntry, same(committed));
        expect(controller.view.zoom, 2);
        if (outcome == 'unmount') {
          await tester.pumpWidget(const SizedBox.shrink());
        } else if (outcome == 'controller') {
          controller = FractalController(registry);
          addTearDown(controlled.dispose);
          await tester.pumpWidget(await buildTestWidget());
        }
        controlled.gate!.complete();
        await tester.pumpAndSettle();
        expect(historyProvider.currentPosition, outcome == 'accepted' ? 1 : 2);
        expect(controlled.module.id,
            outcome == 'accepted' ? 'julia' : 'mandelbrot');
        expect(tester.takeException(), isNull);
        historyProvider.cancelPendingRecord();
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }

    for (final destination in ['julia', 'number_wall']) {
      testWidgets(
          'quick Mix from the catalog to $destination supports Undo and Redo',
          (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(1280, 900);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        await tester.pumpWidget(await viewerTestApp(
          home: const HomeScreen(),
          registry: _TwoModuleExploreRegistry([
            registry.byId('mandelbrot'),
            registry.byId(destination),
          ]),
          rendererSettings: rendererSettings,
          extraProviders: [
            Provider.value(value: presetStore),
            ChangeNotifierProvider.value(value: historyProvider),
          ],
        ));
        await tester.pumpAndSettle();
        final card =
            find.byKey(const Key('catalogStartHereCard_core.mandelbrot'));
        await tester.ensureVisible(card);
        await tester.tap(card.hitTestable());
        await tester.pumpAndSettle();

        final viewer = find.byType(FractalViewerScreen);
        final active = tester.element(viewer).read<FractalController>();
        final undo = find.byKey(const ValueKey('viewerPreviousFractalButton'));
        expect(active.module.id, 'mandelbrot');
        expect(
            tester.widget<FloatingActionButtonWidget>(undo).onPressed, isNull);
        active.updateView(active.view.copyWith(
          pan: Vector2(-0.7, 0.11),
          zoom: 3.5,
          rotation: Vector3(0, 0, 0.23),
        ));
        final before = _cameraBytes(active.view);

        Future<void> pumpMixCommit() async {
          await tester.pump();
          // Number Wall prepares its grid asynchronously. Keep the whole wait
          // below the history debounce, then assert the committed module id.
          for (var i = 0; i < 30 && active.numberWallPending; i++) {
            await tester.pump(const Duration(milliseconds: 10));
          }
        }

        // Show the result before a normal debounced history record could fire.
        await tester.tap(find.byKey(const ValueKey('viewerRandomFractalFab')));
        await pumpMixCommit();
        expect(active.module.id, destination);
        final mixed = _cameraBytes(active.view);
        expect(tester.widget<FloatingActionButtonWidget>(undo).onPressed,
            isNotNull);

        await tester.tap(undo);
        await tester.pumpAndSettle();
        expect(active.module.id, 'mandelbrot');
        expect(_cameraBytes(active.view), before);

        final redo = await revealMoreAction(tester, 'viewerRedoButton');
        expect(tester.widget<FloatingActionButtonWidget>(redo).onPressed,
            isNotNull);
        await tester.tap(redo);
        await pumpMixCommit();
        await tester.pumpAndSettle();
        expect(active.module.id, destination);
        expect(_cameraBytes(active.view), mixed);
      });
    }

    testWidgets('previous fractal returns to the earlier history entry',
        (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 600));
      historyProvider.cancelPendingRecord();
      final first = controller.module.id;
      await tester.tap(find.byKey(const ValueKey('viewerRandomFractalFab')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump(const Duration(milliseconds: 600));
      historyProvider.cancelPendingRecord();
      final second = controller.module.id;
      expect(second, isNot(first));

      final previous =
          find.byKey(const ValueKey('viewerPreviousFractalButton'));
      expect(tester.widget<FloatingActionButtonWidget>(previous).onPressed,
          isNotNull);
      await tester.tap(previous);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(controller.module.id, first);
      historyProvider.cancelPendingRecord();
      await tester.pumpWidget(const SizedBox.shrink());
    });

    for (final ending in ['pause', 'stop', 'pause and resume']) {
      testWidgets('auto-explore $ending is one Undo and Redo step',
          (tester) async {
        tester.binding
            .handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        controller.dispose();
        final scripted = _ScriptedExploreController(registry);
        controller = scripted;
        await tester.pumpWidget(
          await buildTestWidget(autoExploreFrameSampler: () => null),
        );
        final start = await revealMoreAction(tester, 'viewerAutoExploreButton');
        final service = tester.element(start).read<AutoExploreService>();
        final older = historyProvider.currentEntry!.view;
        // Start before the user's latest view can be recorded by the debounce.
        controller.updatePan(Vector2(-0.7, 0.11));
        final before = controller.view;
        await tester.tap(start);
        final atStart = historyProvider.currentEntry?.view;
        await tester.pump();

        Future<void> dwell(double zoom) async {
          scripted.nextMotionView = before.copyWith(zoom: zoom);
          await tester.pump(const Duration(milliseconds: 32));
          expect(controller.view.zoom, zoom);
          await tester.pump(const Duration(milliseconds: 600));
        }

        for (final zoom in [12.0, 24.0, 48.0]) {
          await dwell(zoom);
        }
        if (ending == 'stop') {
          service.stop();
        } else {
          await tester.tap(find.byKey(exploreStop));
          expect(service.isPaused, isTrue);
        }
        await tester.pumpAndSettle();
        if (ending == 'pause and resume') {
          await tester.tap(
            await revealMoreAction(tester, 'viewerAutoExploreButton'),
          );
          // Resuming can wait up to one second for the next frame sample.
          await tester.pump(const Duration(seconds: 1));
          await dwell(96);
          await tester.tap(find.byKey(exploreStop));
          await tester.pumpAndSettle();
        }
        final endpoint = controller.view;

        await tester
            .tap(find.byKey(const ValueKey('viewerPreviousFractalButton')));
        await tester.pumpAndSettle();
        expect(controller.view.zoom, before.zoom);
        expect(_cameraBytes(controller.view), _cameraBytes(before));
        expect(_cameraBytes(atStart!), _cameraBytes(before));
        expect(
            historyProvider.history.map((entry) => _cameraBytes(entry.view)), [
          _cameraBytes(older),
          _cameraBytes(before),
          _cameraBytes(endpoint)
        ]);

        await tester.tap(await revealMoreAction(tester, 'viewerRedoButton'));
        await tester.pumpAndSettle();
        expect(_cameraBytes(controller.view), _cameraBytes(endpoint));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('auto-explore does not swallow a pending manual edit',
        (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      controller.dispose();
      final scripted = _ScriptedExploreController(registry);
      controller = scripted;
      await tester.pumpWidget(
        await buildTestWidget(autoExploreFrameSampler: () => null),
      );
      await tester
          .tap(await revealMoreAction(tester, 'viewerAutoExploreButton'));
      await tester.pumpAndSettle();
      final before = controller.view;
      controller.updateParam('iterations', 444);
      controller.updatePan(Vector2(-0.7, 0.11));
      final manual = controller.view;
      scripted.nextMotionView = manual.copyWith(zoom: 24);
      await tester.pump(const Duration(milliseconds: 32));
      expect(controller.view.zoom, 24);
      await tester.tap(find.byKey(exploreStop));
      await tester.pumpAndSettle();

      final undo = find.byKey(const ValueKey('viewerPreviousFractalButton'));
      await tester.tap(undo);
      await tester.pumpAndSettle();
      expect(_cameraBytes(controller.view), _cameraBytes(manual));
      expect(controller.params['iterations'], 444);
      await tester.tap(undo);
      await tester.pumpAndSettle();
      expect(_cameraBytes(controller.view), _cameraBytes(before));
    });

    testWidgets('continuous auto-explore Undo returns to the earlier module',
        (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await rendererSettings.setAutoExploreContinueToNext(true);
      final accessibility = await AccessibilityService.create();
      addTearDown(accessibility.dispose);
      await accessibility.setReducedMotion(true);
      controller.dispose();
      // The manual Mix filter must not change the Tour's eligible modules.
      const tourDestination = 'mix_half_2_3';
      final scripted = _ScriptedExploreController(_TwoModuleExploreRegistry([
        registry.byId('mandelbrot'),
        registry.byId(tourDestination),
      ]));
      controller = scripted;
      // Hold the first sample until the real tour fallback takes the only
      // available handoff. Then let the second module's motion run normally.
      final firstSample = Completer<AutoExploreFrameSample?>();
      await tester.pumpWidget(await buildTestWidget(
        accessibility: accessibility,
        autoExploreFrameSampler: () =>
            firstSample.isCompleted ? null : firstSample.future,
      ));
      final start = await revealMoreAction(tester, 'viewerAutoExploreButton');
      final service = tester.element(start).read<AutoExploreService>();
      expect(controller.module.id, 'mandelbrot');
      await tester.tap(start);
      await tester.pump();
      await tester.pump(const Duration(minutes: 3));
      expect(controller.module.id, tourDestination);
      firstSample.complete(null);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      scripted.nextMotionView = controller.view.copyWith(zoom: 24);
      await tester.pump(const Duration(milliseconds: 32));
      expect(controller.view.zoom, 24);
      await tester.pump(const Duration(milliseconds: 600));
      expect(service.isExploring && !service.isPaused, isTrue);

      // Reveal the chrome after its idle timer hid it during the tour.
      await tester.tapAt(const Offset(400, 300));
      await tester.pumpAndSettle();
      await tester
          .tap(find.byKey(const ValueKey('viewerPreviousFractalButton')));
      await tester.pumpAndSettle();
      expect(controller.module.id, 'mandelbrot');
      await tester.tap(await revealMoreAction(tester, 'viewerRedoButton'));
      await tester.pumpAndSettle();
      expect(controller.module.id, tourDestination);
      expect(controller.view.zoom, 24);
    });

    testWidgets('Redo retains its target when it stops a restarted explore',
        (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      controller.dispose();
      final scripted = _ScriptedExploreController(registry);
      controller = scripted;
      await tester.pumpWidget(
        await buildTestWidget(autoExploreFrameSampler: () => null),
      );
      await tester.pump(const Duration(milliseconds: 600));
      final before = controller.view;
      controller.updateZoom(12);
      final redoTarget = controller.view;
      await tester.pump(const Duration(milliseconds: 600));
      await tester
          .tap(find.byKey(const ValueKey('viewerPreviousFractalButton')));
      await tester.pumpAndSettle();
      expect(controller.view.zoom, before.zoom);

      final start = await revealMoreAction(tester, 'viewerAutoExploreButton');
      final service = tester.element(start).read<AutoExploreService>();
      await tester.tap(start);
      await tester.pump();
      final redo = await revealMoreAction(tester, 'viewerRedoButton');
      scripted.nextMotionView = before.copyWith(zoom: 24);
      await tester.pump(const Duration(milliseconds: 32));
      expect(controller.view.zoom, 24);
      expect(
          tester.widget<FloatingActionButtonWidget>(redo).onPressed, isNotNull);

      await tester.tap(redo);
      await tester.pumpAndSettle();
      expect(service.isExploring, isFalse);
      expect(controller.view.zoom, redoTarget.zoom);
      expect(_cameraBytes(controller.view), _cameraBytes(redoTarget));
      expect(historyProvider.historyCount, 2);
    });

    testWidgets('Redo in Tools restores the view left by Undo', (tester) async {
      await tester.pumpWidget(await buildTestWidget());
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 600));
      final first = controller.module.id;
      expect(historyProvider.historyCount, 1);

      controller.selectModule(registry.byId('julia'), animate: false);
      controller.updateParam('iterations', 444);
      controller.updateView(controller.view.copyWith(
        pan: Vector2(0.125, -0.75),
        zoom: 12,
        rotation: Vector3(0.1, 0.2, 0.3),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump(const Duration(milliseconds: 600));
      final second = controller.module.id;
      final params = Map.of(controller.params);
      final pan = Vector2.copy(controller.view.pan);
      final zoom = controller.view.zoom;
      final rotation = Vector3.copy(controller.view.rotation);
      expect(second, 'julia');
      expect(historyProvider.historyCount, 2);
      expect(historyProvider.canGoForward, isFalse);

      await tester
          .tap(find.byKey(const ValueKey('viewerPreviousFractalButton')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(controller.module.id, first);
      expect(historyProvider.canGoForward, isTrue);

      final redo = await revealMoreAction(tester, 'viewerRedoButton');
      expect(
          tester.widget<FloatingActionButtonWidget>(redo).onPressed, isNotNull);
      await tester.tap(redo);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(controller.module.id, second);
      expect(controller.params, params);
      expect(controller.view.pan, pan);
      expect(controller.view.zoom, zoom);
      expect(controller.view.rotation, rotation);
      expect(historyProvider.canGoForward, isFalse);
      historyProvider.cancelPendingRecord();
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}
