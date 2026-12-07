import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_fractals/features/viewer/chrome/fractal_controls_hud.dart';

import '../helpers/fractal_controller_widget_harness.dart';
import '../helpers/overflow_guard.dart';

void main() {
  group('FractalControlsHud', () {
    late FractalControllerWidgetHarness harness;

    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      harness = FractalControllerWidgetHarness();
    });

    tearDown(() => harness.dispose());

    Widget buildTestWidget() =>
        harness.wrapScaffold(const FractalControlsHud());

    testWidgets('phone selection leaves one slider and reopens current values',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(375, 667);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      harness.controller.updateParam('iterations', 420);
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();
      final surface = find.byKey(const ValueKey('controlsHudSurface'));
      final expandedHeight = tester.getSize(surface).height;
      expect(find.byType(Slider), findsNothing,
          reason: 'phone starts with a parameter chooser, not many sliders');
      await tester.tap(find.text('Iterations'));
      await tester.pumpAndSettle();
      expect(find.byType(Slider), findsOneWidget);
      expect(find.text('Iterations'), findsOneWidget);
      expect(find.text('420'), findsOneWidget);
      expect(find.text('Bailout'), findsNothing);
      expect(tester.getSize(surface).height, lessThan(expandedHeight));
      await tester.drag(find.byType(Slider), const Offset(60, 0));
      await tester.pumpAndSettle();
      final edited = harness.controller.params['iterations'];
      expect(edited, isNot(420));
      await tester
          .tap(find.byKey(const ValueKey('controlsHudParameterChooser')));
      await tester.pumpAndSettle();
      expect(find.byType(Slider), findsNothing);
      expect(find.text('$edited'), findsOneWidget);
      await tester.tap(find.text('Iterations'));
      await tester.pumpAndSettle();
      expect(find.byType(Slider), findsOneWidget);
      expect(find.text('$edited'), findsOneWidget);
    });

    testWidgets('module without selected parameter returns to chooser',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(375, 667);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Iterations'));
      await tester.pumpAndSettle();
      final original = harness.controller.module;
      final other = harness.registry.modules
          .firstWhere((m) => !m.parameters.any((p) => p.id == 'iterations'));
      harness.controller.selectModule(other);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('controlsHudParameterChooser')),
          findsNothing);
      expect(find.text('Iterations'), findsNothing);
      expect(tester.takeException(), isNull);
      harness.controller.selectModule(original);
      await tester.pumpAndSettle();
      expect(find.byType(Slider), findsNothing,
          reason: 'invalid transient selection must not come back');
      expect(find.text('Iterations'), findsOneWidget);
    });

    for (final moduleId in ['mandelbrot', 'julia']) {
      testWidgets('$moduleId exposes only visible parameter rows on a phone',
          (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(360, 780);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        harness.controller.selectModule(harness.registry.byId(moduleId));
        await tester.pumpWidget(buildTestWidget());
        await tester.pumpAndSettle();

        expect(find.widgetWithText(TextButton, 'Iterations'), findsOneWidget);
        expect(find.widgetWithText(TextButton, 'Bailout'),
            moduleId == 'julia' ? findsOneWidget : findsNothing);
      });
    }

    testWidgets('renders visible Mandelbrot controls', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      // Should show iterations slider
      expect(find.text('Iterations'), findsOneWidget);
      expect(find.text('Bailout'), findsNothing);
      // The palette picker lives in the viewer tools, not the controls panel.
      expect(find.text('Palette'), findsNothing);
      // The viewer never paints a transparent fractal; export options own it.
      expect(find.text('Transparent background'), findsNothing);
      // Should show close button
      expect(find.byIcon(Icons.close_rounded), findsOneWidget);
    });

    testWidgets('action buttons are present', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      // Should show action buttons
      expect(find.text('Reset view'), findsOneWidget);
      expect(find.text('Reset parameters'), findsOneWidget);
      expect(find.text('Randomize'), findsOneWidget);
    });

    testWidgets('collapse hides controls and expand restores current values',
        (tester) async {
      harness.controller.updateParam('iterations', 420);
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      expect(find.text('Iterations'), findsOneWidget);
      expect(find.text('420'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.expand_more_rounded));
      await tester.pumpAndSettle();

      expect(find.text('Controls'), findsOneWidget);
      expect(find.text('Iterations'), findsNothing);
      expect(find.byIcon(Icons.close_rounded), findsOneWidget);
      expect(find.byIcon(Icons.expand_less_rounded), findsOneWidget);

      await tester.tap(find.byIcon(Icons.expand_less_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Iterations'), findsOneWidget);
      expect(find.text('420'), findsOneWidget);
    });

    testWidgets('dragging the handle snaps controls closed and open',
        (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      final handle = find.byKey(const ValueKey('controlsHudDragHandle'));
      expect(handle, findsOneWidget);
      final size = tester.getSize(handle);
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));

      await tester.drag(handle, const Offset(0, 20));
      await tester.pumpAndSettle();
      expect(find.text('Iterations'), findsOneWidget);

      await tester.drag(handle, const Offset(0, 64));
      await tester.pumpAndSettle();
      expect(find.text('Iterations'), findsNothing);
      expect(find.byIcon(Icons.expand_less_rounded), findsOneWidget);

      await tester.drag(handle, const Offset(0, -64));
      await tester.pumpAndSettle();
      expect(find.text('Iterations'), findsOneWidget);
      expect(find.byIcon(Icons.expand_more_rounded), findsOneWidget);
    });

    testWidgets('collapse action labels are localized and semantic',
        (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Collapse'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.expand_more_rounded));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Expand'), findsOneWidget);

      await tester.pumpWidget(harness.wrapScaffold(
        const FractalControlsHud(),
        locale: const Locale('es'),
      ));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Expandir'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.expand_less_rounded));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Contraer'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('offers no transparent fractal background', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      expect(find.text('Transparent background'), findsNothing);
      expect(find.text('Fondo transparente'), findsNothing);
      expect(harness.controller.transparentBackground, isFalse);
      expect(find.text('Fluid mode'), findsNothing);
    });

    testWidgets('kaleidoscope section toggles', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      // Kaleidoscope section should show toggle
      expect(find.text('Kaleidoscope'), findsOneWidget);

      // Toggle on - sectors and rotation sliders should appear
      await tester.tap(find.text('Kaleidoscope'));
      await tester.pumpAndSettle();
      expect(find.text('Sectors'), findsOneWidget);
      expect(find.text('Rotation'), findsOneWidget);
    });

    for (final scale in const [1.0, 1.3, 2.0]) {
      testWidgets('HUD survives a ${scale}x text scale on a narrow screen',
          (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 568));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        // The guard catches an overflow in a widget that is disposed before the
        // assertion runs, and names it — see test/helpers/overflow_guard.dart.
        await expectNoOverflow(
          () async {
            await tester.pumpWidget(
              MediaQuery(
                data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                child: buildTestWidget(),
              ),
            );
            await tester.pumpAndSettle();
          },
          reason: 'collapsed at $scale x',
        );

        await expectNoOverflow(
          () async {
            await tester.ensureVisible(find.text('Kaleidoscope'));
            await tester.tap(find.text('Kaleidoscope'));
            await tester.pumpAndSettle();
            expect(find.text('Sectors'), findsOneWidget);
          },
          reason: 'expanded at $scale x',
        );
      });
    }

    testWidgets('HUD labels localize to Spanish', (tester) async {
      await tester.pumpWidget(
        harness.wrapScaffold(
          const FractalControlsHud(),
          locale: const Locale('es'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kaleidoscopio'));
      await tester.pumpAndSettle();

      for (final label in const [
        'Restablecer vista',
        'Restablecer parámetros',
        'Aleatorizar',
        'Rotación',
      ]) {
        expect(find.text(label), findsWidgets, reason: label);
      }
      // The English source strings must be gone, not merely accompanied.
      for (final label in const [
        'Palette',
        'Fluid mode',
        'Transparent background',
        'Fondo transparente',
        'Randomize',
      ]) {
        expect(find.text(label), findsNothing, reason: label);
      }
    });

    testWidgets('the HUD close button keeps a 48px touch target',
        (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      // The only way to dismiss the HUD; the visible circle stays smaller.
      final target = find
          .ancestor(
            of: find.byIcon(Icons.close_rounded),
            matching: find.byType(GestureDetector),
          )
          .first;
      expect(target, findsOneWidget);
      final size = tester.getSize(target);
      expect(size.width, greaterThanOrEqualTo(48.0));
      expect(size.height, greaterThanOrEqualTo(48.0));
    });

    testWidgets('HUD sliders are draggable across a 48px band', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      final slider = find.byType(Slider).first;
      final rect = tester.getRect(slider);
      expect(rect.height, greaterThanOrEqualTo(48.0));

      // Land in the lower edge of the band rather than on the track itself:
      // this only registers if the whole box is hit-testable, not just the
      // 24px strip the compact SliderTheme would otherwise produce.
      harness.controller.updateParam('iterations', 350);
      await tester.pumpAndSettle();

      await tester
          .tapAt(Offset(rect.left + rect.width * 0.75, rect.bottom - 3));
      await tester.pumpAndSettle();

      expect(
        harness.controller.params['iterations'],
        isNot(350),
        reason: 'a tap inside the touch band did not reach the slider',
      );
    });

    testWidgets('every adjustable HUD control announces what it adjusts',
        (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kaleidoscope'));
      await tester.pumpAndSettle();

      final bare = <String>[];
      void walk(SemanticsNode node) {
        if (!node.isMergedIntoParent) {
          final data = node.getSemanticsData();
          // Sliders carry increase/decrease; a scroll container legitimately
          // has no name, so only adjustable controls are checked here.
          final adjustable = data.flagsCollection.isSlider;
          if (adjustable && data.label.isEmpty) {
            bare.add('value="${data.value}"');
          }
        }
        node.visitChildren((child) {
          walk(child);
          return true;
        });
      }

      // ignore: deprecated_member_use
      walk(tester.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode!);

      expect(
        bare,
        isEmpty,
        reason: 'slider thumbs surfaced without the parameter name',
      );
      for (final label in const [
        'Iterations',
        'Kaleidoscope sectors',
        'Kaleidoscope rotation',
      ]) {
        expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
      }

      handle.dispose();
    });

    testWidgets('every sectors detent lands on a distinct sector count',
        (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kaleidoscope'));
      await tester.pumpAndSettle();

      final sectorsSlider = find.descendant(
        of: find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == 'Kaleidoscope sectors',
        ),
        matching: find.byType(Slider),
      );
      expect(sectorsSlider, findsOneWidget);

      final slider = tester.widget<Slider>(sectorsSlider);
      final divisions = slider.divisions!;
      final step = (slider.max - slider.min) / divisions;

      // setKaleidoscopeSectors snaps odd values down, so two adjacent detents
      // that differ by 1 collapse onto the same count and one of them is a
      // dead stop the user can drag to but never land on.
      final reachable = <int>{};
      for (var i = 0; i <= divisions; i++) {
        harness.controller
            .setKaleidoscopeSectors((slider.min + i * step).round());
        reachable.add(harness.controller.kaleidoscopeSectors);
      }

      expect(
        reachable.length,
        divisions + 1,
        reason: 'only ${reachable.length} of ${divisions + 1} detents are live',
      );
    });

    testWidgets('sliders update controller params', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      // Find the iterations slider
      final slider = find.byType(Slider).first;
      expect(slider, findsOneWidget);

      // Get initial value
      final initialValue = harness.controller.params['iterations'] as int;
      expect(initialValue, greaterThan(0));

      // Drag slider right to increase
      await tester.timedDrag(
        slider,
        const Offset(100, 0), // drag right
        const Duration(milliseconds: 200),
      );
      await tester.pumpAndSettle();

      // Value should have changed
      final newValue = harness.controller.params['iterations'] as int;
      expect(newValue, isNot(equals(initialValue)));
    });

    testWidgets('close button triggers onClose callback', (tester) async {
      bool closed = false;

      await tester.pumpWidget(
        harness.wrapScaffold(FractalControlsHud(onClose: () => closed = true)),
      );
      await tester.pumpAndSettle();

      // Tap close button
      await tester.tap(find.byIcon(Icons.close_rounded));
      expect(closed, isTrue);
    });
  });
}
