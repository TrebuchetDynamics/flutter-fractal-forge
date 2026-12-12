import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_fractals/core/services/platform/accessibility_service.dart';
import 'package:flutter_fractals/features/settings/accessibility_settings_screen.dart';
import 'package:flutter_fractals/l10n/app_localizations.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shared/a11y_test_helpers.dart';

/// Builds the widget under test wrapped with required infrastructure.
Widget _buildScreen(
  AccessibilityService service, {
  String language = 'en',
  bool disableAnimations = false,
  bool highContrast = false,
  bool accessibleNavigation = false,
}) {
  return ChangeNotifierProvider<AccessibilityService>.value(
    value: service,
    child: MaterialApp(
      locale: Locale(language),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: disableAnimations,
          highContrast: highContrast,
          accessibleNavigation: accessibleNavigation,
        ),
        child: child!,
      ),
      home: const AccessibilitySettingsScreen(),
    ),
  );
}

Future<AccessibilityService> _makeService() async {
  final prefs = await SharedPreferences.getInstance();
  return AccessibilityService(prefs);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('AccessibilitySettingsScreen', () {
    testWidgets('localized status copy follows only system preferences',
        (tester) async {
      // Keep the system hints in view after adding the comparison switch.
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final service = await _makeService();
      addTearDown(service.dispose);
      for (final language in ['en', 'es']) {
        final messages = language == 'en'
            ? [
                'Reduced motion is enabled at system level',
                'High contrast is enabled at system level',
                'Screen reader is active',
              ]
            : [
                'El movimiento reducido está activado en el sistema',
                'El alto contraste está activado en el sistema',
                'El lector de pantalla está activo',
              ];
        for (var flags = 0; flags < 8; flags++) {
          await tester.pumpWidget(_buildScreen(
            service,
            language: language,
            disableAnimations: flags & 1 != 0,
            highContrast: flags & 2 != 0,
            accessibleNavigation: flags & 4 != 0,
          ));
          await pumpAccessibilityTestFrames(tester);
          for (var i = 0; i < messages.length; i++) {
            expect(
              find.textContaining(messages[i]),
              flags & (1 << i) != 0 ? findsOneWidget : findsNothing,
              reason: '$language flags=$flags message=${messages[i]}',
            );
          }
          if (language == 'es') {
            expect(
                find.textContaining('enabled at system level'), findsNothing);
          }
        }
        await tester.pumpWidget(_buildScreen(service, language: language));
        await service.setHighContrast(true);
        await service.setReducedMotion(true);
        await service.setLargeTargets(true);
        await pumpAccessibilityTestFrames(tester);
        for (final message in messages) {
          expect(find.textContaining(message), findsNothing,
              reason: '$language app-only preferences');
        }
        await service.setHighContrast(false);
        await service.setReducedMotion(false);
        await service.setLargeTargets(false);
      }
      await disposeAccessibilityTestWidget(tester);
    });

    testWidgets('has AppBar with Accessibility title', (tester) async {
      final service = await _makeService();
      await tester.pumpWidget(_buildScreen(service));
      await tester.pumpAndSettle();
      // l10n.accessibilityTitle == 'Accessibility'
      expect(find.text('Accessibility'), findsWidgets);
      expect(find.byType(AppBar), findsOneWidget);
    });

    testWidgets('all five Switch widgets render with initial off state',
        (tester) async {
      final service = await _makeService();
      await tester.pumpWidget(_buildScreen(service));
      await tester.pumpAndSettle();

      final switches = tester.widgetList<Switch>(find.byType(Switch)).toList();
      expect(switches.length, 5);
      for (final sw in switches) {
        expect(sw.value, isFalse);
      }
    });

    testWidgets('the Spanish Zoom Buttons tile can be enabled', (tester) async {
      final service = await _makeService();
      addTearDown(service.dispose);
      await tester.pumpWidget(_buildScreen(service, language: 'es'));
      await tester.pumpAndSettle();
      final title = find.text('Botones de zoom');
      expect(title, findsOneWidget);
      await tester.ensureVisible(title);
      await tester.tap(title);
      await tester.pumpAndSettle();
      final tileRow =
          find.ancestor(of: title, matching: find.byType(Row)).first;
      final zoomSwitch =
          find.descendant(of: tileRow, matching: find.byType(Switch));
      expect(tester.widget<Switch>(zoomSwitch).value, isTrue);
    });

    testWidgets('tapping High Contrast tile enables highContrastEnabled',
        (tester) async {
      final service = await _makeService();
      await tester.pumpWidget(_buildScreen(service));
      await tester.pumpAndSettle();

      expect(service.highContrastEnabled, isFalse);

      // Tap the High Contrast row (GestureDetector wrapping it)
      await tester.tap(find.text('High Contrast'));
      await tester.pumpAndSettle();

      expect(service.highContrastEnabled, isTrue);
    });

    testWidgets('tapping Reduced Motion tile enables reducedMotionEnabled',
        (tester) async {
      final service = await _makeService();
      await tester.pumpWidget(_buildScreen(service));
      await tester.pumpAndSettle();

      expect(service.reducedMotionEnabled, isFalse);

      await tester.tap(find.text('Reduced Motion'));
      await tester.pumpAndSettle();

      expect(service.reducedMotionEnabled, isTrue);
    });

    testWidgets('tapping Large Touch Targets tile enables largeTargetsEnabled',
        (tester) async {
      final service = await _makeService();
      await tester.pumpWidget(_buildScreen(service));
      await tester.pumpAndSettle();

      expect(service.largeTargetsEnabled, isFalse);

      await tester.tap(find.text('Large Touch Targets'));
      await tester.pumpAndSettle();

      expect(service.largeTargetsEnabled, isTrue);
    });

    testWidgets('toggling on then off via Switch returns to false',
        (tester) async {
      final service = await _makeService();
      await tester.pumpWidget(_buildScreen(service));
      await tester.pumpAndSettle();

      // Toggle high contrast on via the Switch widget itself
      final switchFinder = find.byType(Switch).first;
      await tester.tap(switchFinder);
      await tester.pumpAndSettle();
      expect(service.highContrastEnabled, isTrue);

      await tester.tap(switchFinder);
      await tester.pumpAndSettle();
      expect(service.highContrastEnabled, isFalse);
    });

    testWidgets('Switch reflects pre-enabled state from service',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        'accessibility_high_contrast': true,
        'accessibility_reduced_motion': true,
        'accessibility_large_targets': false,
      });
      final service = await _makeService();
      await tester.pumpWidget(_buildScreen(service));
      await tester.pumpAndSettle();

      final switches = tester.widgetList<Switch>(find.byType(Switch)).toList();
      expect(switches[0].value, isTrue); // High Contrast
      expect(switches[1].value, isTrue); // Reduced Motion
      expect(switches[2].value, isFalse); // Large Touch Targets
    });

    testWidgets('uses l10n subtitle strings for hint text', (tester) async {
      final service = await _makeService();
      await tester.pumpWidget(_buildScreen(service));
      await tester.pumpAndSettle();

      expect(
        find.text('Use bright colors with maximum contrast'),
        findsOneWidget,
      );
      expect(
        find.text('Minimize animations and transitions'),
        findsOneWidget,
      );
      expect(
        find.text('Increase size of interactive elements'),
        findsOneWidget,
      );
    });

    testWidgets('AppBar back button has semantic tooltip', (tester) async {
      final service = await _makeService();
      await tester.pumpWidget(_buildScreen(service));
      await tester.pumpAndSettle();

      final backButton = tester.widget<IconButton>(
        find.byType(IconButton).first,
      );
      expect(backButton.tooltip, 'Go back to previous screen');
    });

    testWidgets('setting tiles have Semantics toggled property',
        (tester) async {
      final service = await _makeService();
      await tester.pumpWidget(_buildScreen(service));
      await tester.pumpAndSettle();

      // Each _SettingTile wraps a Semantics with toggled: value
      final semanticsNodes = tester
          .widgetList<Semantics>(find.byType(Semantics))
          .where((s) => s.properties.toggled != null)
          .toList();

      // Three toggleable semantic nodes (one per setting tile)
      expect(semanticsNodes.length, greaterThanOrEqualTo(3));
      for (final node in semanticsNodes) {
        expect(node.properties.toggled, isFalse);
      }
    });

    testWidgets('semantic toggle label changes after enabling High Contrast',
        (tester) async {
      final service = await _makeService();
      await tester.pumpWidget(_buildScreen(service));
      await tester.pumpAndSettle();

      // The label is the setting's name; the state lives in the toggled flag,
      // which is what a screen reader reads out. Asserting on the flag rather
      // than on prose also stops this test from depending on wording.
      // bySemanticsLabel matches a String exactly, and the label is now just
      // the setting's name.
      SemanticsNode nodeFor(String name) =>
          tester.getSemantics(find.bySemanticsLabel(name));

      expect(
        nodeFor('High Contrast').getSemanticsData().flagsCollection.isToggled,
        Tristate.isFalse,
      );

      await tester.tap(find.text('High Contrast'));
      await tester.pumpAndSettle();

      expect(
        nodeFor('High Contrast').getSemanticsData().flagsCollection.isToggled,
        Tristate.isTrue,
      );
    });

    testWidgets('body is wrapped in AccessibleGroup with accessibility label',
        (tester) async {
      final service = await _makeService();
      await tester.pumpWidget(_buildScreen(service));
      await tester.pumpAndSettle();

      // AccessibleGroup emits a Semantics container with label == accessibilityTitle
      final containers = tester
          .widgetList<Semantics>(find.byType(Semantics))
          .where((s) =>
              s.properties.label == 'Accessibility' && s.container == true)
          .toList();

      expect(containers, isNotEmpty);
    });
  });
}
