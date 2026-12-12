import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_fractals/core/services/storage/preset_store.dart';
import 'package:flutter_fractals/features/catalog/fractal_catalog_screen.dart';
import 'package:fractal_engine_bridge/fractal_engine_bridge.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/viewer_test_app.dart';

const _plot = Key('epicyclesPlot');
const _manualTime = Key('epicyclesTime');

void main() {
  late _Bridge bridge;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    bridge = _Bridge();
    RustLib.initMock(api: bridge);
  });
  tearDown(RustLib.dispose);

  Future<void> openEpicycles(WidgetTester tester) async {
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
      'Epicycles',
    );
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('catalogModuleCard_core.epicycles')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('fractalViewerRoot')), findsOneWidget);
  }

  testWidgets('catalog → Terms slider changes plot count and error', (
    tester,
  ) async {
    await openEpicycles(tester);
    String value() => tester.getSemantics(find.byKey(_plot)).value;
    expect(value(), 'Epicycles: Star, 32 circles, error 1.80% of path size.');
    await tester.longPress(find.byKey(const Key('viewerControlsButton')));
    await tester.pumpAndSettle();
    final slider = find.byWidgetPredicate((w) => w is Slider && w.max == 256);
    await tester.ensureVisible(slider);
    final rect = tester.getRect(slider);
    await tester.tapAt(Offset(rect.right - 2, rect.center.dy));
    await tester.pumpAndSettle();
    expect(value(), 'Epicycles: Star, 256 circles, error 0.00% of path size.');
  });

  testWidgets('reduced motion shows finished plot and a manual time slider', (
    tester,
  ) async {
    await openEpicycles(tester);
    expect(tester.binding.transientCallbackCount, 0);
    expect(tester.widget<Slider>(find.byKey(_manualTime)).value, 1);
    final frames = bridge.initial.phases.length;
    await tester.pump(const Duration(seconds: 2));
    expect(bridge.initial.phases, hasLength(frames));
    await tester.tap(find.byKey(_manualTime));
    await tester.pumpAndSettle();
    expect(bridge.initial.phases.last, closeTo(0.5, 0.05));
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('a short stroke keeps the path; a longer retry replaces it', (
    tester,
  ) async {
    await openEpicycles(tester);
    final plot = find.byKey(_plot);
    final start = tester.getCenter(plot);
    await tester.tap(find.text('Draw'));
    await tester.pumpAndSettle();
    await tester.dragFrom(start, const Offset(40, 30));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Draw a longer stroke (at least 8 points). The previous path was kept.',
      ),
      findsOneWidget,
    );
    expect(tester.getSemantics(plot).value, contains('Star, 32 circles'));
    expect(bridge.lastStroke, isNull);
    final stroke = await tester.startGesture(start);
    for (var i = 1; i <= 9; i++) {
      await stroke.moveBy(Offset(5, i.isOdd ? 3 : -5));
    }
    await stroke.up();
    await tester.pumpAndSettle();
    expect(bridge.lastStroke!.length, greaterThanOrEqualTo(16));
    expect(
      tester.getSemantics(plot).value,
      contains('Custom path, 32 circles'),
    );
    await tester.tap(find.text('Circle and wave'));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(plot).value,
      contains('height traces a sine wave'),
    );
    expect(tester.takeException(), isNull);
  });
}

class _Bridge implements RustLibApi {
  final initial = _Series();
  Float64List? lastStroke;

  @override
  Future<EpicycleSeries?> crateApiEpicyclePrepare({
    required int path,
    Float64List? stroke,
  }) async {
    lastStroke = stroke;
    return stroke == null ? initial : _Series();
  }

  @override
  Float64List crateApiEpicycleWave({
    required double time,
    required bool showTrace,
  }) => Float64List.fromList([1, 0, 0, 1, 0, -1, 0]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Series implements EpicycleSeries {
  final phases = <double>[];

  @override
  EpicycleTrace trace({required int terms}) => EpicycleTrace(
    reference: Float64List.fromList([-1, -1, 1, -1, 1, 1, -1, 1]),
    points: Float64List.fromList([-1, -1, 1, -1, 1, 1, -1, 1, -1, -1]),
    errorPercent: terms == 32 ? 1.8 : 0,
  );

  @override
  Float64List chain({required int terms, required double time}) {
    phases.add(time);
    return Float64List.fromList([1, 0, 1]);
  }

  @override
  void dispose() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
