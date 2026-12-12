import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_fractals/core/models/attractor_trajectory_settings.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/core/theme/app_theme.dart';
import 'package:flutter_fractals/features/looper/looper_controller.dart';
import 'package:flutter_fractals/features/looper/looper_sheet.dart';
import 'package:flutter_fractals/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../helpers/overflow_guard.dart';
import '../../helpers/ui_overlay_capture_harness.dart';
import '../semantics/interactive_name_audit.dart';
import '../shared/a11y_test_helpers.dart';

void main() {
  testWidgets('the inline editor has usable scroll space at 320x568 and 3x',
      (tester) async {
    final manifest = jsonDecode(
      File('test/fixtures/ui_overlay_capture_matrix.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final row =
        (manifest['rows'] as List).cast<Map<String, dynamic>>().singleWhere(
              (row) => row['id'] == 'looper-ready--stress--320x568',
            );
    await loadOverlayCaptureFonts(tester);
    final result = await captureOverlayRow(tester, row);
    expect(result.failures, isEmpty);
  });

  group('LooperSheet accessibility', () {
    late ModuleRegistry registry;
    late FractalController fractal;
    late LooperController looper;

    setUp(() {
      registry = ModuleRegistry();
      fractal = FractalController(registry);
      looper = LooperController(controller: fractal);
    });

    tearDown(() {
      looper.dispose();
      fractal.dispose();
    });

    Future<void> pumpSheet(
      WidgetTester tester, {
      double textScale = 1.0,
      Size? size,
      Locale locale = const Locale('en'),
      int points = 0,
    }) async {
      if (size != null) {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));
      }
      for (var i = 0; i < points; i++) {
        looper.addPointFromCurrent();
      }
      // Keep pre-seeded sheets in the ready state so audits cover both actions.
      if (points >= 2) {
        final view = fractal.view;
        fractal.updateZoom(view.zoom * 1.5);
        looper.setBFromCurrent();
        fractal.updateView(view);
      }
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<FractalController>.value(value: fractal),
          Provider<ModuleRegistry>.value(value: registry),
        ],
        child: MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.dark,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Scaffold(
            body: LooperSheet(
              controller: looper,
              isExporting: false,
              onClose: () {},
              onExportGif: () {},
            ),
          ),
        ),
      ));
      await pumpAccessibilityTestFrames(tester);
    }

    testWidgets('every control is named exactly once', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpSheet(tester, points: 4);
      final root = semanticsRoot(tester);

      expect(operableControlNames(root),
          containsAll(['Set A', 'Preview', 'Export GIF']),
          reason:
              'the audit must cover the sheet and its enabled loop actions');
      expect(findUnnamedControls(root).map((c) => '$c').toList(), isEmpty);
      expect(findStackedStops(root), isEmpty);
      expect(findUnnamedSliders(root), isEmpty);

      handle.dispose();
      await disposeAccessibilityTestWidget(tester);
    });

    testWidgets('guides the camera keyframe workflow', (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await pumpSheet(tester);
        final status = find.byKey(const ValueKey('looperWorkflowStatus'));
        expect(
            tester.getSemantics(status).flagsCollection.isLiveRegion, isTrue);
        expect(
          find.text('Move to a starting view, then set A.'),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const ValueKey('looperSetAButton')));
        await tester.pump();
        expect(
          find.text('Move to the next view, then set B.'),
          findsOneWidget,
        );

        fractal.updateZoom(1.5);
        await tester.tap(find.byKey(const ValueKey('looperSetBButton')));
        await tester.pump();
        expect(
          find.text('2 keyframes ready. Preview the loop or export it.'),
          findsOneWidget,
        );
        expect(
            tester.getSemantics(status).flagsCollection.isLiveRegion, isTrue);
      } finally {
        semantics.dispose();
      }
    });

    testWidgets('Tab reaches editor actions with a fixed Close above the body',
        (tester) async {
      await pumpSheet(tester,
          points: 4, textScale: 2, size: const Size(411, 457));
      final close = find.byTooltip('Close');
      final closePosition = tester.getTopLeft(close);
      final export = find.byKey(const ValueKey('looperExportGifButton'));
      expect(export.hitTestable(), findsNothing);
      final actions = [
        close,
        find.widgetWithText(ChoiceChip, 'A/B loop'),
        find.widgetWithText(ChoiceChip, 'Seamless zoom'),
        for (final name in [
          'SetA',
          'RandomizeA',
          'SetB',
          'RandomizeB',
          'AddPoint',
          'AddRandomPoint',
          'Preview',
          'ExportGif',
        ])
          find.byKey(ValueKey('looper${name}Button')),
        for (final point in ['C', 'D']) ...[
          find.widgetWithText(InputChip, 'Update $point'),
          find.byTooltip('Remove keyframe $point'),
        ],
        for (final index in [2, 3])
          find.byKey(ValueKey('looperRandomizePoint$index')),
        find.byKey(const ValueKey('looperDurationSlider')),
      ];
      final actionElements = {
        for (final action in actions) tester.element(action): action,
      };
      final reached = <Finder>[];
      for (var i = 0; i < actions.length; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        final focused = FocusManager.instance.primaryFocus!.context! as Element;
        // Use the closest match: a Remove button is inside its Update chip.
        var action = actionElements[focused];
        focused.visitAncestorElements((ancestor) {
          action ??= actionElements[ancestor];
          return action == null;
        });
        expect(action, isNotNull, reason: 'Tab left the editor controls');
        reached.add(action!);
        expect(tester.getTopLeft(close), closePosition);
      }
      expect(reached.first, close);
      expect(reached, unorderedEquals(actions));
      expect(export.hitTestable(), findsOneWidget);
      expect(close.hitTestable(), findsOneWidget);
    });

    for (final locale in const [Locale('en'), Locale('es')]) {
      testWidgets('announces identical keyframes and recovers in $locale',
          (tester) async {
        final handle = tester.ensureSemantics();
        await pumpSheet(tester, locale: locale, size: const Size(411, 914));
        final setB = find.byKey(const ValueKey('looperSetBButton'));
        final status = find.byKey(const ValueKey('looperWorkflowStatus'));
        final preview = find.byKey(const ValueKey('looperPreviewButton'));
        final exportGif = find.byKey(const ValueKey('looperExportGifButton'));
        final isEnglish = locale.languageCode == 'en';
        final identicalHint = isEnglish
            ? 'All keyframes are the same. Move the view or change a parameter, then set B again.'
            : 'Todos los fotogramas clave son iguales. Mueve la vista o cambia un parámetro y vuelve a fijar B.';
        final readyHint = isEnglish
            ? '2 keyframes ready. Preview the loop or export it.'
            : '2 fotogramas clave listos. Previsualiza el bucle o expórtalo.';

        await tester.tap(find.byKey(const ValueKey('looperSetAButton')));
        await tester.pump();
        await tester.tap(setB);
        await tester.pump();

        expect(find.descendant(of: status, matching: find.text(identicalHint)),
            findsOneWidget);
        expect(tester.widget<Semantics>(status).properties.liveRegion, isTrue);
        expect(tester.getSemantics(status).label, identicalHint);
        expect(tester.widget<FilledButton>(preview).onPressed, isNull);
        expect(tester.widget<OutlinedButton>(exportGif).onPressed, isNull);

        fractal.updateZoom(1.5);
        await tester.pump();
        expect(tester.getSemantics(status).label, identicalHint);
        await tester.tap(setB);
        await tester.pump();

        expect(find.descendant(of: status, matching: find.text(readyHint)),
            findsOneWidget);
        expect(tester.getSemantics(status).label, readyHint);
        expect(tester.widget<FilledButton>(preview).onPressed, isNotNull);
        expect(tester.widget<OutlinedButton>(exportGif).onPressed, isNotNull);

        handle.dispose();
        await disposeAccessibilityTestWidget(tester);
      });
    }

    testWidgets('removing the only different keyframe stops preview',
        (tester) async {
      looper.setAFromCurrent();
      looper.setBFromCurrent();
      fractal.updateZoom(1.5);
      looper.addPointFromCurrent();
      await pumpSheet(tester);

      final preview = find.byKey(const ValueKey('looperPreviewButton'));
      await tester.ensureVisible(preview);
      await tester.tap(preview);
      await tester.pump();
      expect(looper.isPlaying, isTrue);

      final remove = find.byTooltip('Remove keyframe C');
      await tester.ensureVisible(remove);
      await tester.tap(remove);
      await tester.pump();
      expect(looper.hasIdenticalKeyframes, isTrue);
      expect(looper.isPlaying, isFalse);
      expect(tester.widget<FilledButton>(preview).onPressed, isNull);

      await disposeAccessibilityTestWidget(tester);
    });

    // The slider carried only its value, so it announced "6s" and never said
    // what the six seconds were. findUnnamedSliders does not catch this: the
    // value string counts as a label, so the check has to name the label.
    testWidgets('randomizing A works from an empty list without moving viewer',
        (tester) async {
      await pumpSheet(tester, size: const Size(320, 568));
      final originalView = fractal.view;
      final originalParams = Map<String, Object>.from(fractal.params);
      final action = find.byKey(const ValueKey('looperRandomizeAButton'));
      expect(tester.getSize(action).width, greaterThanOrEqualTo(48));
      expect(tester.getSize(action).height, greaterThanOrEqualTo(48));
      Focus.of(tester.element(
              find.descendant(of: action, matching: find.byType(Icon)).first))
          .requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(looper.points, hasLength(1));
      expect(fractal.view.pan.x, originalView.pan.x);
      expect(fractal.view.pan.y, originalView.pan.y);
      expect(fractal.view.zoom, originalView.zoom);
      expect(fractal.params, originalParams);
      expect(find.byKey(const ValueKey('looperSetAButton')), findsOneWidget);
      final bAction = find.byKey(const ValueKey('looperRandomizeBButton'));
      expect(tester.widget<IconButton>(bAction).onPressed, isNotNull);
      await tester.tap(bAction);
      await tester.pump();
      expect(looper.points, hasLength(2));
    });

    testWidgets('GIF remains the looper export format', (tester) async {
      await pumpSheet(tester, points: 2);

      expect(find.text('Export GIF'), findsOneWidget);
      expect(find.textContaining('MP4'), findsNothing);
    });

    testWidgets('the duration slider says what it adjusts', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpSheet(tester);

      final names = operableControlNames(semanticsRoot(tester));
      expect(names.where((n) => n.contains('Duration')), isNotEmpty,
          reason: 'the duration slider announces its value but not its name');

      handle.dispose();
      await disposeAccessibilityTestWidget(tester);
    });

    // Each keyframe chip carries a delete affordance. Unnamed they all announce
    // the bare word "Delete", so a screen reader hears the same name once per
    // keyframe with no way to tell which one it is about to remove.
    testWidgets('each keyframe delete names its keyframe', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpSheet(tester, points: 4);

      final names = operableControlNames(semanticsRoot(tester));
      final deletes = names.where((n) => n.startsWith('Remove ')).toList();
      expect(deletes.length, greaterThanOrEqualTo(2));
      expect(deletes.toSet().length, deletes.length,
          reason: 'two delete actions announce the same name: $deletes');
      expect(names, isNot(contains('Delete')));

      handle.dispose();
      await disposeAccessibilityTestWidget(tester);
    });

    // The Duration row was a Text, a Spacer and a second Text with nothing
    // bounding either side, so it ran off the right edge from a 1.3x text scale
    // upward: 31px at 1.3x on a 360-wide screen, 547px at 3.0x on a 320-wide
    // one. Point count does not affect it, but it is varied here because the
    // chip Wrap above only exists once keyframes are set.
    for (final locale in const [Locale('en'), Locale('es')]) {
      for (final points in const [0, 4]) {
        for (final scale in const [1.0, 1.3, 2.0, 3.0]) {
          for (final size in const [
            Size(360, 640),
            Size(320, 568),
            Size(640, 360),
          ]) {
            testWidgets(
                'no overflow $locale with $points points at ${scale}x on $size',
                (tester) async {
              await expectNoOverflow(
                () => pumpSheet(tester,
                    textScale: scale,
                    size: size,
                    points: points,
                    locale: locale),
                reason: '$points points at ${scale}x on $size',
              );
              final keys = [
                'looperRandomizeAButton',
                'looperRandomizeBButton',
                if (points == 4) ...[
                  'looperRandomizePoint2',
                  'looperRandomizePoint3',
                  'looperAddRandomPointButton',
                ],
              ];
              for (var i = 0; i < keys.length; i++) {
                final action = find.byKey(ValueKey(keys[i]));
                await tester.ensureVisible(action);
                await tester.pump();
                expect(tester.getSize(action).width, greaterThanOrEqualTo(48));
                expect(tester.getSize(action).height, greaterThanOrEqualTo(48));
                if (i < 4) {
                  final label = String.fromCharCode(65 + i);
                  expect(
                      tester.widget<IconButton>(action).tooltip,
                      locale.languageCode == 'en'
                          ? 'Randomize $label'
                          : 'Aleatorizar $label');
                }
              }
              if (points == 4) {
                final prior = looper.points;
                final cAction =
                    find.byKey(const ValueKey('looperRandomizePoint2'));
                await tester.ensureVisible(cAction);
                Focus.of(tester.element(find
                        .descendant(of: cAction, matching: find.byType(Icon))
                        .first))
                    .requestFocus();
                await tester.pump();
                await tester.sendKeyEvent(LogicalKeyboardKey.enter);
                await tester.pump();
                expect(looper.points[2], isNot(same(prior[2])));
                for (final i in [0, 1, 3]) {
                  expect(looper.points[i], same(prior[i]));
                }

                fractal.selectModule(registry.byId('thomas_attractor'),
                    animate: false);
                final trajectory =
                    OrbitTrajectorySettings.defaultsFor('thomas_attractor');
                fractal
                    .updateView(fractal.view.copyWith(trajectory: trajectory));
                for (var i = 0; i < 4; i++) {
                  looper.addPointFromCurrent();
                }
                await tester.pump();
                for (final key in keys.take(4)) {
                  expect(
                      tester
                          .widget<IconButton>(find.byKey(ValueKey(key)))
                          .onPressed,
                      isNull);
                }
                expect(
                    find.textContaining(locale.languageCode == 'en'
                        ? 'trajectory settings'
                        : 'trayectoria activos'),
                    findsOneWidget);
                // Stored-only trajectory remains ineligible after the live view clears.
                fractal
                    .updateView(fractal.view.copyWith(clearTrajectory: true));
                await tester.pump();
                expect(looper.canRandomizePoints, isFalse);
                expect(looper.points.first.view.trajectory, same(trajectory));
                expect(
                    tester
                        .widget<IconButton>(find
                            .byKey(const ValueKey('looperRandomizeAButton')))
                        .onPressed,
                    isNull);
              }
              expect(tester.takeException(), isNull);
              await disposeAccessibilityTestWidget(tester);
            });
          }
        }
      }
    }

    testWidgets(
        'trajectory changes and export busy disable dice but not manual controls',
        (tester) async {
      fractal.selectModule(registry.byId('thomas_attractor'), animate: false);
      // Start in the legacy portrait representation, then change while open.
      fractal.updateView(fractal.view.copyWith(clearTrajectory: true));
      await pumpSheet(tester, points: 3, locale: const Locale('es'));
      final a = find.byKey(const ValueKey('looperRandomizeAButton'));
      final staleAction = tester.widget<IconButton>(a).onPressed!;
      final points = looper.points;
      final trajectory =
          OrbitTrajectorySettings.defaultsFor('thomas_attractor');
      fractal.updateView(fractal.view.copyWith(trajectory: trajectory));
      await tester.pump();
      expect(tester.widget<IconButton>(a).onPressed, isNull);
      expect(find.textContaining('trayectoria activos'), findsOneWidget);
      staleAction();
      expect(looper.points, orderedEquals(points));
      expect(fractal.view.trajectory, same(trajectory));
      // Capture trajectory metadata, then clear only the active view.
      looper.setAFromCurrent();
      fractal.updateView(fractal.view.copyWith(clearTrajectory: true));
      await tester.pump();
      expect(tester.widget<IconButton>(a).onPressed, isNull);
      expect(looper.points.first.view.trajectory, same(trajectory));
      looper.setAFromCurrent();
      looper.setExporting(true);
      await tester.pump();
      for (final key in [
        'looperRandomizeAButton',
        'looperRandomizeBButton',
        'looperRandomizePoint2'
      ]) {
        expect(tester.widget<IconButton>(find.byKey(ValueKey(key))).onPressed,
            isNull);
      }
      final add = tester.widget<OutlinedButton>(
          find.byKey(const ValueKey('looperAddRandomPointButton')));
      expect(add.onPressed, isNull);
      expect(
          tester
              .widget<OutlinedButton>(
                  find.byKey(const ValueKey('looperSetAButton')))
              .onPressed,
          isNotNull);
    });

    testWidgets('meets tap target guidelines', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpSheet(tester, points: 4);

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

      handle.dispose();
      await disposeAccessibilityTestWidget(tester);
    });

    // Contrast is asserted only where the sheet's content fits its viewport.
    //
    // On a 640x360 landscape screen the content scrolls, and for a scrolled
    // child textContrastGuideline reads the semantics rect as if it were global
    // when it is local to the scrollable. Measured on Export GIF there: the
    // guideline samples y 212-239 and reports 3.86, while the button actually
    // paints at y 313-361 — sampling the guideline's rect directly returns 8208
    // pixels of a single colour, #12121C, the sheet background. The number
    // describes no rendered pixel of that button, so asserting on it would lock
    // in an artifact.
    for (final size in const [Size(360, 640), Size(320, 568)]) {
      testWidgets('meets contrast guideline on $size', (tester) async {
        final handle = tester.ensureSemantics();
        await pumpSheet(tester, size: size, points: 4);

        await expectLater(tester, meetsGuideline(textContrastGuideline));

        handle.dispose();
        await disposeAccessibilityTestWidget(tester);
      });
    }

    testWidgets('its copy localizes', (tester) async {
      await pumpSheet(tester, locale: const Locale('es'), points: 4);

      expect(find.text('Bucle de cámara'), findsOneWidget);
      expect(find.text('Fijar A'), findsOneWidget);
      expect(find.text('Duración'), findsOneWidget);
      expect(find.text('Exportar GIF'), findsOneWidget);
      expect(find.text('Previsualizar'), findsOneWidget);
      expect(find.text('Actualizar C'), findsOneWidget);
      expect(
        find.text(
          '4 fotogramas clave listos. Previsualiza el bucle o expórtalo.',
        ),
        findsOneWidget,
      );

      for (final english in const [
        'Camera looper',
        'Set A',
        'Duration',
        'Export GIF',
        'Preview',
        'Update C',
      ]) {
        expect(find.text(english), findsNothing, reason: english);
      }
    });
  });
}
