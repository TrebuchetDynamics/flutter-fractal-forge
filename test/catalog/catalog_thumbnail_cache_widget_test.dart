import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/features/catalog/data/catalog_thumbnail_cache.dart';
import 'package:flutter_fractals/features/catalog/fractal_catalog_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/viewer_test_app.dart';

/// 1x1 transparent PNG - decodes fine, keeps the test hermetic.
final Uint8List kTinyPng = Uint8List.fromList(<int>[
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1F,
  0x15,
  0xC4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x62,
  0x00,
  0x01,
  0x00,
  0x00,
  0x05,
  0x00,
  0x01,
  0x0D,
  0x0A,
  0x2D,
  0xB4,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
]);

Future<void> pumpCatalog(WidgetTester tester, ModuleRegistry registry) async {
  await tester.pumpWidget(
    await viewerTestApp(
      registry: registry,
      home: const Scaffold(body: FractalCatalogScreen()),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

Future<String> mandelbrotGridSignature(
    WidgetTester tester, ModuleRegistry registry) async {
  await pumpCatalog(tester, registry);
  final preview = find.descendant(
    of: find.byKey(const Key('catalogStartHereCard_core.mandelbrot')),
    matching: find.byType(FutureBuilder<Set<String>>),
  );
  final viewport = tester.getSize(preview);
  await tester.pumpWidget(const SizedBox.shrink());
  return CatalogThumbnailCache.renderSignatureForModule(
    'core.mandelbrot',
    registry.byId('mandelbrot'),
    layout: CatalogThumbnailLayout.gridPortrait,
    viewport: viewport,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  tearDown(() {
    CatalogThumbnailCache.clearForTesting();
  });

  testWidgets('every visible tile serves cached pixels on a warm cache',
      (tester) async {
    final registry = ModuleRegistry();
    final signature = await mandelbrotGridSignature(tester, registry);
    await CatalogThumbnailCache.store(signature, kTinyPng);

    await pumpCatalog(tester, registry);

    // Visible tiles serve the cached bytes instead of rendering.
    final cachedTiles = find.byWidgetPredicate((widget) {
      if (widget is! Image) return false;
      final key = widget.key;
      return key is Key && key.toString().contains('catalogCachedThumbnail_');
    });
    expect(
      cachedTiles,
      findsWidgets,
      reason: 'a warm visible entry should be served from memory',
    );
    expect(
      find.ancestor(
        of: cachedTiles,
        matching: find.byTooltip('Approximate preview; reduced quality'),
      ),
      findsNothing,
    );
  });

  testWidgets('corrupt cached bytes fall back without a decode exception',
      (tester) async {
    final registry = ModuleRegistry();
    final signature = await mandelbrotGridSignature(tester, registry);
    await CatalogThumbnailCache.store(
      signature,
      Uint8List.fromList(<int>[1, 2, 3]),
    );

    await pumpCatalog(tester, registry);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
      find.byKey(
        const Key('catalogCachedThumbnail_core.mandelbrot'),
      ),
      findsNothing,
    );
  });

  testWidgets('a cold cache serves no cached thumbnails', (tester) async {
    final registry = ModuleRegistry();

    await pumpCatalog(tester, registry);

    final cachedTiles = find.byWidgetPredicate((widget) {
      if (widget is! Image) return false;
      final key = widget.key;
      return key is Key && key.toString().contains('catalogCachedThumbnail_');
    });
    expect(cachedTiles, findsNothing);
  });
}
