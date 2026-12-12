import 'package:flutter/material.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/features/looper/looper_controller.dart';
import 'package:flutter_fractals/features/looper/looper_sheet.dart';
import 'package:flutter_fractals/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('CPU-only keyframes show a repair instead of enabling export', (
    tester,
  ) async {
    final registry = ModuleRegistry();
    final fractal = FractalController(registry)
      ..selectModule(registry.byId('burning_ship'), animate: false)
      ..updateParam('power', 3.0);
    final looper = LooperController(controller: fractal)
      ..setKind(LooperKind.seamlessZoom)
      ..setAFromCurrent();
    addTearDown(() {
      looper.dispose();
      fractal.dispose();
    });
    fractal.updateZoom(1e9);
    looper.setBFromCurrent();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: LooperSheet(
            controller: looper,
            isExporting: false,
            onClose: () {},
            onExportGif: () {},
          ),
        ),
      ),
    );
    final export = find.byKey(const ValueKey('looperExportGifButton'));
    final preview = find.byKey(const ValueKey('looperPreviewButton'));
    final l10n = AppLocalizations.of(tester.element(export))!;
    expect(find.text(l10n.looperSeamlessCpuPrecision), findsOneWidget);
    expect(tester.widget<OutlinedButton>(export).onPressed, isNull);
    expect(tester.widget<FilledButton>(preview).onPressed, isNull);

    fractal.updateZoom(120);
    looper.setBFromCurrent();
    await tester.pumpAndSettle();
    expect(find.text(l10n.looperSeamlessCpuPrecision), findsNothing);
    expect(tester.widget<OutlinedButton>(export).onPressed, isNotNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final (locale, kind, label, match) in [
    ('en', 'Seamless zoom', 'Seam crossfade', 'Partial match'),
    ('es', 'Zoom continuo', 'Fundido de la unión', 'Coincidencia parcial'),
  ]) {
    testWidgets('seamless zoom sheet gates export and names controls ($locale)',
        (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await tester.binding.setSurfaceSize(const Size(900, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final registry = ModuleRegistry();
        final fractal = FractalController(registry)
          ..selectModule(registry.byId('mandelbrot'), animate: false);
        final looper = LooperController(controller: fractal);
        addTearDown(() {
          looper.dispose();
          fractal.dispose();
        });
        var requestedExport = false;
        var requests = 0;
        await tester.pumpWidget(MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: LooperSheet(
              controller: looper,
              isExporting: false,
              onClose: () {},
              onExportGif: () => requestedExport = true,
              onSuggestMiniCopy: () =>
                  looper.setBFromMiniCopy(x: -1.7549, y: 0, zoom: 36),
              measureSimilarity: (plan) async {
                requests++;
                return 20;
              },
            ),
          ),
        ));
        await tester.pumpAndSettle();
        final export = find.byKey(const ValueKey('looperExportGifButton'));
        final slider = find.byKey(const ValueKey('looperCrossfadeSlider'));
        final suggestion =
            find.byKey(const ValueKey('looperSuggestMiniCopyButton'));
        bool exportEnabled() =>
            tester.widget<OutlinedButton>(export).onPressed != null;
        final l10n = AppLocalizations.of(tester.element(export))!;
        expect(find.bySemanticsLabel(kind), findsOneWidget);
        await tester.tap(find.text(kind));
        await tester.pumpAndSettle();
        expect(find.text(l10n.looperSetStartHint), findsOneWidget);
        expect(suggestion, findsNothing);
        expect(exportEnabled(), isFalse);
        expect(tester.widget<Slider>(slider).onChanged, isNull);
        await tester.tap(find.byKey(const ValueKey('looperSetAButton')));
        await tester.pumpAndSettle();
        expect(find.text(l10n.looperSetEndHint), findsOneWidget);
        expect(exportEnabled(), isFalse);
        final setB = find.byKey(const ValueKey('looperSetBButton'));
        await tester.tap(setB);
        await tester.pumpAndSettle();
        expect(find.text(l10n.looperSeamlessDeeperB), findsOneWidget);
        expect(exportEnabled(), isFalse);
        expect(
            find.bySemanticsLabel(l10n.looperSuggestMiniCopy), findsOneWidget);
        final beforeSuggestion = fractal.view;
        await tester.tap(suggestion);
        await tester.pumpAndSettle();
        expect(looper.b!.x, -1.7549);
        expect(looper.b!.z, 36);
        expect(looper.points[1].params, looper.points[0].params);
        expect(fractal.view.pan, beforeSuggestion.pan);
        expect(fractal.view.zoom, beforeSuggestion.zoom);
        expect(fractal.view.rotation, beforeSuggestion.rotation);
        expect(exportEnabled(), isTrue);
        expect(find.bySemanticsLabel(label), findsOneWidget);
        expect(tester.getSemantics(find.bySemanticsLabel(label)).value,
            l10n.looperCrossfadeValue(15));
        expect(find.text(match), findsOneWidget);
        expect(find.bySemanticsLabel(l10n.looperSimilaritySemantics(match, 20)),
            findsOneWidget);
        expect(requests, 1);
        tester.widget<Slider>(slider).onChanged!(0);
        await tester.pumpAndSettle();
        expect(looper.plan!.crossfadePercent, 0);
        expect(requests, 1, reason: 'changing the fade does not change A or B');
        await tester.ensureVisible(export);
        await tester.tap(export);
        expect(requestedExport, isTrue);
        await tester.pumpWidget(const SizedBox.shrink());
      } finally {
        semantics.dispose();
      }
    });
  }
}
