import 'package:flutter/material.dart';
import 'package:flutter_fractals/features/renderer/cpu/cpu_fractal_renderer.dart';
import 'package:flutter_fractals/features/viewer/rendering/cpu_fallback_pane.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fractal_controller_widget_harness.dart';

void main() {
  testWidgets('CPU fallback pane preserves the portrait viewport aspect',
      (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final harness = FractalControllerWidgetHarness();
    addTearDown(harness.dispose);
    harness.controller.selectModule(harness.registry.byId('deltoid'));

    await tester.pumpWidget(harness.wrap(
      CpuFallbackPane(boundaryKey: GlobalKey()),
    ));

    final renderer = tester.widget<CpuFractalRenderer>(
      find.byType(CpuFractalRenderer),
    );
    expect(renderer.width / renderer.height, closeTo(0.5, 1 / renderer.height));
  });
}
