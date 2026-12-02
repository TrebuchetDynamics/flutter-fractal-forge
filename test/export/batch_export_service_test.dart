// Tests for BatchExportService.
//
// Key constraint: exportPresets() calls WidgetsBinding.instance.endOfFrame
// for every preset that enters the loop body. That future only resolves when
// the Flutter test framework pumps a frame, which doesn't happen inside
// testWidgets/tester.runAsync reliably.
//
// Strategy:
//   - All exportPresets tests use plain test() with isCancelled:()=>true so
//     the loop guard fires before the body (and before endOfFrame is awaited).
//   - The empty-presets path also never reaches endOfFrame.
//   - Value-type tests (BatchExportItemResult, BatchExportResult, ExportOptions)
//     are pure synchronous tests.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show MethodCall, MethodChannel, PlatformException;
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:flutter_fractals/core/models/export_options.dart';
import 'package:flutter_fractals/core/models/fractal_preset.dart';
import 'package:flutter_fractals/core/models/fractal_view_state.dart';
import 'package:flutter_fractals/core/services/export/batch_export_service.dart';
import 'package:flutter_fractals/core/services/export/export_service.dart';
import 'package:flutter_fractals/core/services/export/export_coordinator.dart';
import 'package:flutter_fractals/core/services/export/export_worker.dart';
import 'package:image/image.dart' as img;
import 'package:vector_math/vector_math_64.dart';

class _FakePathProviderPlatform extends Fake
    with MockPlatformInterfaceMixin
    implements PathProviderPlatform {
  final String tempDir;
  _FakePathProviderPlatform(this.tempDir);

  @override
  Future<String?> getApplicationDocumentsPath() async => tempDir;

  @override
  Future<String?> getTemporaryPath() async => tempDir;
}

/// Stub [ExportService] that resolves directory ops without platform channels.
/// captureWithOptions throws to make it obvious if a test accidentally reaches
/// the loop body.
class _StubExportService extends ExportService {
  final String basePath;

  const _StubExportService(this.basePath, {super.fileOperations});

  @override
  Future<Directory> getExportDirectory() async {
    final dir = Directory('$basePath/exports');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  @override
  Future<Uint8List> captureWithOptions(
    GlobalKey boundaryKey, {
    required ExportOptions options,
    required double screenWidth,
    required double screenHeight,
    double? physicalScreenWidth,
    double? physicalScreenHeight,
    void Function(double)? onProgress,
    ExportCancellationToken? cancellationToken,
  }) async {
    throw UnimplementedError(
        'captureWithOptions should not be reached in these tests');
  }
}

class _FixedBatchExportClock implements BatchExportClock {
  final DateTime value;

  const _FixedBatchExportClock(this.value);

  @override
  DateTime now() => value;
}

class _NoopBatchExportFramePump implements BatchExportFramePump {
  const _NoopBatchExportFramePump();

  @override
  Future<void> waitForPresetRender() async {}
}

class _UnprintablePresetError implements Exception {
  @override
  String toString() => throw StateError('cannot format the preset error');
}

class _CoordinatorCancellationWorker implements ExportWorker {
  final Completer<void> started = Completer<void>();

  @override
  Future<T> run<T>(
    ExportWorkerTask<T> task, {
    ExportCancellationToken? token,
    void Function()? onSpawned,
  }) async {
    onSpawned?.call();
    started.complete();
    await token!.whenCancelled;
    throw const ExportCancelledException();
  }
}

class _BatchCommitOperations implements ExportFileOperations {
  final int? failWriteAt;
  final int? failCommitAt;
  final int? cancelAtWrite;
  final int? cancelAtCommit;
  final ExportCoordinator? coordinator;
  final int? seedDestinationAt;
  final bool leaveAbandonedStage;
  final bool seedDirectoryLink;
  final void Function()? afterWrite;
  int _writeCount = 0;
  int _commitCount = 0;
  int _stageCount = 0;
  File? seededDestination;
  File? lastStage;

  _BatchCommitOperations({
    this.failWriteAt,
    this.failCommitAt,
    this.cancelAtWrite,
    this.cancelAtCommit,
    this.coordinator,
    this.seedDestinationAt,
    this.leaveAbandonedStage = false,
    this.seedDirectoryLink = false,
    this.afterWrite,
  });

  @override
  Future<File> createStage(File destination) async {
    final index = ++_stageCount;
    if (seedDestinationAt == index) {
      seededDestination = destination;
      if (seedDirectoryLink) {
        final target = Directory('${destination.path}.target')..createSync();
        File('${target.path}/keep').writeAsStringSync('prior output');
        await Link(destination.path).create(target.path);
      } else {
        await destination.writeAsString('prior output');
      }
    }
    if (leaveAbandonedStage) {
      await File('${destination.path}.stage-unrelated')
          .writeAsString('abandoned');
    }
    final stage = File('${destination.path}.attempt-$index-stage');
    lastStage = stage;
    await stage.create(exclusive: true);
    return stage;
  }

  @override
  Future<void> writeStage(File stage, Uint8List bytes) async {
    final index = ++_writeCount;
    await stage.writeAsBytes(
      failWriteAt == index ? bytes.sublist(0, 2) : bytes,
      flush: true,
    );
    if (failWriteAt == index) throw StateError('simulated partial write');
    if (cancelAtWrite == index) coordinator!.cancelActive();
    afterWrite?.call();
  }

  @override
  Future<File> commitStage(File stage, File destination) async {
    final index = ++_commitCount;
    if (failCommitAt == index) throw StateError('simulated commit failure');
    final file =
        await const IoExportFileOperations().commitStage(stage, destination);
    if (cancelAtCommit == index) coordinator!.cancelActive();
    return file;
  }

  @override
  Future<void> removeStage(File stage) async {
    if (await stage.exists()) await stage.delete();
  }
}

class _CapturingExportService extends _StubExportService {
  final capturedOptions = <ExportOptions>[];

