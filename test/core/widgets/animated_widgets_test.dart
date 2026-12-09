import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_fractals/core/services/platform/accessibility_service.dart';
import 'package:flutter_fractals/core/theme/app_theme.dart';
import 'package:flutter_fractals/core/widgets/animated_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final source in ['system', 'app', 'normal']) {
    testWidgets('PressableScale handles $source motion preference',
        (tester) async {
      var taps = 0;
      Widget app = MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: source == 'system'),
          child: Center(
            child: PressableScale(
              onTap: () => taps++,
              builder: (isPressed) => Text(isPressed ? 'Pressed' : 'Idle'),
            ),
          ),
        ),
      );
      if (source == 'app') {
        SharedPreferences.setMockInitialValues({});
        final accessibility = await AccessibilityService.create();
        addTearDown(accessibility.dispose);
        await accessibility.setReducedMotion(true);
        app = ChangeNotifierProvider.value(value: accessibility, child: app);
      }
      await tester.pumpWidget(app);

      double scale() => tester
          .widget<ScaleTransition>(find.byType(ScaleTransition))
          .scale
          .value;
      expect(scale(), 1.0);
      final press =
          await tester.startGesture(tester.getCenter(find.text('Idle')));
      await tester.pump(kPressTimeout);
      expect(find.text('Pressed'), findsOneWidget);
      await tester.pump(AppAnimations.fast);
      expect(scale(), source == 'normal' ? 0.95 : 1.0);

      await press.up();
      await tester.pumpAndSettle();
      expect(taps, 1);
      expect(find.text('Idle'), findsOneWidget);
      expect(scale(), 1.0);
    });
  }

  testWidgets('FadeIn delay timer is cancelled when disposed early',
      (tester) async {
    // Regression: initState used Future.delayed, which cannot be cancelled;
    // disposing before the delay elapses left a pending timer and made the
    // widget untestable in timer-strict environments.
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: FadeIn(
          delay: const Duration(seconds: 2),
          child: const SizedBox(width: 10, height: 10),
        ),
      ),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    // If the delay timer leaked, flutter_test fails the test automatically
    // with "A Timer is still pending even after the widget tree was disposed".
  });

  testWidgets('FadeIn still fades in after the delay', (tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: FadeIn(
          delay: const Duration(milliseconds: 50),
          child: const SizedBox(width: 10, height: 10),
        ),
      ),
    );
    expect(
        tester
            .widget<FadeTransition>(find.byType(FadeTransition))
            .opacity
            .value,
        closeTo(0.0, 0.01),
        reason: 'hidden before the delay elapses');
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 300));
    expect(
        tester
            .widget<FadeTransition>(find.byType(FadeTransition))
            .opacity
            .value,
        closeTo(1.0, 0.01),
        reason: 'visible after the delay + animation');
  });
}
