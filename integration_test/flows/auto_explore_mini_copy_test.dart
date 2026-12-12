import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/core/services/platform/accessibility_service.dart';
import 'package:flutter_fractals/core/services/storage/preset_store.dart';
import 'package:flutter_fractals/core/services/storage/renderer_settings_service.dart';
import 'package:flutter_fractals/features/renderer/widgets/renderer/fractal_renderer.dart';
import 'package:flutter_fractals/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/ui_test_helpers.dart';

void main() => miniCopyJourney();

/// Registers the journey, with optional window captures from the Linux skill.
void miniCopyJourney({Future<void> Function(String)? capture}) {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Run on a native Flutter GPU surface with RUST_CORE and FORCE_GPU_RENDER.
  testWidgets('Mandelbrot mini-copy dive reaches a real painted cardioid',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(FlutterFractalsApp(
      presetStore: await PresetStore.create(),
      accessibilityService: await AccessibilityService.create(),
      rendererSettingsService: await RendererSettingsService.create(),
      locale: const Locale('en'),
      skipSplash: true,
    ));
    await pumpForAppBoot(tester);
    await enterCatalogSearch(tester, 'Mandelbrot');
    final card = catalogModuleCard('core.mandelbrot');
    await tester.ensureVisible(card);
    await tester.tap(card);
    await tester.pumpAndSettle();
    final renderer = find.byType(FractalRenderer);
    final controller = tester.element(renderer).read<FractalController>();

    Future<void> tap(Finder action) async {
      expect(action, findsOneWidget);
      await tester.ensureVisible(action);
      await tester.tap(action);
      await tester.pumpAndSettle();
    }

    Future<void> openSettings() async {
      await tap(find.byKey(const Key('viewerToolsButton')));
      await tap(find.byKey(const Key('viewerAutoExploreButtonOptions')));
    }

    const label = 'Dive to a mini copy';
    final option = find.widgetWithText(SwitchListTile, label);
    await openSettings();
    expect(tester.widget<SwitchListTile>(option).value, isFalse);
    await tap(option);
    expect(tester.widget<SwitchListTile>(option).value, isTrue);
    await capture?.call('settings');
    await tap(find.widgetWithText(ElevatedButton, 'Play'));
    await tap(find.byTooltip('Close'));

    Future<void> pumpUntil(bool Function() ready, Duration timeout) async {
      final wait = Stopwatch()..start();
      while (!ready() && wait.elapsed < timeout) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    const nucleusX = -1.7548776662466927;
    await pumpUntil(() => (controller.view.pan.x - nucleusX).abs() < 1e-10,
        const Duration(seconds: 45));
    await tester.pumpAndSettle();
    final view = controller.view;
    final tolerance = 0.01 / view.zoom;
    expect(view.pan.x, closeTo(nucleusX, tolerance));
    expect(view.pan.y, closeTo(0, tolerance));
    expect(view.zoom, inInclusiveRange(30, 34));
    await tester.pump(const Duration(seconds: 1));
    expect(controller.view.zoom, view.zoom, reason: 'No outward leg');

    final boundary = tester
        .widget<FractalRenderer>(renderer)
        .boundaryKey!
        .currentContext!
        .findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage();
    final pixels = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
        .buffer
        .asUint8List();
    final shortSide = math.min(image.width, image.height);
    int peakChannelAt(double verticalOffset) {
      final x = image.width ~/ 2;
      final y = (image.height / 2 + verticalOffset * shortSide).round();
      final i = (y * image.width + x) * 4;
      return math.max(pixels[i], math.max(pixels[i + 1], pixels[i + 2]));
    }

    final samples = [
      for (final offset in [0.0, -0.4, 0.4]) peakChannelAt(offset)
    ];
    debugPrint('Period 3: pan=${view.pan} zoom=${view.zoom}; '
        'short side=$shortSide; centre/top/bottom peak RGB=$samples');
    expect(samples.first, 0, reason: 'The nucleus must paint as interior');
    expect(samples.skip(1), everyElement(greaterThan(0)),
        reason: 'Both vertical sample points must escape');
    image.dispose();
    await capture?.call('finished-period-3');

    // Neither seed can be reached by diving inward from this zoom.
    controller.updateZoom(1000);
    final before = controller.view;
    await tap(find.byKey(const Key('viewerToolsButton')));
    await tap(find.byKey(const Key('viewerAutoExploreButton')));
    final failure = find.textContaining('Could not plan a mini copy dive.');
    await pumpUntil(
        () => failure.evaluate().isNotEmpty, const Duration(seconds: 5));
    expect(failure, findsOneWidget);
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();
    await capture?.call('unavailable');
    expect(controller.view.zoom, before.zoom);
    expect(controller.view.pan, before.pan);
    expect(tester.takeException(), isNull);
  });
}
