import 'dart:isolate';

import 'package:flutter/material.dart';
import 'package:flutter_fractals/features/fourier/lab/fractal_uncertainty_lab_screen.dart';
import 'package:flutter_fractals/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('lab reports a finite converged Cantor experiment',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: FractalUncertaintyLabScreen(),
      ),
    );

    expect(find.text('Finite numerical experiment—not a mathematical proof.'),
        findsOneWidget);
    final runButton = find.byKey(const ValueKey('runUncertaintyExperiment'));
    await tester.scrollUntilVisible(
      runButton,
      300,
      scrollable: find.byType(Scrollable),
    );
    await tester.tap(runButton);
    await tester.pump();
    for (var attempt = 0;
        attempt < 100 &&
            find.textContaining('Estimated restricted').evaluate().isEmpty;
        attempt++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    await tester.drag(find.byType(ListView), const Offset(0, -1000));
    await tester.pump();

    expect(find.textContaining('Estimated restricted Fourier norm'),
        findsOneWidget);
    expect(find.textContaining('Estimated minimum leakage'), findsOneWidget);
    expect(find.textContaining('Convergence residual'), findsOneWidget);
    expect(find.textContaining('Hilbert–Schmidt bound'), findsOneWidget);
  });

  testWidgets('orthogonal-line preset demonstrates the known obstruction',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: FractalUncertaintyLabScreen(
          initialPreset: FractalUncertaintyPreset.orthogonalLines,
        ),
      ),
    );

    expect(find.text('Known orthogonal-line obstruction'), findsOneWidget);
    final runButton = find.byKey(const ValueKey('runUncertaintyExperiment'));
    await tester.scrollUntilVisible(
      runButton,
      300,
      scrollable: find.byType(Scrollable),
    );
    await tester.tap(runButton);
    await tester.pump();
    for (var attempt = 0;
        attempt < 100 && find.textContaining('100.0%').evaluate().isEmpty;
        attempt++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    await tester.drag(find.byType(ListView), const Offset(0, -1000));
    await tester.pump();

    expect(find.textContaining('Estimated maximum retained energy: 100.0%'),
        findsOneWidget);
    expect(
        find.textContaining('Estimated minimum leakage: 0.0%'), findsOneWidget);
  });

  testWidgets('lab copy localizes to Spanish', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: FractalUncertaintyLabScreen(),
      ),
    );

    expect(find.text('Laboratorio de incertidumbre fractal'), findsOneWidget);
    expect(
      find.text('Experimento numérico finito, no una demostración matemática.'),
      findsOneWidget,
    );
    expect(find.text('Profundidad de recursión: 2'), findsOneWidget);
  });

  testWidgets('inline experiment reports a norm without spawning an isolate',
      (tester) async {
    var spawned = false;
    await _runExperiment(
      tester,
      FractalUncertaintyLabScreen(
        runInline: true,
        onEstimateIsolateSpawned: (_) => spawned = true,
      ),
    );
    await tester.drag(find.byType(ListView), const Offset(0, -1000));
    await tester.pump();

    expect(find.textContaining('Estimated restricted Fourier norm'),
        findsOneWidget);
    expect(spawned, isFalse);
  });

  testWidgets('isolate exit without a result ends the experiment with an error',
      (tester) async {
    await _runExperiment(
      tester,
      const FractalUncertaintyLabScreen(estimateEntryPoint: _exitWithoutResult),
    );

    final error = find.text('Experiment unavailable');
    await _poll(tester, () => error.evaluate().isNotEmpty);
    expect(error, findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    final retry = find.widgetWithText(FilledButton, 'Run finite experiment');
    expect(tester.widget<FilledButton>(retry).onPressed, isNotNull);
  });

  testWidgets('popping the lab cancels its owned estimate isolate',
      (tester) async {
    Isolate? worker;
    await _runExperiment(
      tester,
      FractalUncertaintyLabScreen(
        estimateEntryPoint: _stayAlive,
        onEstimateIsolateSpawned: (isolate) => worker = isolate,
      ),
    );
    await _poll(tester, () => worker != null);
    expect(worker, isNotNull, reason: 'The lab must spawn its worker');
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    final exitPort = (await tester.runAsync(() async => ReceivePort()))!;
    try {
      worker!.addOnExitListener(exitPort.sendPort);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        expect(
          await exitPort.first.timeout(const Duration(seconds: 5)),
          isNull,
        );
      });
    } finally {
      worker?.kill(priority: Isolate.immediate);
      exitPort.close();
    }
    expect(tester.takeException(), isNull);
  });
}

void _exitWithoutResult((SendPort, int, int) _) {}

void _stayAlive((SendPort, int, int) _) {
  // Keep the isolate alive until its owner cancels it.
  ReceivePort();
}

Future<void> _runExperiment(
  WidgetTester tester,
  FractalUncertaintyLabScreen screen,
) async {
  await tester.pumpWidget(MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: screen,
  ));
  final runButton = find.byKey(const ValueKey('runUncertaintyExperiment'));
  await tester.scrollUntilVisible(
    runButton,
    500,
    scrollable: find.byType(Scrollable),
  );
  await tester.tap(runButton);
  await tester.pump();
}

Future<void> _poll(WidgetTester tester, bool Function() ready) async {
  for (var attempt = 0; attempt < 100 && !ready(); attempt++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
}
