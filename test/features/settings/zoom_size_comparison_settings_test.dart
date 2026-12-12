import 'package:flutter/material.dart';
import 'package:flutter_fractals/core/services/platform/accessibility_service.dart';
import 'package:flutter_fractals/features/settings/accessibility_settings_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/localized_material_app.dart';

void main() {
  testWidgets('size comparison defaults off and survives app restart',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final title = find.text('Zoom Size Comparison');
    final toggle = find.ancestor(of: title, matching: find.byType(Row)).first;
    final sizeSwitch =
        find.descendant(of: toggle, matching: find.byType(Switch));

    Future<void> openSettings() async {
      final service = await AccessibilityService.create();
      addTearDown(service.dispose);
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: service,
        child: localizedMaterialApp(home: const AccessibilitySettingsScreen()),
      ));
      await tester.ensureVisible(title);
      await tester.pumpAndSettle();
    }

    await openSettings();
    expect(tester.widget<Switch>(sizeSwitch).value, isFalse);
    await tester.tap(sizeSwitch);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(sizeSwitch).value, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await (await SharedPreferences.getInstance()).reload();
    await openSettings();
    expect(tester.widget<Switch>(sizeSwitch).value, isTrue);
  });
}