  _CapturingExportService(super.basePath, {super.fileOperations});

  @override
  Future<Uint8List> captureWithOptions(
    GlobalKey boundaryKey, {
    required ExportOptions options,
    required double screenWidth,
    required double screenHeight,
    double? physicalScreenWidth,
    double? physicalScreenHeight,
    void Function(double)? onProgress,
    ExportCancellationToken? cancellationToken,
  }) async {
    capturedOptions.add(options);
    final image = img.Image(width: 1, height: 1);
    img.fill(image, color: img.ColorRgb8(1, 2, 3));
    return Uint8List.fromList(img.encodePng(image));
  }
}

class _AndroidCapturingExportService extends _CapturingExportService {
  _AndroidCapturingExportService(super.basePath);

  @override
  bool get isAndroid => true;
}

FractalPreset _makePreset(String name) => FractalPreset(
      id: name,
      moduleId: 'mandelbrot',
      name: name,
      params: const {},
      view: FractalViewState(
        pan: Vector2.zero(),
        zoom: 1.0,
        rotation: Vector3.zero(),
      ),
      createdAt: DateTime(2026, 1, 1),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmpDir;
  late _StubExportService stubService;
  late BatchExportService service;

  setUp(() async {
    tmpDir = await Directory.systemTemp.createTemp('batch_test_');
    PathProviderPlatform.instance = _FakePathProviderPlatform(tmpDir.path);
    stubService = _StubExportService(tmpDir.path);
    service = BatchExportService(exportService: stubService);
  });

  tearDown(() async {
    if (await tmpDir.exists()) await tmpDir.delete(recursive: true);
  });

  BatchExportService serviceWithFileOperations(
    ExportFileOperations operations, {
    ExportCoordinator? coordinator,
  }) =>
      BatchExportService(
        exportService: _CapturingExportService(
          tmpDir.path,
          fileOperations: operations,
        ),
        framePump: const _NoopBatchExportFramePump(),
        coordinator: coordinator,
      );

  Future<BatchExportResult> runBatchExport({
    BatchExportService? usingService,
    Future<void> Function(FractalPreset preset)? applyPreset,
    List<FractalPreset> presets = const [],
    String moduleId = 'mandelbrot',
    String moduleDisplayName = 'Mandelbrot',
    void Function(double overallProgress, String status)? onProgress,
    void Function(BatchExportItemResult item)? onItemDone,
    bool Function()? isCancelled,
  }) {
    return (usingService ?? service).exportPresets(
      boundaryKey: GlobalKey(),
      applyPreset: applyPreset ?? (_) async {},
      presets: presets,
      options: const ExportOptions(format: ExportFormat.png),
      screenWidth: 400,
      screenHeight: 800,
      moduleId: moduleId,
      moduleDisplayName: moduleDisplayName,
      currentParameters: () => {},
      onProgress: onProgress,
      onItemDone: onItemDone,
      isCancelled: isCancelled ?? () => false,
    );
  }

  // ---------------------------------------------------------------------------
  // Construction
  // ---------------------------------------------------------------------------
  group('BatchExportService construction', () {
    test('can be created with default ExportService', () {
      const svc = BatchExportService();
      expect(svc, isNotNull);
    });

    test('can be created with custom ExportService', () {
      expect(service, isNotNull);
    });
  });

  // ---------------------------------------------------------------------------
  // Value types — pure synchronous
  // ---------------------------------------------------------------------------
  group('BatchExportItemResult', () {
    test('holds preset, file, and index correctly', () {
      final preset = _makePreset('My Preset');
      final file = File('/tmp/test.png');
      final item = BatchExportItemResult(preset: preset, file: file, index: 3);
      expect(item.preset.name, 'My Preset');
      expect(item.file.path, '/tmp/test.png');
      expect(item.index, 3);
    });

    test('index zero is valid', () {
      final item = BatchExportItemResult(
        preset: _makePreset('First'),
        file: File('/tmp/first.png'),
        index: 0,
      );
      expect(item.index, 0);
    });

    test('preset fields are accessible via item', () {
      final preset = _makePreset('Deep Zoom');
      final item = BatchExportItemResult(
        preset: preset,
        file: File('/tmp/deep.png'),
        index: 5,
      );
      expect(item.preset.id, 'Deep Zoom');
      expect(item.preset.moduleId, 'mandelbrot');
    });
  });

  group('BatchExportPlan', () {
    for (final (moduleId, legacyId) in [
      ('burning_ship', 'burning_ship_power4'),
      ('ostrowski_squared_16', 'neta_order16'),
    ]) {
      test('includes visible legacy presets for $moduleId only', () {
        final plan = BatchExportPlan.forModule(
          moduleId: moduleId,
          presets: [
            _makePreset('Current').copyWith(moduleId: moduleId),
            _makePreset('Legacy').copyWith(moduleId: legacyId),
            _makePreset('Unrelated').copyWith(moduleId: 'julia'),
          ],
        );
        expect(plan.entries.map((entry) => entry.preset.name),
            ['Current', 'Legacy']);
        expect(plan.entries.map((entry) => entry.sourceIndex), [0, 1]);
        expect(plan.entries.map((entry) => entry.exportIndex), [0, 1]);
      });
    }

    test('filters presets to the requested module before export', () {
      final plan = BatchExportPlan.forModule(
        moduleId: 'mandelbrot',
        presets: [
          _makePreset('Mandelbrot A'),
          _makePreset('Julia A').copyWith(moduleId: 'julia'),
          _makePreset('Mandelbrot B'),
        ],
      );

      expect(plan.entries.map((e) => e.preset.name), [
        'Mandelbrot A',
        'Mandelbrot B',
      ]);
      expect(plan.entries.map((e) => e.sourceIndex), [0, 2]);
      expect(plan.entries.map((e) => e.exportIndex), [0, 1]);
      expect(plan.total, 2);
    });
  });

  group('BatchExportCompletion', () {
    test('reports successful runs as done regardless of item count', () {
      const completion = BatchExportCompletion(
        completedItems: 0,
        plannedItems: 0,
        wasCancelled: false,
      );

      expect(completion.progress, 1.0);
      expect(completion.status, 'Done');
    });

    test('reports cancelled runs with bounded partial progress', () {
      const completion = BatchExportCompletion(
        completedItems: 1,
        plannedItems: 3,
        wasCancelled: true,
      );
      const overrunCompletion = BatchExportCompletion(
        completedItems: 4,
        plannedItems: 3,
        wasCancelled: true,
      );

      expect(completion.progress, closeTo(1 / 3, 1e-12));
      expect(completion.status, 'Cancelled after 1/3');
      expect(overrunCompletion.progress, 1.0);
      expect(overrunCompletion.status, 'Cancelled after 3/3');
    });
  });

  group('BatchExportResult', () {
    test('holds directory, items, and no contact sheet', () {
      final dir = Directory('/tmp/batch');
      final file = File('/tmp/batch/file.png');
      final item =
          BatchExportItemResult(preset: _makePreset('P'), file: file, index: 0);
      final result =
          BatchExportResult(directory: dir, items: [item], contactSheet: null);
      expect(result.directory.path, '/tmp/batch');
      expect(result.items, hasLength(1));
      expect(result.contactSheet, isNull);
    });

    test('contact sheet field can be populated', () {
      final result = BatchExportResult(
        directory: Directory('/tmp/batch'),
        items: const [],
        contactSheet: File('/tmp/batch/contact_sheet_mandelbrot.png'),
      );
      expect(result.contactSheet, isNotNull);
      expect(result.contactSheet!.path, endsWith('.png'));
    });

    test('empty items list is valid', () {
      final result = BatchExportResult(
        directory: Directory('/tmp/batch'),
        items: const [],
        contactSheet: null,
      );
      expect(result.items, isEmpty);
    });

    test('multiple items can be stored', () {
      final items = List.generate(
        5,
        (i) => BatchExportItemResult(
          preset: _makePreset('P$i'),
          file: File('/tmp/p$i.png'),
          index: i,
        ),
      );
      final result = BatchExportResult(
        directory: Directory('/tmp/batch'),
        items: items,
        contactSheet: null,
      );
      expect(result.items, hasLength(5));
      expect(result.items[2].index, 2);
      expect(result.items[4].preset.name, 'P4');
    });
  });

  group('Android batch export gallery copy', () {
    const channel = MethodChannel('fractalforge/media_store');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const filenames = [
      'mandelbrot_001_first.png',
      'mandelbrot_002_second.png',
      'contact_sheet_mandelbrot.png',
    ];

    for (final failedFilename in [null, filenames.first, filenames.last]) {
      test(
          failedFilename == null
              ? 'copies both items and the contact sheet'
              : 'reports a failed copy of $failedFilename but keeps all files',
          () async {
        final calls = <MethodCall>[];
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
        messenger.setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          if (call.arguments['filename'] == failedFilename) {
            throw PlatformException(code: 'media_store_save_failed');
          }
          return 'content://media/external_primary/images/media/${calls.length}';
        });

        final result = await runBatchExport(
          usingService: BatchExportService(
            exportService: _AndroidCapturingExportService(tmpDir.path),
            framePump: const _NoopBatchExportFramePump(),
          ),
          presets: [_makePreset('First'), _makePreset('Second')],
        );

        expect(calls.map((call) => call.method), List.filled(3, 'saveImage'));
        expect(result.items, hasLength(2));
        expect(result.contactSheet, isNotNull);
        final files = [
          ...result.items.map((item) => item.file),
          result.contactSheet!,
        ];
        for (var i = 0; i < files.length; i++) {
          expect(files[i].uri.pathSegments.last, filenames[i]);
          expect(calls[i].arguments, {
            'filename': filenames[i],
            'mimeType': 'image/png',
            'bytes': await files[i].readAsBytes(),
          });
        }
        expect(result.galleryCopyFailures, failedFilename == null ? 0 : 1);
      });
    }
  });

  // ---------------------------------------------------------------------------
  // exportPresets — cancellation before loop body
  // Uses plain test() so real async IO works without fake-async interference.
  // isCancelled always returns true so endOfFrame is never awaited.
  // ---------------------------------------------------------------------------
  group('BatchExportService.exportPresets cancellation before loop body', () {
    test('empty preset list returns empty result without reaching loop body',
        () async {
      final result = await runBatchExport();

      expect(result.items, isEmpty);
      expect(result.contactSheet, isNull);
    });

    test('empty preset list: only final 1.0 progress call is made', () async {
      final progressValues = <double>[];

      await runBatchExport(onProgress: (p, _) => progressValues.add(p));

      expect(progressValues, equals([1.0]));
    });

    test('isCancelled=true: applyPreset is never called', () async {
      bool applyWasCalled = false;

      await runBatchExport(
        applyPreset: (_) async => applyWasCalled = true,
        presets: [_makePreset('Alpha')],
        isCancelled: () => true,
      );

      expect(applyWasCalled, isFalse);
    });

    test('isCancelled=true: result has empty items and no contact sheet',
        () async {
      final result = await runBatchExport(
        presets: [_makePreset('Alpha'), _makePreset('Beta')],
        isCancelled: () => true,
      );

      expect(result.items, isEmpty);
      expect(result.contactSheet, isNull);
    });

    test('isCancelled=true with many presets: none are applied', () async {
      int applyCount = 0;

      await runBatchExport(
        applyPreset: (_) async => applyCount++,
        presets: [_makePreset('A'), _makePreset('B'), _makePreset('C')],
        isCancelled: () => true,
      );

      expect(applyCount, 0);
    });

    test('isCancelled=true: onItemDone is never called', () async {
      int doneCalls = 0;

      await runBatchExport(
        presets: [_makePreset('X'), _makePreset('Y')],
        onItemDone: (_) => doneCalls++,
        isCancelled: () => true,
      );

      expect(doneCalls, 0);
    });

    test('result directory exists after empty export', () async {
      final result = await runBatchExport();

      expect(await result.directory.exists(), isTrue);
    });

    test('batch directory name contains slugified moduleId', () async {
      final result = await service.exportPresets(
        boundaryKey: GlobalKey(),
        applyPreset: (_) async {},
        presets: const [],
        options: const ExportOptions(format: ExportFormat.png),
        screenWidth: 400,
        screenHeight: 800,
        moduleId: 'Mandelbrot Set',
        moduleDisplayName: 'Mandelbrot Set',
        currentParameters: () => {},
        onProgress: null,
        onItemDone: null,
        isCancelled: () => false,
      );

      final dirName =
          result.directory.uri.pathSegments.where((s) => s.isNotEmpty).last;
      expect(dirName, contains('mandelbrot_set'));
    });

    test('batch directory name starts with "batch_"', () async {
      final result = await service.exportPresets(
        boundaryKey: GlobalKey(),
        applyPreset: (_) async {},
        presets: const [],
        options: const ExportOptions(format: ExportFormat.png),
        screenWidth: 400,
        screenHeight: 800,
        moduleId: 'julia',
        moduleDisplayName: 'Julia Set',
        currentParameters: () => {},
        onProgress: null,
        onItemDone: null,
        isCancelled: () => false,
      );

      final dirName =
          result.directory.uri.pathSegments.where((s) => s.isNotEmpty).last;
      expect(dirName, startsWith('batch_'));
    });

    test('repeated exports in the same second get unique directories',
        () async {
      final fixedClock =
          _FixedBatchExportClock(DateTime(2026, 6, 1, 12, 34, 56));
      final deterministicService = BatchExportService(
        exportService: stubService,
        clock: fixedClock,
      );

      Future<BatchExportResult> runEmptyExport() {
        return deterministicService.exportPresets(
          boundaryKey: GlobalKey(),
          applyPreset: (_) async {},
          presets: const [],
          options: const ExportOptions(format: ExportFormat.png),
          screenWidth: 400,
          screenHeight: 800,
          moduleId: 'mandelbrot',
          moduleDisplayName: 'Mandelbrot',
          currentParameters: () => {},
          onProgress: null,
          onItemDone: null,
          isCancelled: () => false,
        );
      }

      final first = await runEmptyExport();
      final second = await runEmptyExport();

      expect(second.directory.path, isNot(first.directory.path));
      expect(second.directory.path, endsWith('_02'));
      expect(await first.directory.exists(), isTrue);
      expect(await second.directory.exists(), isTrue);
    });

    test('mixed-module presets are skipped before apply/export', () async {
      final capturingService = _CapturingExportService(tmpDir.path);
      final service = BatchExportService(
        exportService: capturingService,
        framePump: const _NoopBatchExportFramePump(),
      );
      final applied = <String>[];
      final done = <BatchExportItemResult>[];

      final result = await service.exportPresets(
        boundaryKey: GlobalKey(),
        applyPreset: (preset) async => applied.add(preset.name),
        presets: [
          _makePreset('Mandelbrot A'),
          _makePreset('Julia A').copyWith(moduleId: 'julia'),
          _makePreset('Mandelbrot B'),
        ],
        options: const ExportOptions(format: ExportFormat.png),
        screenWidth: 400,
        screenHeight: 800,
        moduleId: 'mandelbrot',
        moduleDisplayName: 'Mandelbrot',
        currentParameters: () => {},
        onProgress: null,
        onItemDone: done.add,
        isCancelled: () => false,
      );

      expect(applied, ['Mandelbrot A', 'Mandelbrot B']);
      expect(capturingService.capturedOptions, hasLength(2));
      expect(done.map((item) => item.index), [0, 1]);
      expect(result.items.map((item) => item.preset.name), [
        'Mandelbrot A',
        'Mandelbrot B',
      ]);
      expect(
        result.items.map((item) => item.file.path),
        everyElement(contains('mandelbrot')),
      );
    });

    test('an item failure skips only that preset', () async {
      final presets = [for (var i = 1; i <= 4; i++) _makePreset('Preset $i')];
      final done = <BatchExportItemResult>[];
      var applyCalls = 0;
      final result = await runBatchExport(
        usingService: serviceWithFileOperations(const IoExportFileOperations()),
        presets: presets,
        applyPreset: (_) async {
          if (++applyCalls == 2) {
            throw StateError('preset could not be applied');
          }
        },
        onItemDone: done.add,
      );

      expect(applyCalls, 4);
      expect(result.items.map((item) => item.preset.name),
          ['Preset 1', 'Preset 3', 'Preset 4']);
      expect(done, result.items);
      expect(result.failedItems, 1);
      expect(await result.directory.exists(), isTrue);
      expect(
        await result.directory.list().map((entry) => entry.path).toList(),
        unorderedEquals([
          for (final item in result.items) item.file.path,
          result.contactSheet!.path,
        ]),
      );
      expect(
          img.decodePng(await result.contactSheet!.readAsBytes()), isNotNull);
    });

    test('a failure while logging an item error does not stop the batch',
        () async {
      final result = await runBatchExport(
        usingService: serviceWithFileOperations(const IoExportFileOperations()),
        presets: [_makePreset('Broken'), _makePreset('Working')],
        applyPreset: (preset) async {
          if (preset.name == 'Broken') throw _UnprintablePresetError();
        },
      );

      expect(result.items.single.preset.name, 'Working');
      expect(result.failedItems, 1);
    });

    test('an only preset that fails to apply still throws its error', () async {
      final error = StateError('preset could not be applied');
      await expectLater(
        runBatchExport(
          usingService:
              serviceWithFileOperations(const IoExportFileOperations()),
          presets: [_makePreset('Only preset')],
          applyPreset: (_) async => throw error,
        ),
        throwsA(same(error)),
      );
    });

    test('if all presets fail, the first error is thrown', () async {
      final firstError = StateError('first preset could not be applied');
      var applyCalls = 0;
      await expectLater(
        runBatchExport(
          usingService:
              serviceWithFileOperations(const IoExportFileOperations()),
          presets: [_makePreset('First'), _makePreset('Second')],
          applyPreset: (_) async {
            if (++applyCalls == 1) throw firstError;
            throw StateError('second preset could not be applied');
          },
        ),
        throwsA(same(firstError)),
      );
      expect(applyCalls, 2);
    });

    for (final sheet in [false, true]) {
      final output = sheet ? 'contact sheet' : 'batch item';
      test('$output unsupported destination collision preserves the prior link',
          () async {
        final operations = _BatchCommitOperations(
          seedDestinationAt: sheet ? 2 : 1,
          seedDirectoryLink: true,
        );
        final export = runBatchExport(
          usingService: serviceWithFileOperations(operations),
          presets: [_makePreset('Unsupported collision')],
        );
        if (sheet) {
          final result = await export;
          expect(result.items, hasLength(1));
          expect(result.contactSheet, isNull);
        } else {
          await expectLater(export, throwsA(isA<FileSystemException>()));
        }
        final destination = operations.seededDestination!;
        expect(await Link(destination.path).target(),
            '${destination.path}.target');
        expect(await File('${destination.path}.target/keep').readAsString(),
            'prior output');
        expect(await operations.lastStage!.exists(), isFalse);
      });

      test('$output regular-file collision commits expected decodable bytes',
          () async {
        final operations =
            _BatchCommitOperations(seedDestinationAt: sheet ? 2 : 1);
        final result = await runBatchExport(
          usingService: serviceWithFileOperations(operations),
          presets: [_makePreset('Safe replacement')],
          onItemDone: (item) {
            expect(img.decodePng(item.file.readAsBytesSync()), isNotNull);
          },
        );
        final file = sheet ? result.contactSheet! : result.items.single.file;
        expect(file.path, operations.seededDestination!.path);
        final image = img.decodePng(await file.readAsBytes())!;
        expect((image.width, image.height), sheet ? (2128, 544) : (1, 1));
        final pixel = image.getPixel(sheet ? 16 : 0, sheet ? 16 : 0);
        expect([pixel.r, pixel.g, pixel.b], [1, 2, 3]);
      });
    }

    test(
        'batch item partial write preserves colliding output and delays success',
        () async {
      final operations = _BatchCommitOperations(
        failWriteAt: 1,
        seedDestinationAt: 1,
        leaveAbandonedStage: true,
      );
      final callbackItems = <BatchExportItemResult>[];

      await expectLater(
        runBatchExport(
          usingService: serviceWithFileOperations(operations),
          presets: [_makePreset('Partial item')],
          onItemDone: callbackItems.add,
        ),
        throwsA(isA<StateError>()),
      );

      expect(callbackItems, isEmpty);
      expect(
          await operations.seededDestination!.readAsString(), 'prior output');
      expect(await operations.lastStage!.exists(), isFalse);
      expect(
        await File('${operations.seededDestination!.path}.stage-unrelated')
            .readAsString(),
        'abandoned',
      );
    });

    test(
        'batch item commit failure preserves collision and cleans attempt stage',
        () async {
      final operations = _BatchCommitOperations(
        failCommitAt: 1,
        seedDestinationAt: 1,
      );
      var callbackCount = 0;

      await expectLater(
        runBatchExport(
          usingService: serviceWithFileOperations(operations),
          presets: [_makePreset('Commit failure')],
          onItemDone: (_) => callbackCount++,
        ),
        throwsA(isA<StateError>()),
      );

      expect(callbackCount, 0);
      expect(
          await operations.seededDestination!.readAsString(), 'prior output');
      expect(await operations.lastStage!.exists(), isFalse);
    });

    test('batch item isCancelled callback prevents commit after stage write',
        () async {
      var cancelled = false;
      final operations = _BatchCommitOperations(
        seedDestinationAt: 1,
        afterWrite: () => cancelled = true,
      );
      var callbackCount = 0;

      await expectLater(
        runBatchExport(
          usingService: serviceWithFileOperations(operations),
          presets: [_makePreset('Callback cancelled item')],
          onItemDone: (_) => callbackCount++,
          isCancelled: () => cancelled,
        ),
        throwsA(isA<ExportCancelledException>()),
      );

      expect(callbackCount, 0);
      expect(
          await operations.seededDestination!.readAsString(), 'prior output');
      expect(await operations.lastStage!.exists(), isFalse);
    });

    test('batch item cancellation before commit preserves collision', () async {
      final coordinator = ExportCoordinator();
      final operations = _BatchCommitOperations(
        cancelAtWrite: 1,
        coordinator: coordinator,
        seedDestinationAt: 1,
      );
      var callbackCount = 0;

      await expectLater(
        runBatchExport(
          usingService: serviceWithFileOperations(
            operations,
            coordinator: coordinator,
          ),
          presets: [_makePreset('Cancelled item')],
          onItemDone: (_) => callbackCount++,
        ),
        throwsA(isA<ExportCancelledException>()),
      );

      expect(callbackCount, 0);
      expect(
          await operations.seededDestination!.readAsString(), 'prior output');
      expect(await operations.lastStage!.exists(), isFalse);
    });

    test('cancellation during a later item returns earlier committed items',
        () async {
      final coordinator = ExportCoordinator();
      var applyCount = 0;
      final progress = <String>[];

      final result = await runBatchExport(
        usingService: serviceWithFileOperations(
          const IoExportFileOperations(),
          coordinator: coordinator,
        ),
        presets: [_makePreset('First item'), _makePreset('Cancelled second')],
        applyPreset: (_) async {
          applyCount++;
          if (applyCount == 2) coordinator.cancelActive();
        },
        onProgress: (_, status) => progress.add(status),
      );

      expect(result.items, hasLength(1));
      expect(progress.last, 'Cancelled after 1/2');
    });

    test('cancellation after batch item commit returns committed item',
        () async {
      final coordinator = ExportCoordinator();
      final operations = _BatchCommitOperations(
        cancelAtCommit: 1,
        coordinator: coordinator,
      );
      final progress = <String>[];
      var callbackCount = 0;

      final result = await runBatchExport(
        usingService: serviceWithFileOperations(
          operations,
          coordinator: coordinator,
        ),
        presets: [_makePreset('Item committed before cancellation')],
        onProgress: (_, status) => progress.add(status),
        onItemDone: (_) => callbackCount++,
      );

      expect(callbackCount, 1);
      expect(img.decodePng(await result.items.single.file.readAsBytes()),
          isNotNull);
      expect(result.contactSheet, isNull);
      expect(progress.last, 'Cancelled after 1/1');
    });

    test('cancellation after contact sheet commit returns complete sheet',
        () async {
      final coordinator = ExportCoordinator();
      final operations = _BatchCommitOperations(
        cancelAtCommit: 2,
        coordinator: coordinator,
      );
      final progress = <String>[];

      final result = await runBatchExport(
        usingService: serviceWithFileOperations(
          operations,
          coordinator: coordinator,
        ),
        presets: [_makePreset('Sheet committed before cancellation')],
        onProgress: (_, status) => progress.add(status),
      );

      expect(result.contactSheet, isNotNull);
      expect(
          img.decodePng(await result.contactSheet!.readAsBytes()), isNotNull);
      expect(progress.last, 'Cancelled after 1/1');
    });

    test('more presets than the tile cap give numbered contact sheets',
        () async {
      final result = await runBatchExport(
        usingService: BatchExportService(
          exportService: _CapturingExportService(tmpDir.path),
          framePump: const _NoopBatchExportFramePump(),
          contactSheetMaxTiles: 2,
        ),
        presets: [for (var i = 0; i < 5; i++) _makePreset('Preset $i')],
      );

      expect(result.items, hasLength(5));
      expect(
        [for (final sheet in result.contactSheets) sheet.uri.pathSegments.last],
        [
          'contact_sheet_mandelbrot.png',
          'contact_sheet_mandelbrot_02.png',
          'contact_sheet_mandelbrot_03.png',
        ],
      );
      expect(result.contactSheet!.path, result.contactSheets.first.path);
      for (final sheet in result.contactSheets) {
        expect(await sheet.exists(), isTrue);
        expect(img.decodePng(await sheet.readAsBytes()), isNotNull);
      }
    });

    test('contact sheet partial write preserves prior destination', () async {
      final operations = _BatchCommitOperations(
        failWriteAt: 2,
        seedDestinationAt: 2,
      );

      final result = await runBatchExport(
        usingService: serviceWithFileOperations(operations),
        presets: [_makePreset('Sheet partial write')],
      );

      expect(result.items, hasLength(1));
      expect(result.contactSheet, isNull);
      expect(
          await operations.seededDestination!.readAsString(), 'prior output');
      expect(await operations.lastStage!.exists(), isFalse);
    });

    test('contact sheet commit failure preserves prior destination', () async {
      final operations = _BatchCommitOperations(
        failCommitAt: 2,
        seedDestinationAt: 2,
      );

      final result = await runBatchExport(
        usingService: serviceWithFileOperations(operations),
        presets: [_makePreset('Sheet commit failure')],
      );

      expect(result.items, hasLength(1));
      expect(result.contactSheet, isNull);
      expect(
          await operations.seededDestination!.readAsString(), 'prior output');
      expect(await operations.lastStage!.exists(), isFalse);
    });

    test(
        'contact sheet cancellation before commit leaves previous sheet intact',
        () async {
      final coordinator = ExportCoordinator();
      final operations = _BatchCommitOperations(
        cancelAtWrite: 2,
        coordinator: coordinator,
        seedDestinationAt: 2,
      );
      var callbackCount = 0;

      final result = await runBatchExport(
        usingService: serviceWithFileOperations(
          operations,
          coordinator: coordinator,
        ),
        presets: [_makePreset('Sheet cancelled')],
        onItemDone: (_) => callbackCount++,
      );

      expect(result.items, hasLength(1));
      expect(result.contactSheet, isNull);
      expect(callbackCount, 1);
      expect(
          await operations.seededDestination!.readAsString(), 'prior output');
      expect(await operations.lastStage!.exists(), isFalse);
    });

    test('recreated batch service retries item after commit failure', () async {
      final failed = _BatchCommitOperations(
        failCommitAt: 1,
        seedDestinationAt: 1,
        leaveAbandonedStage: true,
      );

      await expectLater(
        runBatchExport(
          usingService: serviceWithFileOperations(failed),
          presets: [_makePreset('Failed item')],
        ),
        throwsA(isA<StateError>()),
      );
      expect(await failed.seededDestination!.readAsString(), 'prior output');
      expect(await failed.lastStage!.exists(), isFalse);

      final retry = await runBatchExport(
        usingService: serviceWithFileOperations(const IoExportFileOperations()),
        presets: [_makePreset('Retried item')],
      );

      expect(img.decodePng(await retry.items.single.file.readAsBytes()),
          isNotNull);
      expect(
        await File('${failed.seededDestination!.path}.stage-unrelated')
            .readAsString(),
        'abandoned',
      );
    });

    test(
        'recreated batch service retries with decodable item and sheet outputs',
        () async {
      final abandonedOperations = _BatchCommitOperations(
        failCommitAt: 2,
        seedDestinationAt: 2,
        leaveAbandonedStage: true,
      );
      await runBatchExport(
        usingService: serviceWithFileOperations(abandonedOperations),
        presets: [_makePreset('First attempt')],
      );

      final retry = await runBatchExport(
        usingService: serviceWithFileOperations(const IoExportFileOperations()),
        presets: [_makePreset('Retry')],
      );

      expect(img.decodePng(await retry.items.single.file.readAsBytes()),
          isNotNull);
      expect(retry.contactSheet, isNotNull);
      expect(img.decodePng(await retry.contactSheet!.readAsBytes()), isNotNull);
      expect(
        await File(
                '${abandonedOperations.seededDestination!.path}.stage-unrelated')
            .readAsString(),
        'abandoned',
      );
    });

    test('batch metadata uses the injected clock for replayable timestamps',
        () async {
      final fixedTime = DateTime(2026, 6, 1, 12, 34, 56);
      final capturingService = _CapturingExportService(tmpDir.path);
      final service = BatchExportService(
        exportService: capturingService,
        clock: _FixedBatchExportClock(fixedTime),
        framePump: const _NoopBatchExportFramePump(),
      );

      await service.exportPresets(
        boundaryKey: GlobalKey(),
        applyPreset: (_) async {},
        presets: [_makePreset('Meta')],
        options: const ExportOptions(embedMetadata: true),
        screenWidth: 400,
        screenHeight: 800,
        moduleId: 'mandelbrot',
        moduleDisplayName: 'Mandelbrot',
        currentParameters: () => {'iterations': 100},
        onProgress: null,
        onItemDone: null,
        isCancelled: () => false,
      );

      expect(capturingService.capturedOptions, hasLength(1));
      expect(capturingService.capturedOptions.single.metadata?.createdAt,
          fixedTime);
    });

    test('batch WebP fallback uses truthful PNG capture options and filenames',
        () async {
      final capturingService = _CapturingExportService(tmpDir.path);
      final service = BatchExportService(
        exportService: capturingService,
        framePump: const _NoopBatchExportFramePump(),
      );

      final result = await service.exportPresets(
        boundaryKey: GlobalKey(),
        applyPreset: (_) async {},
        presets: [_makePreset('WebP Fallback')],
        options: const ExportOptions(
          format: ExportFormat.webp,
          embedMetadata: false,
        ),
        screenWidth: 400,
        screenHeight: 800,
        moduleId: 'mandelbrot',
        moduleDisplayName: 'Mandelbrot',
        currentParameters: () => {},
        onProgress: null,
        onItemDone: null,
        isCancelled: () => false,
      );

      expect(capturingService.capturedOptions.single.format, ExportFormat.png);
      expect(result.items.single.file.path, endsWith('.png'));
      expect(result.items.single.file.path, isNot(endsWith('.webp')));
    });

    test('shared coordinator rejects a concurrent batch export', () async {
      final coordinator = ExportCoordinator();
      final capturingService = _CapturingExportService(tmpDir.path);
      final service = BatchExportService(
        exportService: capturingService,
        framePump: const _NoopBatchExportFramePump(),
        coordinator: coordinator,
      );
      final applied = Completer<void>();
      final release = Completer<void>();

      final first = runBatchExport(
        usingService: service,
        presets: [_makePreset('First')],
        applyPreset: (_) async {
          applied.complete();
          await release.future;
        },
      );
      await applied.future;

      await expectLater(
        runBatchExport(usingService: service),
        throwsA(isA<ExportBusyException>()),
      );
      release.complete();
      await first;
      expect(coordinator.isBusy, isFalse);
    });

    test('cancellation after committed item reports partial batch result',
        () async {
      final coordinator = ExportCoordinator();
      final worker = _CoordinatorCancellationWorker();
      final service = BatchExportService(
        exportService: _CapturingExportService(tmpDir.path),
        framePump: const _NoopBatchExportFramePump(),
        coordinator: coordinator,
        worker: worker,
      );

      final progress = <String>[];
      final export = runBatchExport(
        usingService: service,
        presets: [_makePreset('Contact Sheet')],
        onProgress: (_, status) => progress.add(status),
      );
      await worker.started.future;
      expect(coordinator.cancelActive(), isTrue);

      final result = await export;
      expect(result.items, hasLength(1));
      expect(result.contactSheet, isNull);
      expect(progress.last, 'Cancelled after 1/1');
      expect(coordinator.isBusy, isFalse);
    });

    test('mid-export cancellation reports partial progress instead of done',
        () async {
      final capturingService = _CapturingExportService(tmpDir.path);
      final service = BatchExportService(
        exportService: capturingService,
        framePump: const _NoopBatchExportFramePump(),
      );
      final progress = <({double value, String status})>[];
      var wasCancelled = false;

      final result = await service.exportPresets(
        boundaryKey: GlobalKey(),
        applyPreset: (_) async {},
        presets: [
          _makePreset('First'),
          _makePreset('Second'),
          _makePreset('Third'),
        ],
        options: const ExportOptions(format: ExportFormat.png),
        screenWidth: 400,
        screenHeight: 800,
        moduleId: 'mandelbrot',
        moduleDisplayName: 'Mandelbrot',
        currentParameters: () => {},
        onProgress: (value, status) => progress.add((
          value: value,
          status: status,
        )),
        onItemDone: (_) => wasCancelled = true,
        isCancelled: () => wasCancelled,
      );

      expect(result.items, hasLength(1));
      expect(result.contactSheet, isNull);
      expect(progress.last.value, closeTo(1 / 3, 1e-12));
      expect(progress.last.status, 'Cancelled after 1/3');
    });

    test('currentParameters is not called when isCancelled=true', () async {
      int paramCalls = 0;

      await service.exportPresets(
        boundaryKey: GlobalKey(),
        applyPreset: (_) async {},
        presets: [_makePreset('Meta')],
        options: const ExportOptions(embedMetadata: true),
        screenWidth: 400,
        screenHeight: 800,
        moduleId: 'mandelbrot',
        moduleDisplayName: 'Mandelbrot',
        currentParameters: () {
          paramCalls++;
          return {'iterations': 100};
        },
        onProgress: null,
        onItemDone: null,
        isCancelled: () => true,
      );

      expect(paramCalls, 0);
    });
  });

  group('BatchExportContactSheetBuilder', () {
    test('centers a 1920×1080 image in a 512×512 tile without stretching',
        () async {
      final dir = await Directory.systemTemp.createTemp('contact_sheet_');
      addTearDown(() => dir.deleteSync(recursive: true));

      final image = img.Image(width: 1920, height: 1080);
      img.fill(image, color: img.ColorRgb8(255, 0, 0));
      img.fillRect(image,
          x1: 0, y1: 270, x2: 1919, y2: 809, color: img.ColorRgb8(128, 0, 0));
      final file = File('${dir.path}/wide.png')
        ..writeAsBytesSync(img.encodePng(image));

      final bytes = await const BatchExportContactSheetBuilder().build(
        [file],
        columns: 4,
        tileSize: 512,
        padding: 16,
      );

      final sheet = img.decodePng(bytes)!;
      expect((sheet.width, sheet.height), (2128, 544));
      // The 512×288 preview starts 112 rows below the first tile's top.
      final centerColumn = List.generate(
        512,
        (y) => sheet.getPixel(16 + 256, 16 + y).r,
      );
      expect(centerColumn, [
        ...List.filled(112, 12),
        ...List.filled(72, 255),
        ...List.filled(144, 128),
        ...List.filled(72, 255),
        ...List.filled(112, 12),
      ]);
      expect(sheet.getPixel(16, 16 + 112).r, 255);
      expect(sheet.getPixel(16 + 511, 16 + 112 + 287).r, 255);
    });

    test('keeps the sheet background around indexed PNG thumbnails', () async {
      final dir = await Directory.systemTemp.createTemp('contact_sheet_');
      addTearDown(() => dir.deleteSync(recursive: true));

      final red = img.Image(width: 8, height: 4, withPalette: true);
      red.palette!.setRgb(12, 255, 0, 0);
      for (final pixel in red) {
        red.setPixelIndex(pixel.x, pixel.y, 12);
      }
      final file = File('${dir.path}/indexed.png')
        ..writeAsBytesSync(img.encodePng(red));
      final bytes = await const BatchExportContactSheetBuilder()
          .build([file], columns: 1, tileSize: 4, padding: 1);

      final sheet = img.decodePng(bytes)!;
      expect(List.generate(4, (y) => sheet.getPixel(2, 1 + y).r),
          [12, 255, 255, 12]);
    });

    test('keeps at least one row of very wide images visible', () async {
      final dir = await Directory.systemTemp.createTemp('contact_sheet_');
      addTearDown(() => dir.deleteSync(recursive: true));

      final red = img.Image(width: 1024, height: 1);
      img.fill(red, color: img.ColorRgb8(255, 0, 0));
      final file = File('${dir.path}/wide.png')
        ..writeAsBytesSync(img.encodePng(red));
      final bytes = await const BatchExportContactSheetBuilder()
          .build([file], columns: 1, tileSize: 512, padding: 0);

      final sheet = img.decodePng(bytes)!;
      expect(sheet.getPixel(256, 254).r, 12);
      expect(sheet.getPixel(256, 255).r, 255);
      expect(sheet.getPixel(256, 256).r, 12);
    });

    test('200 files with a cap of 48 give 5 bounded sheets', () async {
      final dir = await Directory.systemTemp.createTemp('contact_sheets_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final tile = img.Image(width: 2, height: 2);
      img.fill(tile, color: img.ColorRgb8(0, 255, 0));
      final png = img.encodePng(tile);
      final files = [
        for (var i = 0; i < 200; i++)
          File('${dir.path}/$i.png')..writeAsBytesSync(png),
      ];
      const tileSize = 8;
      const padding = 1;

      final sheets = await const BatchExportContactSheetBuilder().buildSheets(
        files,
        columns: 4,
        tileSize: tileSize,
        padding: padding,
        maxTilesPerSheet: 48,
      );

      expect(sheets, hasLength(5));
      final heights = [
        for (final bytes in sheets) img.decodePng(bytes)!.height,
      ];
      const fullHeight = padding + 12 * (tileSize + padding);
      expect(heights.sublist(0, 4), everyElement(fullHeight));
      // 200 - 4 * 48 = 8 tiles: two rows.
      expect(heights.last, padding + 2 * (tileSize + padding));
    });

    test('builds a PNG sheet from valid image files and skips bad inputs',
        () async {
      final dir = await Directory.systemTemp.createTemp('contact_sheet_');
      addTearDown(() => dir.deleteSync(recursive: true));

      final red = img.Image(width: 2, height: 2);
      img.fill(red, color: img.ColorRgb8(255, 0, 0));
      final redFile = File('${dir.path}/red.png')
        ..writeAsBytesSync(img.encodePng(red));
      final badFile = File('${dir.path}/bad.txt')..writeAsStringSync('nope');

      final bytes = await const BatchExportContactSheetBuilder().build(
        [badFile, redFile],
        columns: 1,
        tileSize: 2,
        padding: 1,
      );

      final sheet = img.decodePng(bytes);
      expect(sheet, isNotNull);
      expect(sheet!.width, 4);
      expect(sheet.height, 7);
      expect(sheet.getPixel(1, 1).r, 255);
    });
  });

  // ---------------------------------------------------------------------------
  // ExportOptions model — pure synchronous unit tests
  // ---------------------------------------------------------------------------
  group('ExportOptions used in batch configuration', () {
    test('copyWith preserves unspecified fields', () {
      const original = ExportOptions(
        format: ExportFormat.png,
        quality: 90,
        embedMetadata: false,
      );
      final copied = original.copyWith(format: ExportFormat.jpg);
      expect(copied.format, ExportFormat.jpg);
      expect(copied.quality, 90);
      expect(copied.embedMetadata, isFalse);
    });

    test('ExportResolution.instagram returns square dimensions', () {
      const opts = ExportOptions(resolution: ExportResolution.instagram);
      final dims = opts.getTargetDimensions(400, 400);
      expect(dims.$1, dims.$2); // square
    });
  });
}
