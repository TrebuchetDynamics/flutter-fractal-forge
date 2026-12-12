import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_fractals/core/app_version.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/core/services/platform/accessibility_service.dart';
import 'package:flutter_fractals/core/theme/app_theme.dart';
import 'package:flutter_fractals/features/settings/settings_screen.dart';
import 'package:flutter_fractals/features/viewer/chrome/viewer_tools.dart';
import 'package:flutter_fractals/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:flutter_fractals/core/services/storage/renderer_settings_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/overflow_guard.dart';

Future<AccessibilityService> _pumpScreen(
  WidgetTester tester, {
  double textScale = 1.0,
  Locale locale = const Locale('en'),
  ThemeData? theme,
}) async {
  SharedPreferences.setMockInitialValues({});
  final accessibility = await AccessibilityService.create();
  addTearDown(accessibility.dispose);
  final settings = await RendererSettingsService.create();
  addTearDown(settings.dispose);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AccessibilityService>.value(
            value: accessibility),
        ChangeNotifierProvider<RendererSettingsService>.value(value: settings),
      ],
      child: MaterialApp(
        theme: theme ?? AppTheme.dark,
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: const SettingsScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return accessibility;
}

Future<void> _openControls(WidgetTester tester, String title) async {
  final tile = find.text(title);
  await tester.scrollUntilVisible(tile, 200);
  await tester.pumpAndSettle();
  await tester.tap(tile.hitTestable());
  await tester.pumpAndSettle();
  expect(find.widgetWithText(AppBar, title), findsOneWidget);
}

Future<void> _revealAbout(WidgetTester tester, {String label = 'About'}) async {
  await tester.scrollUntilVisible(find.text(label), 150);
  await tester.pumpAndSettle();
}

