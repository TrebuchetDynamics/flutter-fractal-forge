import 'package:flutter/material.dart';
import 'package:flutter_fractals/features/settings/settings_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/viewer_test_app.dart';

void main() {
  testWidgets(
      'Exploration reminder defaults off at 45 and restores both choices',
      (tester) async {
    SharedPreferences.setMockInitialValues({});

    Future<void> openSettings() async {
      await tester
          .pumpWidget(await viewerTestApp(home: const SettingsScreen()));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byType(DropdownButton<int>),
        150,
        scrollable: find.byType(Scrollable).first,
      );
    }

    final toggle =
        find.widgetWithText(SwitchListTile, 'Exploration time reminder');
    final interval = find.byType(DropdownButton<int>);
    await openSettings();
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
    expect(find.descendant(of: interval, matching: find.text('45 minutes')),
        findsOneWidget);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await tester.tap(interval);
    await tester.pumpAndSettle();
    expect(find.text('60 minutes').hitTestable(), findsOneWidget);
    await tester.tap(find.text('30 minutes').hitTestable());
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox.shrink());
    await (await SharedPreferences.getInstance()).reload();
    await openSettings();
    expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
    expect(find.descendant(of: interval, matching: find.text('30 minutes')),
        findsOneWidget);
  });
}
