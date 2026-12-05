import 'package:flutter/material.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/features/auto_explore/auto_explore_service.dart';
import 'package:flutter_fractals/features/renderer/widgets/renderer/fractal_renderer.dart';
import 'package:flutter_fractals/features/viewer/fractal_viewer_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/viewer_test_app.dart';

void main() {
  const minute = Duration(minutes: 1);
  const thirtyMinutes = Duration(minutes: 30);
  final firstNote = find.text('You have been exploring for 30 minutes.');
  final secondNote = find.text('You have been exploring for 60 minutes.');

  Future<void> openViewer(WidgetTester tester,
      {bool enabled = true, double? textScale}) async {
    SharedPreferences.setMockInitialValues({
      if (enabled) 'exploration_reminder_enabled': true,
      'exploration_reminder_minutes': 30,
    });
    await tester.pumpWidget(await viewerTestApp(
      home: const FractalViewerScreen(restoreViewerSession: false),
      textScale: textScale,
    ));
    // Settle the route at the same clock time used to start counting.
    await tester.pump();
  }

  testWidgets('Opt-out never shows a reminder, even after 60 minutes',
      (tester) async {
    await openViewer(tester, enabled: false);
    await tester.pump(thirtyMinutes);
    expect(firstNote, findsNothing);
    await tester.pump(thirtyMinutes);
    expect(find.textContaining('You have been exploring'), findsNothing);
  });

  testWidgets('Reminder repeats, is announced and dismissible without pausing',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await openViewer(tester);
    await tester.pump(thirtyMinutes - const Duration(seconds: 1));
    expect(firstNote, findsNothing);

    final play = find.byKey(const ValueKey('viewerPlayButton'));
    final autoExplore = tester.element(play).read<AutoExploreService>();
    await tester.tap(play);
    await tester.pump(const Duration(seconds: 1));
    expect(firstNote, findsOneWidget);
    // A floating note should not create a full-width opaque system-bar surface.
    expect(find.byKey(const Key('viewerNavigationBarSurface')), findsNothing);
    expect(find.bySemanticsLabel('You have been exploring for 30 minutes.'),
        findsOneWidget);
    expect(
      find.ancestor(
        of: firstNote,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Semantics && widget.properties.liveRegion == true,
        ),
      ),
      findsOneWidget,
    );
    expect(
        tester
            .widget<FractalRenderer>(find.byType(FractalRenderer))
            .animationEnabled,
        isTrue);
    expect(autoExplore.isExploring, isTrue);
    expect(autoExplore.isPaused, isFalse);

    await tester.tap(find.widgetWithText(TextButton, 'Dismiss'));
    await tester.pump();
    expect(firstNote, findsNothing);
    expect(autoExplore.isPaused, isFalse);

    // Avoid simulating every auto-explore frame across the next half hour.
    autoExplore.pause();
    await tester.pump(thirtyMinutes - const Duration(seconds: 1));
    expect(secondNote, findsNothing);
    autoExplore.resume();
    await tester.pump(const Duration(seconds: 1));
    expect(secondNote, findsOneWidget);
    expect(autoExplore.isExploring, isTrue);
    expect(autoExplore.isPaused, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
    semantics.dispose();
  });

  testWidgets('The reminder leaves the camera looper actions reachable',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(411, 914));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await openViewer(tester);
    final viewer = find.byType(FractalViewerScreen);
    final controller = tester.element(viewer).read<FractalController>();
    controller.selectModule(controller.registry.byId('julia'), animate: false);
    await tester.pumpAndSettle();
    await tester.longPress(find.byKey(const ValueKey('viewerPlayButton')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('looperSetAButton')));
    controller.updateZoom(2);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('looperSetBButton')));
    await tester.pump();

    final export = find.byKey(const ValueKey('looperExportGifButton'));
    await tester.ensureVisible(export);
    await tester.pump();
    expect(tester.widget<OutlinedButton>(export).onPressed, isNotNull);
    expect(export.hitTestable(), findsOneWidget);

    await tester.pump(thirtyMinutes);
    expect(firstNote, findsOneWidget);
    await tester.ensureVisible(export);
    await tester.pump();
    expect(export.hitTestable(), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Dismiss').hitTestable(),
        findsOneWidget);
  });

  testWidgets('The looper can still be closed on short screens at large text',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(411, 914);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await openViewer(tester, textScale: 1.5);
    await tester.pumpAndSettle();
    await tester.longPress(find.byKey(const ValueKey('viewerPlayButton')));
    tester.view.physicalSize = const Size(650, 260);
    await tester.pumpAndSettle();

    final close = find.byTooltip('Close');
    expect(close.hitTestable(), findsOneWidget);
    await tester.pump(thirtyMinutes);
    expect(firstNote, findsOneWidget);
    expect(close.hitTestable(), findsOneWidget);
    await tester.tap(close);
    await tester.pumpAndSettle();
    expect(close, findsNothing);
  });

  testWidgets('The reminder can be read and dismissed at 3x text size',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final semantics = tester.ensureSemantics();
    await openViewer(tester, textScale: 3.0);
    await tester.pump(thirtyMinutes);
    expect(tester.takeException(), isNull);
    expect(find.bySemanticsLabel('You have been exploring for 30 minutes.'),
        findsOneWidget);
    final dismiss = find.widgetWithText(TextButton, 'Dismiss').hitTestable();
    expect(dismiss, findsOneWidget);
    await tester.tap(dismiss);
    await tester.pump();
    expect(firstNote, findsNothing);
    semantics.dispose();
  });

  testWidgets('Five minutes in background reset the viewing countdown',
      (tester) async {
    await openViewer(tester);
    await tester.pump(const Duration(minutes: 29));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(minutes: 5));
    expect(firstNote, findsNothing);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump(const Duration(minutes: 29));
    expect(firstNote, findsNothing);
    await tester.pump(minute);
    expect(firstNote, findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final (breakMinutes, remainingMinutes) in [(4, 1), (5, 30)]) {
    testWidgets(
        'A covering route for $breakMinutes minutes leaves '
        '$remainingMinutes minutes on the countdown', (tester) async {
      await openViewer(tester);
      await tester.pump(const Duration(minutes: 29));
      final navigator =
          Navigator.of(tester.element(find.byType(FractalViewerScreen)));
      navigator.push<void>(MaterialPageRoute(builder: (_) => const Scaffold()));
      await tester.pump();
      await tester.pump(Duration(minutes: breakMinutes));
      expect(firstNote, findsNothing);

      navigator.pop();
      await tester.pump();
      await tester.pump(
          Duration(minutes: remainingMinutes) - const Duration(seconds: 1));
      expect(firstNote, findsNothing);
      await tester.pump(const Duration(seconds: 1));
      expect(firstNote, findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
