import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/features/catalog/data/catalog_thumbnail_cache.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() async {
    await CatalogThumbnailCache.clearForTesting();
  });

  group('CatalogThumbnailCache', () {
    test('runtime render profile preserves useful thumbnail detail', () {
      expect(CatalogThumbnailCache.targetWidth, greaterThanOrEqualTo(384));
      expect(CatalogThumbnailCache.maxIterations, greaterThanOrEqualTo(24));
      expect(CatalogThumbnailCache.maxColorCount, greaterThanOrEqualTo(24));
    });

    test('sparse modules use bounded module-specific framing and detail', () {
      expect(
        CatalogThumbnailCache.maxIterationsFor('core.barnsley_fern'),
        120,
      );
      expect(
        CatalogThumbnailCache.maxIterationsFor('core.mandelbrot'),
        CatalogThumbnailCache.maxIterations,
      );
      expect(
        CatalogThumbnailCache.viewOverrideFor('core.barnsley_fern'),
        (centerX: 0.0, centerY: 0.5, zoom: 1.0),
      );
    });

    test('Mandelbrot thumbnail is centered on the whole set', () {
      final override = CatalogThumbnailCache.viewOverrideFor('core.mandelbrot');
      expect(override, isNotNull);
      expect(override!.centerX, -0.75);
      expect(override.centerY, 0);
      expect(override.zoom, closeTo(1 / (3.5 * 1.1), 1e-9));
      final wide = CatalogThumbnailCache.viewOverrideFor('core.mandelbrot',
          viewport: const Size(200, 100));
      expect(wide!.zoom, closeTo(1 / (2.5 * 1.1), 1e-9));
    });

    test('Mandelbrot signature rejects thumbnails rendered at the preset view',
        () {
      const catalogId = 'core.mandelbrot';
      const size = CatalogThumbnailCache.targetWidth;
      final module = ModuleRegistry().byId('mandelbrot');
      final preset = module.defaultPreset;
      final view = preset.view;
      final presetSignature = CatalogThumbnailCache.renderSignature(
        catalogId: catalogId,
        maxIterations: CatalogThumbnailCache.maxIterationsFor(catalogId),
        maxColorCount: CatalogThumbnailCache.maxColorCount,
        paletteIndex: CatalogThumbnailCache.paletteIndexForModule(module),
        width: size,
        height: size,
        recipe: [
          module.shaderAsset,
          ...(preset.params.keys.toList()..sort()).map(
            (key) => '$key=${preset.params[key]}',
          ),
          view.pan.x,
          view.pan.y,
          view.zoom,
          view.rotation.x,
          view.rotation.y,
          view.rotation.z,
        ].join('|'),
      );
      expect(view.zoom, 8.0);
      final squareSignature =
          CatalogThumbnailCache.renderSignatureForModule(catalogId, module);
      expect(squareSignature, isNot(presetSignature));
      expect(
        CatalogThumbnailCache.renderSignatureForModule(catalogId, module,
            viewport: const Size(100, 200)),
        isNot(squareSignature),
        reason: 'different aspects cannot share pixels even at the same zoom',
      );
    });

    test('renderSignature is deterministic per input', () {
      final a = CatalogThumbnailCache.renderSignature(
        catalogId: 'core.mandelbrot',
        maxIterations: 32,
        maxColorCount: 16,
        paletteIndex: 2,
        width: 256,
        height: 256,
      );
      final b = CatalogThumbnailCache.renderSignature(
        catalogId: 'core.mandelbrot',
        maxIterations: 32,
        maxColorCount: 16,
        paletteIndex: 2,
        width: 256,
        height: 256,
      );
      expect(a, b);
      expect(a.contains('core.mandelbrot'), isTrue);
    });

    test('renderSignature changes when render caps change', () {
      final lowIter = CatalogThumbnailCache.renderSignature(
        catalogId: 'core.mandelbrot',
        maxIterations: 18,
        maxColorCount: 16,
        paletteIndex: 2,
        width: 256,
        height: 256,
      );
      final highIter = CatalogThumbnailCache.renderSignature(
        catalogId: 'core.mandelbrot',
        maxIterations: 32,
        maxColorCount: 16,
        paletteIndex: 2,
        width: 256,
        height: 256,
      );
      expect(lowIter, isNot(highIter));
    });

    test('renderSignature changes across incompatible layouts', () {
      final portrait = CatalogThumbnailCache.renderSignature(
        catalogId: 'core.mandelbrot',
        maxIterations: 32,
        maxColorCount: 16,
        paletteIndex: 3,
        width: 256,
        height: 256,
        layout: CatalogThumbnailLayout.gridPortrait,
      );
      final square = CatalogThumbnailCache.renderSignature(
        catalogId: 'core.mandelbrot',
        maxIterations: 32,
        maxColorCount: 16,
        paletteIndex: 3,
        width: 256,
        height: 256,
        layout: CatalogThumbnailLayout.square,
      );

      expect(portrait, isNot(square));
    });

    test('renderSignature changes per catalogId/palette', () {
      final a = CatalogThumbnailCache.renderSignature(
        catalogId: 'core.mandelbrot',
        maxIterations: 32,
        maxColorCount: 16,
        paletteIndex: 3,
        width: 256,
        height: 256,
      );
      final b = CatalogThumbnailCache.renderSignature(
        catalogId: 'core.julia',
        maxIterations: 32,
        maxColorCount: 16,
        paletteIndex: 3,
        width: 256,
        height: 256,
      );
      expect(a, isNot(b));
    });

    test('memory store makes bytes available in-session', () async {
      final sig = CatalogThumbnailCache.renderSignature(
        catalogId: 'core.mandelbrot',
        maxIterations: 32,
        maxColorCount: 16,
        paletteIndex: 0,
        width: 256,
        height: 256,
      );
      expect(CatalogThumbnailCache.inMemory(sig), isNull);

      final pngHeader = Uint8List.fromList(<int>[
        137,
        80,
        78,
        71,
        13,
        10,
        26,
        10,
        0,
        0,
        0,
        13,
        73,
        72,
        68,
        82,
        0,
        0,
        0,
        1,
        0,
        0,
        0,
        1,
      ]);
      await CatalogThumbnailCache.store(sig, pngHeader);

      final bytes = CatalogThumbnailCache.inMemory(sig);
      expect(bytes, isNotNull);
      expect(bytes, pngHeader);
    });

    group('disk hit promotion', () {
      const signature = 'warm-thumbnail';
      final pngHeader = Uint8List(24)
        ..setAll(
            0, [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82])
        ..[19] = 1
        ..[23] = 1;
      late Directory directory;
      late File file;

      setUp(() async {
        directory = await Directory.systemTemp.createTemp('catalog-cache-');
        addTearDown(() => directory.delete(recursive: true));
        CatalogThumbnailCache.diskDirectoryForTesting = directory;
        await CatalogThumbnailCache.store(signature, pngHeader);
        expect(CatalogThumbnailCache.diskWritesForTesting, 1);
        file = (await directory.list().single) as File;
        await file.setLastModified(DateTime(2020));

        // Simulate a relaunch: only the disk cache survives.
        await CatalogThumbnailCache.clearForTesting();
        expect(CatalogThumbnailCache.diskDirectoryForTesting, isNull);
        expect(CatalogThumbnailCache.diskWritesForTesting, 0);
        expect(CatalogThumbnailCache.inMemory(signature), isNull);
        CatalogThumbnailCache.diskDirectoryForTesting = directory;
      });

      test('refreshes mtime and memory without rewriting the PNG', () async {
        final writes = CatalogThumbnailCache.diskWritesForTesting;
        final bytes = await CatalogThumbnailCache.diskBytes(signature);
        expect(bytes, pngHeader);
        await CatalogThumbnailCache.promoteDiskHit(signature, bytes!);

        expect((await directory.list().single).path, file.path);
        expect(await file.readAsBytes(), pngHeader);
        expect(CatalogThumbnailCache.diskWritesForTesting, writes);
        final modified = await file.lastModified();
        expect(modified.isAfter(DateTime(2021)), isTrue);
        expect(CatalogThumbnailCache.inMemory(signature), pngHeader);
      });

      test('still serves memory when the file disappears before touch',
          () async {
        final bytes = await CatalogThumbnailCache.diskBytes(signature);
        expect(bytes, pngHeader);
        await file.delete();
        await CatalogThumbnailCache.promoteDiskHit(signature, bytes!);

        expect(await file.exists(), isFalse);
        expect(CatalogThumbnailCache.inMemory(signature), pngHeader);
      });
    });

    test('memory cache evicts old thumbnails after its bounded capacity',
        () async {
      final pngHeader = Uint8List.fromList(<int>[
        137,
        80,
        78,
        71,
        13,
        10,
        26,
        10,
        0,
        0,
        0,
        13,
        73,
        72,
        68,
        82,
        0,
        0,
        0,
        1,
        0,
        0,
        0,
        1,
      ]);
      const capacity = 256;
      for (var i = 0; i <= capacity; i++) {
        await CatalogThumbnailCache.store('catalog-$i', pngHeader);
      }

      expect(CatalogThumbnailCache.inMemory('catalog-0'), isNull);
      expect(CatalogThumbnailCache.inMemory('catalog-$capacity'), isNotNull);
    });

    test('signature key isolates entries from each other', () async {
      final a = CatalogThumbnailCache.renderSignature(
        catalogId: 'a',
        maxIterations: 32,
        maxColorCount: 16,
        paletteIndex: 0,
        width: 256,
        height: 256,
      );
      final b = CatalogThumbnailCache.renderSignature(
        catalogId: 'b',
        maxIterations: 32,
        maxColorCount: 16,
        paletteIndex: 0,
        width: 256,
        height: 256,
      );
      await CatalogThumbnailCache.store(a, Uint8List.fromList([9]));
      expect(CatalogThumbnailCache.inMemory(b), isNull);
    });

    test('diskPruneVictims keeps the newest entries under the cap', () {
      final base = DateTime(2026, 1, 1);
      final entries = [
        for (var i = 0; i < 5; i++)
          DiskEntry('/cache/thumb_$i.png', base.add(Duration(hours: i))),
      ];

      final victims = CatalogThumbnailCache.diskPruneVictims(entries, cap: 3);

      expect(victims.map((e) => e.path), [
        '/cache/thumb_0.png',
        '/cache/thumb_1.png',
      ]);
    });

    test('diskPruneVictims returns nothing at or under the cap', () {
      final now = DateTime(2026, 1, 1);
      final entries = [
        DiskEntry('/cache/a.png', now),
        DiskEntry('/cache/b.png', now.add(const Duration(minutes: 1))),
      ];

      expect(CatalogThumbnailCache.diskPruneVictims(entries, cap: 2), isEmpty);
      expect(CatalogThumbnailCache.diskPruneVictims(entries, cap: 5), isEmpty);
    });

    test('diskPruneVictims breaks ties deterministically by path', () {
      final now = DateTime(2026, 1, 1);
      final entries = [
        DiskEntry('/cache/b.png', now),
        DiskEntry('/cache/a.png', now),
      ];

      final victims = CatalogThumbnailCache.diskPruneVictims(entries, cap: 1);

      expect(victims.single.path, '/cache/a.png');
    });
  });
}
