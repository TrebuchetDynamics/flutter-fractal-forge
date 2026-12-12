import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/core/modules/builders/escape_time/builder.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/features/viewer/fractal_viewer_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fractal_engine_bridge/fractal_engine_bridge.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/viewer_test_app.dart';

const _measure = Key('viewerMeasureButton');
const _ruler = Key('coastlineRulerSlider');

void main() {
  late _Bridge bridge;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    bridge = _Bridge();
    RustLib.initMock(api: bridge);
  });
  tearDown(RustLib.dispose);

  Future<void> openViewer(
    WidgetTester tester,
    String id, {
    Locale locale = const Locale('en'),
    Size size = const Size(1000, 940),
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final registry = ModuleRegistry();
    final controller = FractalController(registry);
    addTearDown(controller.dispose);
    controller.selectModule(
      id == 'f0223_koch_curve'
          // Catalog reference only in this revision; exercise the viewer's ID gate.
          ? buildEscapeTimeModule(
              const EscapeTimeConfig(
                id: 'f0223_koch_curve',
                name: 'Koch Curve',
                shaderAsset:
                    'shaders/ifs_and_geometric/koch_snowflake_gpu.frag',
              ),
            )
          : registry.byId(id),
      animate: false,
    );
    await tester.pumpWidget(
      await viewerTestApp(
        controller: controller,
        locale: locale,
        home: const FractalViewerScreen(restoreViewerSession: false),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Mandelbrot does not offer Measure', (tester) async {
    await openViewer(tester, 'mandelbrot');
    expect(find.byKey(_measure), findsNothing);
    expect(bridge.requests, isEmpty);
  });

  testWidgets('snowflake Measure reads the estimate and sample table', (
    tester,
  ) async {
    await openViewer(tester, 'koch_snowflake');
    await tester.tap(find.byKey(_measure));
    await tester.pumpAndSettle();
    expect(bridge.requests, [true]);
    expect(
      find.bySemanticsLabel('Dimension estimate: 1.2600. Known: 1.2619.'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Ruler length 1/3; measured length 4.0000.'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Ruler length 1/9; measured length 5.3333.'),
      findsOneWidget,
    );
    expect(find.text('Depth 8 · Ruler range: 1/9 to 1/3'), findsOneWidget);
    expect(find.text('Measured length: 4.0000'), findsOneWidget);
    await tester.tapAt(
      tester.getCenter(find.byKey(_ruler)) + const Offset(100, 0),
    );
    await tester.pumpAndSettle();
    expect(find.text('Measured length: 5.3333'), findsOneWidget);
    expect(bridge.requests, [
      true,
    ], reason: 'slider uses the matching precomputed walk');
  });

  testWidgets('open Koch shape uses the open walk and Spanish labels', (
    tester,
  ) async {
    await openViewer(
      tester,
      'f0223_koch_curve',
      locale: const Locale('es'),
      size: const Size(320, 640),
    );
    expect(find.text('Medir'), findsOneWidget);
    await tester.tap(find.byKey(_measure));
    await tester.pumpAndSettle();
    expect(bridge.requests, [false]);
    expect(
      find.text('Dimensión estimada: 1,2600. Conocida: 1,2619.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('bridge error is readable and the viewer remains usable', (
    tester,
  ) async {
    bridge.fails = true;
    await openViewer(tester, 'koch_snowflake');
    await tester.tap(find.byKey(_measure));
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel(RegExp('Could not load the measurement')),
      findsOneWidget,
    );
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.byKey(_measure), findsOneWidget);
    bridge.fails = false;
    await tester.tap(find.byKey(_measure));
    await tester.pumpAndSettle();
    expect(find.byKey(_ruler), findsOneWidget);
  });
}

class _Bridge implements RustLibApi {
  final requests = <bool>[];
  bool fails = false;

  @override
  Future<CoastlineMeasurement> crateApiCoastlineMeasure({
    required bool snowflake,
  }) async {
    requests.add(snowflake);
    if (fails) throw StateError('No measurement');
    return CoastlineMeasurement(
      depth: 8,
      curve: Float64List.fromList([0, 0, .5, .29, 1, 0]),
      readings: [
        CoastlineReading(
          denominator: 3,
          length: 4,
          marks: Float64List.fromList([0, 0, 1, 0]),
          logRuler: -1.1,
          logLength: 1.39,
          fittedLogLength: 1.39,
        ),
        CoastlineReading(
          denominator: 9,
          length: 5.333333,
          marks: Float64List.fromList([0, 0, .5, .29, 1, 0]),
          logRuler: -2.2,
          logLength: 1.67,
          fittedLogLength: 1.67,
        ),
      ],
      dimension: 1.26,
      knownDimension: 1.2618595,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
