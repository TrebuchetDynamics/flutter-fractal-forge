import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_fractals/core/services/storage/preset_store.dart';
import 'package:flutter_fractals/features/catalog/fractal_catalog_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fractal_engine_bridge/fractal_engine_bridge.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/viewer_test_app.dart';

void main() {
  testWidgets('catalog Tesseract uses slider angles without a ticker', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final bridge = _Bridge();
    RustLib.initMock(api: bridge);
    addTearDown(RustLib.dispose);
    tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(
      tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
    );
    await tester.binding.setSurfaceSize(const Size(1200, 840));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final store = await PresetStore.create();
    await tester.pumpWidget(
      await viewerTestApp(
        extraProviders: [Provider.value(value: store)],
        home: const Scaffold(body: FractalCatalogScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('catalogSearchToggleButton')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('catalogSearchField')),
      'Tesseract',
    );
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('catalogModuleCard_core.tesseract')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('fractalViewerRoot')), findsOneWidget);
    for (final axis in ['X', 'Y', 'Z', 'W']) {
      final label = find.text('$axis axis');
      final color = tester.widget<Text>(label).style!.color!;
      final background = tester
          .widgetList<ColoredBox>(
            find.ancestor(of: label, matching: find.byType(ColoredBox)),
          )
          .last
          .color;
      expect(
        (color.computeLuminance() + 0.05) /
            (background.computeLuminance() + 0.05),
        greaterThanOrEqualTo(3),
      );
    }
    final plot = find.byKey(const Key('tesseractPlot'));
    String value() => tester.getSemantics(plot).value;
    expect(value(), contains('XW 0°'));
    expect(bridge.angles[3], 0);

    await tester.longPress(find.byKey(const Key('viewerControlsButton')));
    await tester.pumpAndSettle();
    final slider = find.descendant(
      of: find.bySemanticsLabel('XW rotation'),
      matching: find.byType(Slider),
    );
    await tester.ensureVisible(slider);
    final rect = tester.getRect(slider);
    await tester.tapAt(Offset(rect.right - 4, rect.center.dy));
    await tester.pumpAndSettle();
    expect(bridge.angles[3], greaterThan(0));
    expect(value(), contains('XW ${bridge.angles[3].round()}°'));
    expect(tester.binding.transientCallbackCount, 0);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(slider, findsNothing);
    final calls = bridge.calls;
    await tester.pump(const Duration(seconds: 2));
    expect(bridge.calls, calls);
    expect(tester.binding.transientCallbackCount, 0);
  });
}

class _Bridge implements RustLibApi {
  late List<double> angles;
  int calls = 0;

  @override
  TesseractProjection? crateApiTesseractProject({
    required List<double> anglesDegrees,
    required double distance,
  }) {
    calls++;
    angles = anglesDegrees;
    return TesseractProjection(
      vertices: Float64List.fromList([-1, 0, 1, 0]),
      edges: Uint8List.fromList([0, 1, 3]),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
