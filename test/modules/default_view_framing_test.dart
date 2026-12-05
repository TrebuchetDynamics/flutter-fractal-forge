import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/core/modules/fractal_module.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/features/catalog/data/catalog_thumbnail_cache.dart';
import 'package:flutter_fractals/features/catalog/fractal_catalog_screen.dart';
import 'package:flutter_fractals/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _triangleId = 'sierpinski_triangle';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final registry = ModuleRegistry();

  const fernId = 'barnsley_fern';
  for (final (id, name) in [
    (fernId, 'Barnsley Fern'),
    (_triangleId, 'Sierpinski Triangle'),
  ]) {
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
  }

  test('Barnsley Fern reuses its pre-framing thumbnail cache key', () {
    expect(
      CatalogThumbnailCache.renderSignatureForModule(
          'core.$fernId', registry.byId(fernId)),
      'core.barnsley_fern-957667',
    );
  });

  for (final moduleId in [fernId, 'mandelbox', _triangleId]) {
    for (final (width, height, margin) in [(512, 512, 20), (288, 640, 10)]) {
      test('$moduleId default view fits ${width}x$height', () async {
        final module = registry.byId(moduleId);
        final bytes = await _renderDefault(module, width, height);
        final box = _foregroundBounds(bytes, width, height,
            useAlpha: module.dimension == FractalDimension.threeD);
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

  test('Sierpinski Triangle preserves Classic and its thumbnail recipe', () {
    final module = registry.byId(_triangleId);
    final classic = module.builtInPresets.single;
    expect(classic.id, 'sierpinski_triangle-classic');
    expect(classic.params,
        {'iterations': 174.0, 'bailout': 4.0, 'colorScheme': 0});
    expect(classic.toJson()['view'], {
      'panX': -0.7941176470588236,
      'panY': 0.08078431372549018,
      'zoom': 0.7947058823529412,
      'rotX': 0.0,
      'rotY': 0.0,
      'rotZ': 0.0,
    });
    expect(
        CatalogThumbnailCache.moduleForRender(module)
            .defaultPreset
            .toJson()['view'],
        classic.toJson()['view']);
    expect(
      CatalogThumbnailCache.renderSignatureForModule(
          'core.$_triangleId', module),
      'core.sierpinski_triangle-5e82mp',
    );
  });

  test('an uncached Sierpinski thumbnail keeps the unmasked pixels', () async {
    // The retained render uses the original camera and recipe at time zero.
    // At its reference settings the thumbnail render path must be pixel exact.
    final module =
        CatalogThumbnailCache.moduleForRender(registry.byId(_triangleId));
    final retained = img.decodePng(
        File('migration/baseline/reference-renders/$_triangleId.png')
            .readAsBytesSync())!;
    final bytes = await _renderDefault(module, retained.width, retained.height);
    expect(bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        retained.getBytes(order: img.ChannelOrder.rgba));
  });

  for (final transparent in [false, true]) {
    test(
        'Sierpinski Triangle shader clears corners (transparent: $transparent)',
        () async {
      const size = 512;
      final module = registry.byId(_triangleId);
      final bytes = await _renderDefault(module, size, size,
          transparentBackground: transparent);
      final corners = [0, size - 1, size * (size - 1), size * size - 1];
      expect(corners.map((pixel) => _rgbSum(bytes, pixel)),
          everyElement(lessThanOrEqualTo(30)));
      expect(corners.map((pixel) => bytes.getUint8(pixel * 4 + 3)),
          everyElement(transparent ? 0 : 255));
    });
  }
}

Future<ByteData> _renderDefault(FractalModule module, int width, int height,
    {bool transparentBackground = false}) async {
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
      transparentBackground: is3D || transparentBackground,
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
      return (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    } finally {
      image.dispose();
    }
  } finally {
    picture.dispose();
    shader.dispose();
  }
}

int _rgbSum(ByteData bytes, int pixel) {
  final i = pixel * 4;
  return bytes.getUint8(i) + bytes.getUint8(i + 1) + bytes.getUint8(i + 2);
}

ui.Rect? _foregroundBounds(ByteData bytes, int width, int height,
    {required bool useAlpha}) {
  var left = width, top = height, right = 0, bottom = 0;
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final pixel = y * width + x;
      // Mandelbox marks misses with zero alpha; the 2D check uses RGB.
      final foreground = useAlpha
          ? bytes.getUint8(pixel * 4 + 3) > 0
          : _rgbSum(bytes, pixel) > 30;
      if (!foreground) continue;
      left = math.min(left, x);
      top = math.min(top, y);
      right = math.max(right, x + 1);
      bottom = math.max(bottom, y + 1);
    }
  }
  return left < right
      ? ui.Rect.fromLTRB(
          left.toDouble(), top.toDouble(), right.toDouble(), bottom.toDouble())
      : null;
}
