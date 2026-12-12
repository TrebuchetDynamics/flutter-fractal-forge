import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_fractals/features/settings/settings_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/viewer_test_app.dart';

void main() {
  for (final (language, label) in [
    ('en', 'Ambient sound'),
    ('es', 'Sonido ambiental'),
  ]) {
    testWidgets(
      'ambient preferences persist and the switch is accessible in $language',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final toggle = find.byKey(const Key('settingsAmbientSoundSwitch'));
        final volume = find.byKey(const Key('settingsAmbientSoundVolume'));
        final semantics = find.bySemanticsLabel(label);

        Future<void> openSettings() async {
          await tester.pumpWidget(
            await viewerTestApp(
              home: const SettingsScreen(),
              locale: Locale(language),
            ),
          );
          await tester.pumpAndSettle();
          await tester.scrollUntilVisible(toggle, 180);
          await tester.pumpAndSettle();
        }

        await openSettings();
        expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
        expect(volume, findsNothing);
        expect(tester.getSize(toggle).width, greaterThanOrEqualTo(48));
        expect(tester.getSize(toggle).height, greaterThanOrEqualTo(48));
        expect(
          tester
              .getSemantics(semantics)
              .getSemanticsData()
              .hasAction(SemanticsAction.tap),
          isTrue,
        );
        expect(
          tester
              .getSemantics(semantics)
              .getSemanticsData()
              .flagsCollection
              .isToggled,
          Tristate.isFalse,
        );

        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(
          tester
              .getSemantics(semantics)
              .getSemanticsData()
              .flagsCollection
              .isToggled,
          Tristate.isTrue,
        );
        await tester.scrollUntilVisible(volume, 140);
        await tester.pumpAndSettle();
        await tester.tapAt(tester.getCenter(volume) - const Offset(90, 0));
        await tester.pumpAndSettle();
        final saved = tester.widget<Slider>(volume).value;
        expect(saved, lessThan(0.6));

        await tester.pumpWidget(const SizedBox.shrink());
        await (await SharedPreferences.getInstance()).reload();
        await openSettings();
        expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
        await tester.scrollUntilVisible(volume, 140);
        expect(tester.widget<Slider>(volume).value, saved);

        await tester.ensureVisible(toggle);
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(volume, findsNothing);
      },
    );
  }
}
