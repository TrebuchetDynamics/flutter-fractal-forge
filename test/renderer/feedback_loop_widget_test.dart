import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_fractals/features/renderer/widgets/renderer/fractal_renderer.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fractal_controller_widget_harness.dart';

Future<void> _published(WidgetTester tester, String label) async {
  // The engine decodes pixels outside the fake clock. Bound the wait even if
  // the requested frame is never published.
  for (var attempt = 0; attempt < 60; attempt++) {
    await tester.pump();
    if (find.text(label).evaluate().isNotEmpty) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
  }
  expect(find.text(label), findsOneWidget);
}

Future<Finder> _enabledStep(WidgetTester tester) async {
  final step = find.widgetWithText(FilledButton, 'Step');
  for (var attempt = 0; attempt < 60; attempt++) {
    if (tester.widget<FilledButton>(step).onPressed != null) return step;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  expect(tester.widget<FilledButton>(step).onPressed, isNotNull);
  return step;
}

void main() {
  late FractalControllerWidgetHarness harness;
  late GlobalKey boundary;

  setUp(() {
    harness = FractalControllerWidgetHarness();
    harness.controller.selectModule(harness.registry.byId('feedback_loop'));
    boundary = GlobalKey();
  });
  tearDown(() => harness.dispose());

  Future<void> open(
    WidgetTester tester, {
    bool reduced = false,
    Locale locale = const Locale('en'),
  }) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(
      harness.wrapScaffold(
        MediaQuery(
          data: MediaQueryData(disableAnimations: reduced),
          child: FractalRenderer(boundaryKey: boundary),
        ),
        locale: locale,
      ),
    );
  }

  testWidgets(
    'Spanish reduced motion stays still and Step publishes one frame',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await open(tester, reduced: true, locale: const Locale('es'));
      await _published(tester, 'Fotograma 48');
      expect(
        find.textContaining('El movimiento reducido está activado'),
        findsOneWidget,
      );
      expect(find.text('Reproducir'), findsNothing);
      final canvas = find.bySemanticsLabel('Bucle de realimentación');
      expect(
        tester.getSemantics(canvas).getSemanticsData().value,
        matches(RegExp(r'^Rotación 3°, escala 0,97, atenuación 2\s?%')),
      );
      semantics.dispose();
      final raster = tester.widget<RawImage>(find.byType(RawImage)).image;
      await tester.pump(const Duration(seconds: 2));
      expect(SchedulerBinding.instance.transientCallbackCount, 0);
      expect(
        tester.widget<RawImage>(find.byType(RawImage)).image,
        same(raster),
      );
      await tester.tap(find.text('Avanzar'));
      await _published(tester, 'Fotograma 49');
      expect(
        tester.widget<RawImage>(find.byType(RawImage)).image,
        isNot(same(raster)),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(SchedulerBinding.instance.transientCallbackCount, 0);
      expect(find.text('Fotograma 49'), findsOneWidget);
    },
  );

  testWidgets('resize retains the image; background stops pending playback', (
    tester,
  ) async {
    await open(tester);
    await _published(tester, 'Frame 48');
    final original = tester.widget<RawImage>(find.byType(RawImage)).image;
    final size = tester.getSize(find.byKey(boundary));
    await tester.binding.setSurfaceSize(const Size(400, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pump();
    expect(tester.getSize(find.byKey(boundary)), isNot(size));
    expect(
      tester.widget<RawImage>(find.byType(RawImage)).image,
      same(original),
    );

    await tester.tap(find.text('Play'));
    await tester.pump();
    expect(find.text('Pause'), findsOneWidget);
    expect(find.text('Frame 48'), findsNothing);
    // Start the next raster, then background before image decode publishes it.
    await tester.pump(const Duration(milliseconds: 33));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 1));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _published(tester, 'Frame 48');
    expect(find.text('Play'), findsOneWidget);
    expect(
      tester.widget<RawImage>(find.byType(RawImage)).image,
      same(original),
    );

    // Wait for the cancelled in-flight upload to release the Step button.
    final step = await _enabledStep(tester);
    await tester.tap(step);
    await _published(tester, 'Frame 49');
    await tester.tap(find.text('Reset feedback'));
    await tester.pump();
    expect(find.text('Frame 0'), findsOneWidget);
    final canvas = tester.widget<ColoredBox>(
      find.descendant(
        of: find.byKey(boundary),
        matching: find.byType(ColoredBox),
      ),
    );
    expect(canvas.color, Colors.black);
    expect(find.byType(RawImage), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Reset discards a pending playback frame and keeps export black',
    (tester) async {
      await open(tester);
      await _published(tester, 'Frame 48');
      await tester.tap(find.text('Play'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 33));
      await tester.tap(find.text('Reset feedback'));
      await _published(tester, 'Frame 0');
      final artwork = find.byKey(boundary);
      expect(artwork, findsOneWidget);
      expect(
        find.descendant(of: artwork, matching: find.byType(RawImage)),
        findsNothing,
      );
      expect(
        find.descendant(of: artwork, matching: find.byType(FilledButton)),
        findsNothing,
      );

      final step = await _enabledStep(tester);
      expect(find.text('Frame 0'), findsOneWidget);
      expect(find.byType(RawImage), findsNothing);
      await tester.tap(step);
      await _published(tester, 'Frame 1');
      expect(
        find.descendant(of: artwork, matching: find.byType(RawImage)),
        findsOneWidget,
      );
    },
  );
}
