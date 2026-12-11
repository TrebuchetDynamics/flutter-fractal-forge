import 'package:flutter/material.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/core/services/platform/accessibility_service.dart';
import 'package:flutter_fractals/features/renderer/widgets/renderer/fractal_renderer.dart';
import 'package:flutter_fractals/features/viewer/fractal_viewer_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/viewer_test_app.dart';

void main() {
  final readout = find.byKey(const Key('viewerZoomScale'));
  const molecule =
      'If the starting view were 1 metre wide, this view would be about the width of a glucose molecule.';
  late FractalController controller;
  late AccessibilityService accessibility;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    controller = FractalController(ModuleRegistry());
    accessibility = await AccessibilityService.create();
  });

  tearDown(() {
    controller.dispose();
    accessibility.dispose();
  });

  Future<void> open(WidgetTester tester,
      {Locale locale = const Locale('en'), bool captureMode = false}) async {
    await tester.pumpWidget(await viewerTestApp(
      home: FractalViewerScreen(captureMode: captureMode),
      controller: controller,
      accessibility: accessibility,
      locale: locale,
    ));
    await tester.pump();
  }

  testWidgets('2D readout has spoken zoom and an opt-in comparison',
      (tester) async {
    controller.updateZoom(1e9);
    await open(tester);

    expect(find.text('10⁹×'), findsOneWidget);
    expect(
        tester.getSemantics(readout).label, 'Zoom about 10 to the power of 9.');
    expect(find.textContaining('glucose molecule', findRichText: true),
        findsNothing);

    await accessibility.setZoomSizeComparison(true);
    await tester.pump();

    expect(find.textContaining(molecule, findRichText: true), findsOneWidget);
    expect(tester.getSemantics(readout).label,
        'Zoom about 10 to the power of 9. $molecule');
  });

  testWidgets('keeps the live region stable until a canvas gesture settles',
      (tester) async {
    await open(tester);
    final renderer =
        tester.widget<FractalRenderer>(find.byType(FractalRenderer));
    renderer.onUserInteractionStart!();
    controller.updateZoom(10);
    await tester.pump();
    final held = tester.getSemantics(readout);
    expect(held.label, 'Zoom about 10 to the power of 0.');
    expect(held.flagsCollection.isLiveRegion, isTrue);
    expect(
        find.ancestor(
            of: readout,
            matching: find.byWidgetPredicate(
                (widget) => widget is Opacity && widget.opacity == 0)),
        findsOneWidget);
    controller.updateZoom(1000);
    await tester.pump();
    expect(
        tester.getSemantics(readout).label, 'Zoom about 10 to the power of 0.');

    renderer.onUserInteractionEnd!();
    await tester.pump();
    expect(
        tester.getSemantics(readout).label, 'Zoom about 10 to the power of 3.');
    expect(find.text('10³×'), findsOneWidget);
  });

  testWidgets('does not show a readout in 3D', (tester) async {
    await accessibility.setZoomSizeComparison(true);
    controller.selectModule(controller.registry.byId('mandelbulb'),
        animate: false);
    controller.updateZoom(1000);
    await open(tester);
    expect(readout, findsNothing);
  });

  testWidgets('honors chrome-free capture mode', (tester) async {
    await open(tester, captureMode: true);
    expect(readout, findsNothing);
  });

  testWidgets(
      'Spanish readout speaks the hypothetical comparison at phone width',
      (tester) async {
    tester.view.physicalSize = const Size(320, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    controller.updateZoom(1e6);
    await accessibility.setZoomSizeComparison(true);
    await open(tester, locale: const Locale('es'));
    expect(find.textContaining('10⁶×', findRichText: true), findsOneWidget);
    expect(tester.getSemantics(readout).label,
        contains('Si la vista inicial midiera un metro de ancho'));
    expect(tester.getSemantics(readout).label, contains('una bacteria'));
    expect(tester.takeException(), isNull);
  });
}
