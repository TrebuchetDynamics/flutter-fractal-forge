import 'package:flutter/material.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/core/services/platform/accessibility_service.dart';
import 'package:flutter_fractals/core/services/storage/renderer_settings_service.dart';
import 'package:flutter_fractals/core/theme/app_theme.dart';
import 'package:flutter_fractals/features/viewer/fractal_viewer_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/viewer_test_app.dart';

void main() {
  for (final (moduleId, offered) in const [
    ('mandelbrot', true),
    ('number_wall', false),
    ('langton_ant', false),
  ]) {
    testWidgets(
        'the looper play tool is ${offered ? 'shown' : 'hidden'} for $moduleId',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final registry = ModuleRegistry();
      final accessibilityService = await AccessibilityService.create();
      final rendererSettingsService = await RendererSettingsService.create();
      final controller = FractalController(registry);
      addTearDown(controller.dispose);
      controller.selectModule(registry.byId(moduleId), animate: false);

      await tester.pumpWidget(
        await viewerTestApp(
          controller: controller,
          accessibility: accessibilityService,
          rendererSettings: rendererSettingsService,
          theme: AppTheme.dark,
          home: const FractalViewerScreen(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 120));

      expect(controller.module.id, moduleId);
      expect(find.byKey(const ValueKey('viewerExportButton')), findsOneWidget,
          reason: 'the viewer toolbar is on screen');
      expect(
        find.byKey(const ValueKey('viewerPlayButton')),
        offered ? findsOneWidget : findsNothing,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