void main() {
  group('Controls settings', () {
    for (final scale in const [1.0, 1.3, 2.0, 3.0]) {
      for (final size in const [Size(360, 640), Size(320, 568)]) {
        testWidgets(
            'labeled 48px targets without overflow at ${scale}x on $size',
            (tester) async {
          await tester.binding.setSurfaceSize(size);
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final handle = tester.ensureSemantics();
          try {
            await expectNoOverflow(() async {
              await _pumpScreen(tester, textScale: scale);
              await _openControls(tester, 'Controls');
              final controls = {
                'Drag sensitivity': find.byType(Slider),
                'Double-tap zoom':
                    find.widgetWithText(SwitchListTile, 'Double-tap zoom'),
                'Go back to previous screen':
                    find.byTooltip('Go back to previous screen'),
                for (final tool in [
                  'Undo',
                  'Play',
                  'Edit',
                  'Color',
                  'Mix',
                  'Save'
                ]) ...{
                  tool: find.widgetWithText(SwitchListTile, tool),
                  'Move $tool up': find.byTooltip('Move $tool up'),
                  'Move $tool down': find.byTooltip('Move $tool down'),
                },
              };
              for (final entry in controls.entries) {
                final (label, control) = (entry.key, entry.value);
                await tester.ensureVisible(control);
                await tester.pumpAndSettle();
                final target = tester.getSize(control);
                expect(target.width, greaterThanOrEqualTo(48), reason: label);
                expect(target.height, greaterThanOrEqualTo(48), reason: label);
                final nodes = find.semantics.byPredicate((node) =>
                    !node.isMergedIntoParent &&
                    (node.flagsCollection.isButton
                        ? node.tooltip == label
                        : node.label == label));
                expect(nodes, findsOne, reason: label);
                final node = nodes.evaluate().single;
                expect(node.rect.width, greaterThanOrEqualTo(48 - 1e-6),
                    reason: label);
                expect(node.rect.height, greaterThanOrEqualTo(48 - 1e-6),
                    reason: label);
                if (label == 'Drag sensitivity') {
                  expect(node.value, '1.0×');
                  expect(
                      node
                          .getSemanticsData()
                          .hasAction(SemanticsAction.increase),
                      isTrue);
                }
              }
              await expectLater(
                  tester, meetsGuideline(labeledTapTargetGuideline));
            }, reason: 'Controls at $scale x on $size');
          } finally {
            handle.dispose();
          }
        });
      }
    }

    testWidgets('desktop high-contrast reorder buttons are 48px targets',
        (tester) async {
      await _pumpScreen(tester, theme: AppTheme.highContrast);
      await _openControls(tester, 'Controls');
      for (final label in ['Move Play up', 'Move Play down']) {
        final control = find.byTooltip(label);
        await tester.ensureVisible(control);
        final target = tester.getSize(control);
        expect(target.width, greaterThanOrEqualTo(48), reason: label);
        expect(target.height, greaterThanOrEqualTo(48), reason: label);
      }
    }, variant: const TargetPlatformVariant({TargetPlatform.linux}));

    testWidgets(
        'Spanish controls change sensitivity, zoom, visibility and order',
        (tester) async {
      await _pumpScreen(tester, locale: const Locale('es'));
      final settings = tester
          .element(find.byType(SettingsScreen))
          .read<RendererSettingsService>();
      await _openControls(tester, 'Controles');
      expect(find.text('Sensibilidad de arrastre'), findsOneWidget);
      expect(find.text('Herramientas del visor'), findsOneWidget);
      expect(find.text('Drag sensitivity'), findsNothing);
      await tester
          .tapAt(tester.getCenter(find.byType(Slider)) + const Offset(80, 0));
      await tester.pumpAndSettle();
      expect(settings.dragSensitivity, greaterThan(1.0));

      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tap(find.text('Zoom con doble toque'));
      expect(settings.doubleTapZoomEnabled, isFalse);
      await tap(find.widgetWithText(SwitchListTile, 'Color'));
      expect(settings.hiddenViewerTools, {ViewerTool.palette});
      final up = find.byTooltip('Subir Color');
      final down = find.byTooltip('Bajar Color');
      await tap(up);
      expect(settings.viewerToolOrder.indexOf(ViewerTool.palette), 2);
      await tap(down);
      expect(settings.viewerToolOrder, ViewerToolLayout.rail);
    });
  });

  group('SettingsScreen accessibility', () {
    testWidgets('text meets the AA contrast ratio', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpScreen(tester);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });

    testWidgets('content is constrained and centered on a desktop viewport',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await _pumpScreen(tester);
      final tile =
          tester.getRect(find.byKey(const Key('settingsDebugModeSwitch')));
      expect(tile.width, lessThanOrEqualTo(696));
      expect(tile.left, greaterThanOrEqualTo(372));
      expect(tile.right, lessThanOrEqualTo(1068));
      expect(tester.takeException(), isNull);
    });

    testWidgets('every control meets the 48px tap target', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpScreen(tester);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      handle.dispose();
    });

    testWidgets('every control is named', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpScreen(tester);
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });

    for (final scale in const [1.0, 1.3, 2.0, 3.0]) {
      for (final size in const [Size(360, 640), Size(320, 568)]) {
        testWidgets('no overflow at ${scale}x on $size', (tester) async {
          await tester.binding.setSurfaceSize(size);
          addTearDown(() => tester.binding.setSurfaceSize(null));
          await expectNoOverflow(
            () => _pumpScreen(tester, textScale: scale),
            reason: '$scale x on $size',
          );
        });
      }
    }

    testWidgets('the theme selector sheet is readable', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpScreen(tester);
      await tester.tap(find.text('Color Scheme').hitTestable().first);
      await tester.pumpAndSettle();
      expect(find.text('Color Theme'), findsOneWidget);
      for (final label in const [
        'Dark',
        'Cosmic purple theme with dark gray background',
        'OLED Black',
        'Pure black background for OLED displays',
        'High Contrast',
        'Maximum contrast for accessibility',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });

    for (final about in [false, true]) {
      testWidgets('modal dismiss responds at every input edge (about=$about)',
          (tester) async {
        await _pumpScreen(tester);
        if (about) await _revealAbout(tester);
        for (var edge = 0; edge < 4; edge++) {
          await tester.tap(
              find.text(about ? 'About' : 'Color Scheme').hitTestable().first);
          await tester.pumpAndSettle();
          final button =
              find.widgetWithText(TextButton, about ? 'Close' : 'Cancel');
          await tester.ensureVisible(button);
          await tester.pumpAndSettle();
          final rect = tester.getRect(button);
          final point = [
            Offset(rect.left + 1, rect.center.dy),
            Offset(rect.right - 1, rect.center.dy),
            Offset(rect.center.dx, rect.top + 1),
            Offset(rect.center.dx, rect.bottom - 1),
          ][edge];
          await tester.tapAt(point);
          await tester.pumpAndSettle();
          expect(find.byType(AlertDialog), findsNothing);
          expect(find.text('Color Theme'), findsNothing);
          expect(find.byType(SettingsScreen), findsOneWidget);
        }
      });
    }

    testWidgets('the about dialog is readable', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpScreen(tester);
      await _revealAbout(tester);
      await tester.tap(find.text('About').hitTestable().first);
      await tester.pumpAndSettle();
      // The blurb explicitly overrode to textMuted at 3.70:1, which the
      // typography default fix could not reach.
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });

    testWidgets('opens the Flutter licence page from About after a retry',
        (tester) async {
      await _pumpScreen(tester);
      await _revealAbout(tester);
      await tester.tap(find.text('About').hitTestable().first);
      await tester.pumpAndSettle();

      final button = find.widgetWithText(TextButton, 'Licences and credits');
      expect(button, findsOneWidget);
      final messenger = tester.binding.defaultBinaryMessenger;
      // Keep the widget fixture below loadString's isolate threshold: fake
      // time cannot wait for that isolate. The unit test loads the full asset.
      final registry = File('THIRD_PARTY_NOTICES.md').readAsLinesSync();
      final start = registry.indexOf('<!-- registry:start -->');
      final notices = utf8.encode([
        ...registry.sublist(start, start + 3),
        registry
            .singleWhere((line) => line.startsWith('| flutter-ink-sparkle |')),
        '<!-- registry:end -->',
      ].join('\n'));
      var attempts = 0;
      messenger.setMockMessageHandler('flutter/assets', (message) async {
        expect(String.fromCharCodes(message!.buffer.asUint8List()),
            'THIRD_PARTY_NOTICES.md');
        if (++attempts == 1) return null;
        messenger.setMockMessageHandler('flutter/assets', null);
        return ByteData.sublistView(notices);
      });
      addTearDown(
          () => messenger.setMockMessageHandler('flutter/assets', null));

      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.byType(LicensePage), findsNothing);
      expect(button, findsNothing);
      expect(
        find.text('Unable to load licences and credits. Please try again.'),
        findsOneWidget,
      );

      // The feedback can cover the About tile at the bottom of Settings.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.tap(find.text('About').hitTestable().first);
      await tester.pumpAndSettle();
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(attempts, 2);
      expect(find.byType(LicensePage), findsOneWidget);
      final page = tester.widget<LicensePage>(find.byType(LicensePage));
      expect(page.applicationName, 'Fractal Forge');
      expect(page.applicationVersion, kAppVersion);

      final credit =
          find.text('Ink sparkle fragment shader from the Flutter framework');
      await tester.tap(credit.hitTestable());
      await tester.pumpAndSettle();
      expect(find.textContaining('The Flutter Authors'), findsOneWidget);
      expect(find.textContaining('BSD-3-Clause'), findsOneWidget);
    });

    testWidgets('Spanish credits button is named and at least 48 by 48',
        (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpScreen(tester, locale: const Locale('es'));
      await _revealAbout(tester, label: 'Acerca de');
      await tester.tap(find.text('Acerca de').hitTestable().first);
      await tester.pumpAndSettle();

      const label = 'Licencias y créditos';
      final button = find.widgetWithText(TextButton, label);
      expect(button, findsOneWidget);
      final node = tester.getSemantics(button);
      expect(node.label, label);
      expect(node.flagsCollection.isButton, isTrue);
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      expect(node.rect.width, greaterThanOrEqualTo(48));
      expect(node.rect.height, greaterThanOrEqualTo(48));
      handle.dispose();
    });

    testWidgets('the about dialog fits at large text', (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await expectNoOverflow(
        () async {
          await _pumpScreen(tester, textScale: 3);
          await tester.scrollUntilVisible(find.text('About'), 200);
          await tester.pumpAndSettle();
          await tester.tap(find.text('About').hitTestable().first);
          await tester.pumpAndSettle();
        },
        reason: 'About dialog at 3x text scale',
      );
    });
  });

  testWidgets('theme options have one selected keyboard action and persist',
      (tester) async {
    final handle = tester.ensureSemantics();
    final accessibility = await _pumpScreen(tester);
    var changes = 0;
    accessibility.addListener(() => changes++);

    for (final (index, choice) in [
      (title: 'OLED Black', mode: AppThemeMode.oled, next: 'High Contrast'),
      (title: 'High Contrast', mode: AppThemeMode.highContrast, next: 'Cancel'),
      (title: 'Dark', mode: AppThemeMode.dark, next: 'OLED Black'),
    ].indexed) {
      await tester.tap(find.text('Color Scheme').hitTestable().first);
      await tester.pumpAndSettle();
      final option = find.text(choice.title);
      await tester.ensureVisible(option);
      await tester.pumpAndSettle();
      final node = tester.getSemantics(option);
      expect(node.flagsCollection.isButton, isTrue);
      expect(node.flagsCollection.isSelected, Tristate.isFalse);
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      bool checkDescendant(SemanticsNode child) {
        expect(child.getSemanticsData().hasAction(SemanticsAction.tap), isFalse,
            reason: 'No duplicate action stops');
        expect(child.flagsCollection.isFocused, Tristate.none,
            reason: 'No duplicate focus stops');
        child.visitChildren(checkDescendant);
        return true;
      }

      node.visitChildren(checkDescendant);

      final optionFocus = Focus.of(tester.element(option));
      optionFocus.requestFocus();
      await tester.pumpAndSettle();
      expect(tester.getSemantics(option).flagsCollection.isFocused,
          Tristate.isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(FocusManager.instance.primaryFocus,
          Focus.of(tester.element(find.text(choice.next))));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(FocusManager.instance.primaryFocus, optionFocus);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Color Theme'), findsNothing);
      expect(accessibility.themeMode, choice.mode);
      expect(changes, index + 1);
      final restored = await AccessibilityService.create();
      expect(restored.themeMode, choice.mode);
      restored.dispose();

      await tester.tap(find.text('Color Scheme').hitTestable().first);
      await tester.pumpAndSettle();
      await tester.ensureVisible(option);
      await tester.pumpAndSettle();
      expect(tester.getSemantics(option).flagsCollection.isSelected,
          Tristate.isTrue);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
    }
    handle.dispose();
  });

  group('SettingsScreen content', () {
    testWidgets('shows the real app version, not a stale literal',
        (tester) async {
      await _pumpScreen(tester);
      await _revealAbout(tester);
      // Both the tile subtitle and the dialog carried their own copy; the tile
      // was 14 builds behind pubspec.
      expect(find.text('Version $kAppVersion'), findsOneWidget);

      await tester.tap(find.text('About').hitTestable().first);
      await tester.pumpAndSettle();
      expect(find.text('Version $kAppVersion'), findsWidgets);
      // The count omits diagnostics and non-fractal visualizations.
      final production = ModuleRegistry()
          .modules
          .where((m) =>
              !m.shaderAsset.startsWith('shaders/diagnostic/') &&
              !const {
                'hydrogen_orbital',
                'epicycles',
                'tesseract',
                'feedback_loop',
              }.contains(m.id))
          .length;
      expect(find.textContaining('$production production fractals'),
          findsOneWidget);
      expect(find.text('Source code'), findsOneWidget);
      expect(find.text('View Fractal Forge on GitHub ↗'), findsOneWidget);
    });

    testWidgets('does not expose an unfinished language selector',
        (tester) async {
      await _pumpScreen(tester);

      expect(find.text('Language'), findsNothing);
      expect(find.text('English / Español'), findsNothing);
    });

    testWidgets('opens the canonical public source repository', (tester) async {
      const channel = MethodChannel('plugins.flutter.io/url_launcher');
      String? launchedUrl;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (call) async {
          launchedUrl =
              (call.arguments as Map<Object?, Object?>)['url'] as String;
          return true;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );

      await _pumpScreen(tester);
      await _revealAbout(tester);
      await tester.tap(find.text('About').hitTestable().first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Source code'));
      await tester.pumpAndSettle();

      expect(
        launchedUrl,
        'https://github.com/TrebuchetDynamics/fractal-forge',
      );
      expect(find.text('Unable to open source code.'), findsNothing);
    });

    testWidgets('reports when the source code link cannot open',
        (tester) async {
      const channel = MethodChannel('plugins.flutter.io/url_launcher');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (_) async => false,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );

      await _pumpScreen(tester);
      await _revealAbout(tester);
      await tester.tap(find.text('About').hitTestable().first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Source code'));
      await tester.pumpAndSettle();

      expect(find.text('Unable to open source code.'), findsOneWidget);
    });

    testWidgets('labels localize to Spanish', (tester) async {
      await _pumpScreen(tester, locale: const Locale('es'));

      for (final label in const [
        'Accesibilidad',
        'Alto contraste, movimiento reducido, objetivos grandes',
        'Personaliza las paletas de color',
        'Laboratorio de fórmulas',
      ]) {
        expect(find.text(label), findsWidgets, reason: label);
      }

      // The English source strings must be gone, not merely accompanied.
      for (final label in const [
        'Formula Lab',
        'Language',
        'About',
        'Customize color palettes',
      ]) {
        expect(find.text(label), findsNothing, reason: label);
      }

      await tester.tap(find.text('Esquema de color').hitTestable().first);
      await tester.pumpAndSettle();
      expect(find.text('Tema de color'), findsOneWidget);
      for (final label in const [
        'Oscuro',
        'Tema púrpura cósmico con fondo gris oscuro',
        'Negro OLED',
        'Fondo negro puro para pantallas OLED',
        'Alto contraste',
        'Contraste máximo para accesibilidad',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.text('OLED Black'), findsNothing);
      await tester.tap(find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();

      await _revealAbout(tester, label: 'Acerca de');
      expect(find.text('Acerca de'), findsWidgets);
      expect(find.text('Versión $kAppVersion'), findsOneWidget);
      await tester.tap(find.text('Acerca de').hitTestable().first);
      await tester.pumpAndSettle();
      expect(find.text('Código fuente'), findsOneWidget);
      expect(find.text('Ver Fractal Forge en GitHub ↗'), findsOneWidget);
      expect(find.text('Source code'), findsNothing);
    });
  });
}
