import 'package:flutter/material.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/core/modules/fractal_module.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/features/auto_explore/auto_explore_service.dart';
import 'package:flutter_fractals/features/viewer/fractal_viewer_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/viewer_test_app.dart';

// Keep the real handoff, but restrict picks to fast, synchronous modules.
class _TourRegistry extends ModuleRegistry {
  _TourRegistry(this._modules);

  final List<FractalModule> _modules;

  @override
  List<FractalModule> get modules => _modules;
}

void main() {
  const dive = Duration(minutes: 3);
  final finished = find.text('Tour finished');

  Future<(FractalController, AutoExploreService)> startTour(
    WidgetTester tester, {
    int length = 5,
    bool fullscreen = false,
    Locale locale = const Locale('en'),
  }) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    SharedPreferences.setMockInitialValues({
      'accessibility_reduced_motion': true,
      'auto_explore_continue_to_next': true,
      'auto_explore_tour_length': length,
    });
    final registry = ModuleRegistry();
    final controller = FractalController(_TourRegistry([
      registry.byId('mandelbulb'),
      registry.byId('mandelbox'),
    ]));
    addTearDown(controller.dispose);
    await tester.pumpWidget(await viewerTestApp(
      home: const FractalViewerScreen(),
      controller: controller,
      locale: locale,
    ));
    await tester.pumpAndSettle();
    final play = find.byKey(const ValueKey('viewerPlayButton'));
    final service = tester.element(play).read<AutoExploreService>();
    await tester.tap(play);
    await tester.pumpAndSettle();
    expect(service.isExploring, isTrue);

    if (fullscreen) {
      await tester.tap(find.byKey(const ValueKey('viewerToolsButton')));
      await tester.pumpAndSettle();
      final enter = find.byKey(const ValueKey('viewerFullscreenButton'));
      await tester.ensureVisible(enter);
      await tester.tap(enter);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('viewerFabColumn')), findsNothing);
    }
    return (controller, service);
  }

  Future<void> expectJump(WidgetTester tester, FractalController controller,
      AutoExploreService service) async {
    final current = controller.module;
    await tester.pump(dive);
    expect(controller.module, isNot(same(current)));
    expect(service.isExploring, isTrue);
    expect(finished, findsNothing);
  }

  Future<void> expectStop(WidgetTester tester, FractalController controller,
      AutoExploreService service, String message) async {
    final last = controller.module;
    await tester.pump(dive);
    expect(service.isExploring, isFalse);
    expect(controller.module, same(last));
    expect(find.text(message), findsOneWidget);
    expect(find.bySemanticsLabel(message), findsOneWidget);
  }

  testWidgets('a five-fractal tour stops in fullscreen; Continue starts anew',
      (tester) async {
    final semantics = tester.ensureSemantics();
    final (controller, service) = await startTour(tester, fullscreen: true);
    for (var i = 0; i < 4; i++) {
      await expectJump(tester, controller, service);
    }
    await expectStop(tester, controller, service, 'Tour finished');
    final last = controller.module;
    await tester.pump(dive);
    expect(controller.module, same(last));
    expect(
        find.byTooltip('Exit fullscreen view').hitTestable(), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Continue'));
    await tester.pump();
    expect(service.isExploring, isTrue);
    expect(controller.module, same(last));
    expect(finished, findsNothing);
    for (var i = 0; i < 4; i++) {
      await expectJump(tester, controller, service);
    }
    await expectStop(tester, controller, service, 'Tour finished');
    semantics.dispose();
  });

  testWidgets('Endless keeps exploring after 25 completed dives',
      (tester) async {
    final (controller, service) = await startTour(tester, length: 0);
    for (var i = 0; i < 25; i++) {
      await expectJump(tester, controller, service);
    }
  });

  for (final interrupt in ['stop', 'pause', 'gesture']) {
    testWidgets('$interrupt resets the tour and the next note is localized',
        (tester) async {
      final semantics = tester.ensureSemantics();
      final (controller, service) = await startTour(
        tester,
        locale: const Locale('es'),
      );
      await expectJump(tester, controller, service);
      switch (interrupt) {
        case 'stop':
          service.stop();
          service.start();
        case 'pause':
          service.pause();
          service.resume();
        case 'gesture':
          // The viewer hides its chrome while a continuous tour runs, and the
          // touch that reveals it does not reach the canvas. Reveal it first.
          final chrome = tester
              .widget(find.byKey(const Key('viewerAmbientChrome')).first);
          final hidden = chrome is AnimatedOpacity
              ? chrome.opacity == 0
              : (chrome as Opacity).opacity == 0;
          if (hidden) {
            await tester.tapAt(const Offset(400, 300));
            await tester.pump();
          }
          final gesture = await tester.startGesture(const Offset(400, 300));
          await gesture.moveBy(const Offset(40, 0));
          expect(service.pausedByUserCorrection, isTrue);
          await gesture.up();
      }
      await tester.pump();
      for (var i = 0; i < 4; i++) {
        await expectJump(tester, controller, service);
        expect(find.text('Recorrido terminado'), findsNothing);
      }
      await expectStop(tester, controller, service, 'Recorrido terminado');
      expect(find.widgetWithText(TextButton, 'Continuar'), findsOneWidget);
      semantics.dispose();
    });
  }
}
