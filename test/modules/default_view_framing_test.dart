import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/core/modules/fractal_module.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/features/catalog/data/catalog_thumbnail_cache.dart';
import 'package:flutter_fractals/features/catalog/fractal_catalog_screen.dart';
import 'package:flutter_fractals/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final registry = ModuleRegistry();

  const id = 'barnsley_fern';
  const name = 'Barnsley Fern';

  testWidgets('opening $name uses the viewer default, not the thumbnail',
      (tester) async {
    SharedPreferences.setMockInitialValues({'catalog_browse_query': name});
    final controller = FractalController(registry);
    addTearDown(controller.dispose);
    var opened = false;
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider.value(value: registry),
          ChangeNotifierProvider.value(value: controller),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: FractalCatalogScreen(
              onOpenViewer: (_, __) => opened = true,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(Key('catalogModuleCard_core.$id')));
    expect(opened, isTrue);
    expect(controller.module.id, id);
    final defaults = controller.module.defaultPreset.view;
    expect(controller.view.pan, defaults.pan);
    expect(controller.view.zoom, defaults.zoom);
    expect(controller.view.rotation, defaults.rotation);
  });

  test('$name reuses its pre-framing thumbnail cache key', () {
    expect(
      CatalogThumbnailCache.renderSignatureForModule(
          'core.$id', registry.byId(id)),
      'core.barnsley_fern-957667',
    );
  });

  for (final moduleId in [id, 'mandelbox']) {
    for (final (width, height, margin) in [(512, 512, 20), (288, 640, 10)]) {
      test('$moduleId default view fits ${width}x$height', () async {
        final module = registry.byId(moduleId);
        final box = await _foregroundBounds(module, width, height);
        expect(box, isNotNull, reason: 'The default must show a shape');
        expect(
          [box!.left, box.top, width - box.right, height - box.bottom],
          everyElement(greaterThanOrEqualTo(margin)),
          reason: 'Foreground bounds: $box',
        );
        expect(math.max(box.width, box.height), greaterThanOrEqualTo(256),
            reason: 'Foreground bounds: $box');
      });
    }
  }
}

Future<ui.Rect?> _foregroundBounds(
    FractalModule module, int width, int height) async {
  final program = await ui.FragmentProgram.fromAsset(module.shaderAsset);
  final shader = program.fragmentShader();
  final size = ui.Size(width.toDouble(), height.toDouble());
  final is3D = module.dimension == FractalDimension.threeD;
  final view = module.defaultPreset.view;
  // Match the catalog's initial camera, including the 3D portrait fit.
  module.setUniforms(
    shader,
    FractalRenderState(
      params: module.defaultPreset.params,
      view: is3D ? view.fitRayMarchedPortrait(size) : view,
      transparentBackground: is3D,
    ),
    size,
    0,
  );
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder)
      .drawRect(ui.Offset.zero & size, ui.Paint()..shader = shader);
  final picture = recorder.endRecording();
  try {
    final image = await picture.toImage(width, height);
    try {
      final bytes =
          (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      // Mandelbox marks misses with zero alpha; keep the fern's RGB check.
      var left = width, top = height, right = 0, bottom = 0;
      for (var y = 0; y < height; y++) {
        for (var x = 0; x < width; x++) {
          final i = (y * width + x) * 4;
          final foreground = is3D
              ? bytes.getUint8(i + 3) > 0
              : bytes.getUint8(i) +
                      bytes.getUint8(i + 1) +
                      bytes.getUint8(i + 2) >
                  30;
          if (!foreground) continue;
          left = math.min(left, x);
          top = math.min(top, y);
          right = math.max(right, x + 1);
          bottom = math.max(bottom, y + 1);
        }
      }
      return left < right
          ? ui.Rect.fromLTRB(left.toDouble(), top.toDouble(), right.toDouble(),
              bottom.toDouble())
          : null;
    } finally {
      image.dispose();
    }
  } finally {
    picture.dispose();
    shader.dispose();
  }
}
