import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/core/services/platform/accessibility_service.dart';
import 'package:flutter_fractals/core/services/storage/renderer_settings_service.dart';
import 'package:flutter_fractals/core/theme/app_theme.dart';
import 'package:flutter_fractals/features/auto_explore/auto_explore.dart';
import 'package:flutter_fractals/features/viewer/chrome/fractal_view_controls.dart';
import 'package:flutter_fractals/features/viewer/chrome/viewer_tools.dart';
import 'package:flutter_fractals/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _orderedTools = [
  'viewerPreviousFractalButton',
  'viewerPlayButton',
  'viewerControlsButton',
  'viewerPaletteButton',
  'viewerRandomFractalFab',
  'viewerSaveShareButton',
];

/// Primary key -> callback it must dispatch on a quick press.
const _tapCallbacks = {
  'viewerPreviousFractalButton': 'viewerPreviousFractalButton',
  'viewerPlayButton': 'viewerPlayButton',
  'viewerControlsButton': 'randomizeParams',
  'viewerPaletteButton': 'viewerPaletteRandom',
  'viewerRandomFractalFab': 'viewerRandomFractalFab',
};

Future<AutoExploreService> _pumpToolbar(WidgetTester tester,
    {required Size viewport,
    bool largeTargets = false,
    bool highContrast = false,
    bool supportsAuxiliaryTools = true,
    bool isExporting = false,
    bool looperAvailable = true,
    bool looperPlaying = false,
    bool saveOffered = false,
    RendererSettingsService? settings,
    ValueChanged<String>? onAction,
    VoidCallback? onAutoExploreSettings,
    Locale locale = const Locale('en'),
    double textScale = 1,
    EdgeInsets viewPadding = EdgeInsets.zero,
    EdgeInsets gestures = EdgeInsets.zero,
    void Function(AutoExploreService)? configurePlayback}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = viewport;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  SharedPreferences.setMockInitialValues({
    'accessibility_large_targets': largeTargets,
    'accessibility_reduced_motion': true,
  });
  final accessibility = await AccessibilityService.create();
  final fractal = FractalController(ModuleRegistry());
  final autoExplore = AutoExploreService(controller: fractal);
  configurePlayback?.call(autoExplore);
  final animation = AnimationController(vsync: tester, value: 1);
  addTearDown(() {
    animation.dispose();
    autoExplore.dispose();
    fractal.dispose();
    accessibility.dispose();
  });
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider<AccessibilityService>.value(value: accessibility),
      if (settings != null) ChangeNotifierProvider.value(value: settings),
    ],
    child: MaterialApp(
      locale: locale,
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            viewPadding: viewPadding,
            systemGestureInsets: gestures,
          ),
          child: RepaintBoundary(
              key: const ValueKey('toolbarCapture'), child: child!)),
      theme: highContrast ? AppTheme.highContrast : AppTheme.dark,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: ChangeNotifierProvider<AutoExploreService>.value(
          value: autoExplore,
          child: Scaffold(
            body: FractalViewControls(
              fabController: animation,
              canGoPreviousFractal: true,
              supportsAuxiliaryTools: supportsAuxiliaryTools,
              isExporting: isExporting,
              looperAvailable: looperAvailable,
              showFractalReport: true,
              kaleidoscopeEnabled: false,
              kaleidoscopeSectors: 8,
              kaleidoscopeMirror: true,
              looperPlaying: looperPlaying,
              saveOffered: saveOffered,
              fourierEnabled: false,
              textOverlayEnabled: false,
              commands: ViewerCommands(
                motion: ViewerMotionCommands(
                  toggleLooper: () => onAction?.call('viewerPlayButton'),
                  openLooper: () => onAction?.call('viewerPlayLongPress'),
                  toggleFourier: () => onAction?.call('viewerFourierFab'),
                  openFourierSettings: () =>
                      onAction?.call('viewerFourierFabOptions'),
                  openAutoExploreSettings: onAutoExploreSettings,
                ),
                presentation: ViewerPresentationCommands(
                  openControls: () => onAction?.call('viewerControlsButton'),
                  randomizeParams: () => onAction?.call('randomizeParams'),
                  openRandomFractal: () =>
                      onAction?.call('viewerRandomFractalFab'),
                  toggleFullscreen: () =>
                      onAction?.call('viewerFullscreenButton'),
                  cycleColorScheme: () =>
                      onAction?.call('viewerColorCycleButton'),
                  openPalettePicker: () =>
                      onAction?.call('viewerPaletteButton'),
                  toggleKaleidoscope: () =>
                      onAction?.call('viewerKaleidoscopeFab'),
                  setKaleidoscopeSectors: (_) {},
                  setKaleidoscopeMirror: (_) {},
                  toggleTextOverlay: () =>
                      onAction?.call('viewerTextOverlayFab'),
                  editTextOverlay: () =>
                      onAction?.call('viewerTextOverlayFabOptions'),
                  randomizePalette: () => onAction?.call('viewerPaletteRandom'),
                  previousFractal: () =>
                      onAction?.call('viewerPreviousFractalButton'),
                  openRandomCategories: () =>
                      onAction?.call('viewerRandomCategories'),
                ),
                share: ViewerShareCommands(
                  openExport: () => onAction?.call('viewerOpenExportAction'),
                  shareLink: () => onAction?.call('viewerShareLinkAction'),
                  shareImage: () => onAction?.call('viewerShareImageAction'),
                  reportFractal: () => onAction?.call('viewerReportFractalFab'),
                  openWallpaper: () => onAction?.call('viewerWallpaperAction'),
                ),
              ),
            ),
          )),
    ),
  ));
  await tester.pumpAndSettle();
  return autoExplore;
}

Finder _tool(String key) => find.byKey(ValueKey(key));
Color? _railSurface(WidgetTester tester, String key) {
  final cell =
      find.ancestor(of: _tool(key), matching: find.byType(Stack)).first;
  final paint =
      find.descendant(of: cell, matching: find.byType(IgnorePointer)).first;
  final surface =
      find.descendant(of: paint, matching: find.byType(Container)).first;
  return (tester.widget<Container>(surface).decoration! as BoxDecoration).color;
}

Future<void> _openMore(WidgetTester tester) async {
  await tester.ensureVisible(_tool('viewerToolsButton'));
  await tester.tap(_tool('viewerToolsButton'));
  await tester.pumpAndSettle();
}

void main() {
  void expectRail(WidgetTester tester, Iterable<String> keys) {
    var left = double.negativeInfinity;
    for (final key in [...keys, 'viewerToolsButton']) {
      final tool = _tool(key);
      expect(tool, findsOneWidget);
      final dx = tester.getTopLeft(tool).dx;
      expect(dx, greaterThan(left), reason: key);
      left = dx;
    }
  }

  testWidgets('rail skips a hidden palette and leaves Tools last',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = await RendererSettingsService.create();
    addTearDown(settings.dispose);
    await _pumpToolbar(tester,
        viewport: const Size(1200, 800), settings: settings);
    await settings.setViewerToolVisible(ViewerTool.palette, false);
    await tester.pumpAndSettle();
    expect(_tool('viewerPaletteButton'), findsNothing);
    expectRail(
        tester, _orderedTools.where((key) => key != 'viewerPaletteButton'));
  });

  testWidgets('rail restores the order of all six tools and leaves Tools last',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = await RendererSettingsService.create();
    addTearDown(settings.dispose);
    await settings.setViewerToolOrder(ViewerToolLayout.rail.reversed.toList());
    final restored = await RendererSettingsService.create();
    addTearDown(restored.dispose);
    await _pumpToolbar(tester,
        viewport: const Size(1200, 800), settings: restored);
    expectRail(tester, _orderedTools.reversed);
  });

  testWidgets('custom rail still respects tool availability', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = await RendererSettingsService.create();
    addTearDown(settings.dispose);
    await settings.setViewerToolOrder(ViewerToolLayout.rail.reversed.toList());
    await _pumpToolbar(tester,
        viewport: const Size(1200, 800),
        settings: settings,
        looperAvailable: false);
    expect(_tool('viewerPlayButton'), findsNothing);
    expect(_tool('viewerToolsButton'), findsOneWidget);
    for (final key in [..._orderedTools, 'viewerToolsButton']) {
      if (key != 'viewerPlayButton') {
        expect(_railSurface(tester, key), Colors.transparent, reason: key);
      }
    }
  });

  for (final viewport in const [Size(320, 480), Size(640, 240)]) {
    testWidgets('save offer takes precedence at $viewport', (tester) async {
      for (final playing in [false, true]) {
        await _pumpToolbar(tester,
            viewport: viewport, looperPlaying: playing, saveOffered: true);
        final colors = AppTheme.dark.colorScheme;
        for (final key in [..._orderedTools, 'viewerToolsButton']) {
          final surface = switch (key) {
            'viewerSaveShareButton' => colors.primary,
            'viewerPlayButton' when playing => colors.secondaryContainer,
            _ => Colors.transparent,
          };
          expect(_railSurface(tester, key), surface, reason: key);
        }
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });
  }

  testWidgets('rail has no primary fill when Play is disabled by export',
      (tester) async {
    await _pumpToolbar(tester,
        viewport: const Size(800, 600), isExporting: true);
    expect(
        tester
            .widget<FloatingActionButtonWidget>(_tool('viewerPlayButton'))
            .onPressed,
        isNull);
    for (final key in [..._orderedTools, 'viewerToolsButton']) {
      expect(_railSurface(tester, key), Colors.transparent, reason: key);
    }
  });

  for (final size in const [Size(390, 844), Size(360, 780), Size(1200, 800)]) {
    testWidgets('Edit uses compact paired settings at $size', (tester) async {
      final captureDir = Platform.environment['UI_CAPTURE_DIR'];
      if (captureDir != null) {
        // Captures use SDK Roboto for unbundled app font families, not Ahem.
        await tester.runAsync(() async {
          final bytes =
              await File('${Platform.environment['FLUTTER_ROOT']}/bin/cache/'
                      'artifacts/material_fonts/Roboto-Regular.ttf')
                  .readAsBytes();
          for (final family in ['Roboto', 'Inter', 'Poppins']) {
            final font = FontLoader(family)
              ..addFont(Future.value(ByteData.sublistView(bytes)));
            await font.load();
          }
          final icons = FontLoader('MaterialIcons')
            ..addFont(File('${Platform.environment['FLUTTER_ROOT']}/bin/cache/'
                    'artifacts/material_fonts/MaterialIcons-Regular.otf')
                .readAsBytes()
                .then(ByteData.sublistView));
          await icons.load();
        });
      }
      final calls = <String>[];
      await _pumpToolbar(tester,
          viewport: size,
          viewPadding: const EdgeInsets.only(bottom: 24),
          gestures: const EdgeInsets.only(bottom: 24),
          onAutoExploreSettings: () {},
          onAction: calls.add);
      await _openMore(tester);
      final color = tester.getRect(_tool('viewerColorCycleButton'));
      final settings = tester.getRect(_tool('viewerColorCycleButtonOptions'));
      expect(settings.center.dy, color.center.dy);
      expect(settings.left, greaterThanOrEqualTo(color.right));
      expect(settings.width, greaterThanOrEqualTo(48));
      expect(settings.height, greaterThanOrEqualTo(48));
      final controls = tester.getRect(_tool('viewerEditParametersAction'));
      final effects = tester.getRect(_tool('viewerKaleidoscopeFab'));
      // Effects must be visible without scrolling on a standard phone.
      final viewport = tester.getRect(_tool('viewerShortMoreViewport'));
      expect(effects.bottom, lessThanOrEqualTo(viewport.bottom));
      expect(effects.bottom - controls.top, lessThan(510));
      if (captureDir != null) {
        final boundary =
            tester.renderObject<RenderRepaintBoundary>(_tool('toolbarCapture'));
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await Directory(captureDir).create(recursive: true);
          await File('$captureDir/editor-${size.width.toInt()}.png')
              .writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
      await tester.tap(_tool('viewerEditParametersAction'));
      await tester.pumpAndSettle();
      expect(calls, ['viewerControlsButton']);
      expect(find.byType(BottomSheet), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
  for (final locale in const [Locale('en'), Locale('es')]) {
    testWidgets('Undo has one localized action name ${locale.languageCode}',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await _pumpToolbar(tester,
          viewport: const Size(800, 800), locale: locale);
      final tool = _tool('viewerPreviousFractalButton');
      final button = tester.widget<FloatingActionButtonWidget>(tool);
      final label = locale.languageCode == 'en' ? 'Undo' : 'Deshacer';
      expect(button.icon, Icons.undo_rounded);
      final cell = find.ancestor(of: tool, matching: find.byType(Stack)).first;
      expect(find.descendant(of: cell, matching: find.text(label)),
          findsOneWidget);
      expect(button.tooltip, label);
      expect(find.descendant(of: tool, matching: find.bySemanticsLabel(label)),
          findsOneWidget);
      semantics.dispose();
    });

    for (final viewport in const [
      Size(320, 780),
      Size(360, 780),
      Size(390, 780),
      Size(640, 240)
    ]) {
      final sideRail = viewport == const Size(640, 240);
      for (final scale in [1.0, 2.0, 3.0]) {
        testWidgets(
            'primary tools and captions ${locale.languageCode} $viewport x$scale',
            (tester) async {
          final calls = <String>[];
          await _pumpToolbar(tester,
              viewport: viewport,
              onAction: calls.add,
              locale: locale,
              textScale: scale,
              viewPadding: const EdgeInsets.fromLTRB(4, 24, 4, 32),
              gestures: const EdgeInsets.fromLTRB(8, 0, 8, 48));
          final l10n =
              AppLocalizations.of(tester.element(_tool('viewerFabColumn')))!;
          final captions = {
            'viewerPreviousFractalButton': l10n.viewerUndo,
            'viewerPlayButton': l10n.viewerPlayCompact,
            'viewerControlsButton': l10n.viewerEditCompact,
            'viewerPaletteButton': l10n.viewerColorCompact,
            'viewerRandomFractalFab': l10n.viewerMixCompact,
            'viewerSaveShareButton': l10n.viewerSaveCompact,
          };
          // Every primary remains reachable with full-size touch targets.
          for (final key in _orderedTools) {
            expect(_tool(key), findsOneWidget,
                reason: 'Primary $key must stay reachable');
            await tester.ensureVisible(_tool(key));
            await tester.pumpAndSettle();
            expect(_tool(key).hitTestable(), findsOneWidget, reason: key);
            final rect = tester.getRect(_tool(key));
            expect(rect.top, greaterThanOrEqualTo(8), reason: key);
            expect(rect.width, greaterThanOrEqualTo(48), reason: key);
            expect(rect.height, greaterThanOrEqualTo(48), reason: key);
            expect(rect.bottom, lessThanOrEqualTo(viewport.height - 64),
                reason: key);
            expect(
              _railSurface(tester, key),
              key == 'viewerPlayButton'
                  ? AppTheme.dark.colorScheme.primary
                  : Colors.transparent,
              reason: key,
            );
            // Captions are paint-only siblings of the input button.
            final cell = find
                .ancestor(of: _tool(key), matching: find.byType(Stack))
                .first;
            final caption =
                find.descendant(of: cell, matching: find.text(captions[key]!));
            expect(caption, sideRail ? findsNothing : findsOneWidget,
                reason: key);
            if (!sideRail) {
              final paragraph = tester.renderObject<RenderParagraph>(caption);
              expect(paragraph.didExceedMaxLines, isFalse, reason: key);
              final labelRect = tester.getRect(caption);
              expect(labelRect.left, greaterThanOrEqualTo(rect.left));
              expect(labelRect.right, lessThanOrEqualTo(rect.right));
              expect(labelRect.top, greaterThanOrEqualTo(rect.top));
              expect(labelRect.bottom, lessThanOrEqualTo(rect.bottom));
            }
          }
          // Full localized names remain in tooltips and semantics.
          for (final entry in {
            'viewerPreviousFractalButton': l10n.viewerUndo,
            'viewerPlayButton': l10n.tooltipStartExplore,
            'viewerControlsButton': l10n.hudRandomizeTooltip,
            'viewerPaletteButton': l10n.tooltipRandomizePaletteWithSettings,
            'viewerRandomFractalFab': l10n.tooltipRandomFractal,
          }.entries) {
            final tooltip = find.descendant(
                of: _tool(entry.key), matching: find.byType(Tooltip));
            expect(tooltip, findsOneWidget, reason: entry.key);
            expect(tester.widget<Tooltip>(tooltip).message, entry.value);
          }
          for (final entry in _tapCallbacks.entries) {
            await tester.ensureVisible(_tool(entry.key));
            await tester.tap(_tool(entry.key));
            await tester.pumpAndSettle();
            expect(calls, [entry.value], reason: entry.key);
            calls.clear();
          }
          // Color still opens its picker command; Mix opens the options sheet.
          await tester.ensureVisible(_tool('viewerPaletteButton'));
          await tester.longPress(_tool('viewerPaletteButton'));
          await tester.pumpAndSettle();
          expect(calls, ['viewerPaletteButton']);
          calls.clear();
          await tester.ensureVisible(_tool('viewerRandomFractalFab'));
          await tester.longPress(_tool('viewerRandomFractalFab'));
          await tester.pumpAndSettle();
          expect(calls, isEmpty);
          expect(find.text(l10n.randomOptionsTitle), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  for (final locale in const [Locale('en'), Locale('es')]) {
    testWidgets(
        'Play labels idle and active auto-explore ${locale.languageCode}',
        (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        for (final active in [false, true]) {
          final service = await _pumpToolbar(tester,
              viewport: const Size(360, 900),
              locale: locale,
              configurePlayback: active ? (service) => service.start() : null);
          final play = _tool('viewerPlayButton');
          final l10n = AppLocalizations.of(tester.element(play))!;
          final label =
              active ? l10n.tooltipPauseExplore : l10n.tooltipStartExplore;
          expect(
              tester.widget<FloatingActionButtonWidget>(play).tooltip, label);
          expect(tester.getSemantics(play).label, label);
          final colors = AppTheme.dark.colorScheme;
          expect(_railSurface(tester, 'viewerPlayButton'),
              active ? colors.secondaryContainer : colors.primary);
          expect(_railSurface(tester, 'viewerSaveShareButton'),
              Colors.transparent);
          await _openMore(tester);
          final explore = _tool('viewerAutoExploreButton');
          expect(tester.widget<FloatingActionButtonWidget>(explore).tooltip,
              label);
          expect(tester.getSemantics(explore).label, label);
          service.stop();
          await tester.pumpWidget(const SizedBox.shrink());
        }
      } finally {
        semantics.dispose();
      }
    });

    testWidgets(
        'More has localized hierarchy and contextual settings ${locale.languageCode}',
        (tester) async {
      final semantics = tester.ensureSemantics();

      final calls = <String>[];
      await _pumpToolbar(tester,
          viewport: const Size(320, 568),
          textScale: 3,
          locale: locale,
          highContrast: true,
          largeTargets: true,
          onAction: calls.add);
      await _openMore(tester);
      final l10n =
          AppLocalizations.of(tester.element(find.byType(BottomSheet)))!;
      final headings = [
        l10n.viewerActionSectionExploreAnimate,
        l10n.viewerActionSectionVisualEffects,
        l10n.viewerActionSectionViewReport
      ];
      var previous = -1.0;
      for (final label in headings) {
        final heading = find.text(label);
        expect(heading, findsOneWidget);
        final top = tester.getTopLeft(heading).dy;
        expect(top, greaterThan(previous));
        previous = top;
        final wrapper = tester.widget<Semantics>(find
            .ancestor(
                of: heading,
                matching: find.byWidgetPredicate(
                    (w) => w is Semantics && w.properties.header == true))
            .first);
        expect(wrapper.properties.header, isTrue);
      }
      expect(find.text(l10n.viewerToolOptions), findsNothing);
      // Save & share is a primary button, not a More section.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.ensureVisible(_tool('viewerSaveShareButton'));
      await tester.tap(_tool('viewerSaveShareButton'));
      await tester.pumpAndSettle();
      expect(find.text(l10n.viewerActionSectionSaveShare), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await _openMore(tester);
      final settings = {
        'viewerColorCycleButtonOptions': l10n.viewerActionSettingsPalette,
        'viewerKaleidoscopeFabOptions': l10n.viewerActionSettingsKaleidoscope,
        'viewerFourierFabOptions': l10n.viewerActionSettingsFourier,
        'viewerTextOverlayFabOptions': l10n.viewerActionSettingsText,
      };
      for (final entry in settings.entries) {
        final tool = _tool(entry.key);
        await tester.ensureVisible(tool);
        await tester.pumpAndSettle();
        expect(tester.widget<FloatingActionButtonWidget>(tool).tooltip,
            entry.value);
        expect(tester.getSize(tool).width, greaterThanOrEqualTo(56));
        expect(tester.getSize(tool).height, greaterThanOrEqualTo(56));
      }
      // The final row remains fully visible and activates exactly once.
      final report = _tool('viewerReportFractalFab');
      await tester.ensureVisible(report);
      await tester.pumpAndSettle();
      final viewport =
          tester.getRect(find.byKey(const ValueKey('viewerShortMoreViewport')));
      expect(viewport.contains(tester.getTopLeft(report)), isTrue);
      expect(
          tester.getBottomRight(report).dy, lessThanOrEqualTo(viewport.bottom));
      await tester.tap(report);
      await tester.pumpAndSettle();
      expect(calls, ['viewerReportFractalFab']);
      expect(find.byType(BottomSheet), findsNothing);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });
  }

  testWidgets(
      'scaled overflow is export locked for pointer keyboard and semantics',
      (tester) async {
    final semantics = tester.ensureSemantics();

    final calls = <String>[];
    await _pumpToolbar(tester,
        viewport: const Size(320, 568),
        textScale: 3,
        isExporting: true,
        onAction: calls.add);
    final more = _tool('viewerControlsButton');
    await tester.ensureVisible(more);
    await tester.pumpAndSettle();
    final button = tester.widget<FloatingActionButtonWidget>(more);
    expect(button.onPressed, isNull);
    final data = tester
        .getSemantics(find.bySemanticsLabel(button.tooltip))
        .getSemanticsData();
    expect(data.hasAction(SemanticsAction.tap), isFalse);
    await tester.tap(more);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(calls, isEmpty);
    semantics.dispose();
  });

  for (final viewport in [
    const Size(360, 900),
    const Size(1200, 400),
    const Size(240, 400)
  ]) {
    for (final large in [false, true]) {
      for (final locale in const [Locale('en'), Locale('es')]) {
        for (final scale in [1.0, 3.0]) {
          testWidgets(
              'adaptive labeled primaries $viewport large=$large ${locale.languageCode} scale=$scale',
              (tester) async {
            await _pumpToolbar(tester,
                viewport: viewport,
                largeTargets: large,
                highContrast: large,
                locale: locale,
                textScale: scale);
            final target = large ? 56.0 : 48.0;
            final visible = _orderedTools
                .where((key) => _tool(key).evaluate().isNotEmpty)
                .toList();
            for (final key in visible) {
              final tool = _tool(key);
              await Scrollable.ensureVisible(tester.element(tool),
                  alignment: 0.5);
              await tester.pumpAndSettle();
              final rect = tester.getRect(tool);
              expect(rect.width, greaterThanOrEqualTo(target), reason: key);
              expect(rect.height, greaterThanOrEqualTo(target), reason: key);
              expect(rect.left, greaterThanOrEqualTo(10), reason: key);
              expect(rect.right, lessThanOrEqualTo(viewport.width - 10),
                  reason: key);
              expect(tool.hitTestable(), findsOneWidget, reason: key);
            }
            final toolbar = tester.getSize(_tool('viewerFabColumn'));
            if (viewport == const Size(1200, 400)) {
              expect(toolbar.height, greaterThan(toolbar.width));
            } else {
              expect(toolbar.width, lessThanOrEqualTo(720));
            }
            await _openMore(tester);
            for (final key in [
              ..._orderedTools.where((key) => !visible.contains(key)),
              'viewerRandomOptionsAction',
              'viewerColorCycleButton',
              'viewerAutoExploreButton',
              'viewerKaleidoscopeFab',
              'viewerFourierFab',
              'viewerTextOverlayFab',
              'viewerFullscreenButton'
            ]) {
              final tool = _tool(key);
              await Scrollable.ensureVisible(tester.element(tool),
                  alignment: 0.5);
              await tester.pumpAndSettle();
              expect(tester.getSize(tool).width, greaterThanOrEqualTo(target),
                  reason: key);
              expect(tester.getSize(tool).height, greaterThanOrEqualTo(target),
                  reason: key);
              expect(tool.hitTestable(), findsOneWidget, reason: key);
            }
            expect(tester.takeException(), isNull);
          });
        }
      }
    }
  }

  testWidgets('toolbar owns max viewPadding/gesture insets plus sixteen',
      (tester) async {
    await _pumpToolbar(tester,
        viewport: const Size(360, 780),
        viewPadding: const EdgeInsets.fromLTRB(24, 24, 8, 48),
        gestures: const EdgeInsets.fromLTRB(8, 0, 32, 64));
    final rect = tester.getRect(_tool('viewerFabColumn'));
    // A phone keeps 8px breathing room beyond the safe horizontal insets.
    expect(rect.left, 32);
    expect(rect.right, 320);
    expect(rect.bottom, 700);
  });

  testWidgets('short viewport scrolls the primary grid vertically',
      (tester) async {
    await _pumpToolbar(tester, viewport: const Size(240, 100), textScale: 1);
    final more = _tool('viewerControlsButton');
    await tester.ensureVisible(more);
    await tester.pumpAndSettle();
    expect(more.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('visual, tab and semantic order follow visible primary groups',
      (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      await _pumpToolbar(tester, viewport: const Size(360, 1000));
      var previousTop = double.negativeInfinity;
      var previousRight = double.negativeInfinity;
      final visible = _orderedTools
          .where((key) => _tool(key).evaluate().isNotEmpty)
          .toList();
      // Snapshot one frame: Tab may scroll a focused cell into view.
      final rects = {
        for (final key in visible) key: tester.getRect(_tool(key))
      };
      for (final key in visible) {
        final index = _orderedTools.indexOf(key);
        final tool = _tool(key);
        final rect = rects[key]!;
        // Reading order across wrapped rows: later rows start below, and cells
        // in the same row advance to the right.
        expect(rect.top, greaterThanOrEqualTo(previousTop - 1e-6));
        if ((rect.top - previousTop).abs() < 1e-6) {
          expect(rect.left, greaterThanOrEqualTo(previousRight - 1e-6));
        }
        previousTop = rect.top;
        previousRight = rect.right;
        final semantic = tester.widget<Semantics>(find.descendant(
            of: tool,
            matching: find.byWidgetPredicate((widget) =>
                widget is Semantics && widget.properties.sortKey != null)));
        expect((semantic.properties.sortKey! as OrdinalSortKey).order, index);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final gesture =
            find.descendant(of: tool, matching: find.byType(GestureDetector));
        expect(Focus.of(tester.element(gesture)).hasFocus, isTrue, reason: key);
      }
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('NumberWall omits AutoExplore even with a local service',
      (tester) async {
    await _pumpToolbar(tester,
        viewport: const Size(360, 780), supportsAuxiliaryTools: false);
    await _openMore(tester);
    for (final key in [
      'viewerAutoExploreButton',
      'viewerKaleidoscopeFab',
      'viewerFourierFab',
      'viewerTextOverlayFab',
    ]) {
      expect(_tool(key), findsNothing);
    }
    expect(_tool('viewerColorCycleButton'), findsOneWidget);
    expect(_tool('viewerRandomOptionsAction'), findsOneWidget);
  });

  testWidgets('AutoExplore offers settings by long press and explicit Options',
      (tester) async {
    var settings = 0;
    await _pumpToolbar(tester,
        viewport: const Size(360, 900),
        onAutoExploreSettings: () => settings++);
    for (final secondary in [true, false]) {
      await _openMore(tester);
      final tool = _tool(secondary
          ? 'viewerAutoExploreButton'
          : 'viewerAutoExploreButtonOptions');
      await tester.ensureVisible(tool);
      await tester.pumpAndSettle();
      if (secondary) {
        await tester.longPress(tool);
      } else {
        await tester.tap(tool);
      }
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
    }
    expect(settings, 2);
  });

  for (final playback in ['stopped', 'active', 'paused', 'yielded']) {
    testWidgets(
        'More reprovides viewer-local exploration and handles $playback',
        (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        final service = await _pumpToolbar(tester,
            viewport: const Size(360, 900), configurePlayback: (service) {
          if (playback != 'stopped') service.start();
          if (playback == 'paused') service.pause();
          if (playback == 'yielded') service.onUserInteractionStart();
        });
        await _openMore(tester);
        final tool = _tool('viewerAutoExploreButton');
        await Scrollable.ensureVisible(tester.element(tool), alignment: 0.5);
        await tester.pumpAndSettle();
        final button = tester.widget<FloatingActionButtonWidget>(tool);
        expect(button.selected, playback == 'active');
        if (playback == 'yielded') {
          expect(find.text('Auto-pilot paused while you adjust the view.'),
              findsOneWidget);
          expect(button.tooltip, 'Resume');
        }
        final data = tester.getSemantics(tool).getSemanticsData();
        expect(data.label, button.tooltip);
        expect(data.hasAction(SemanticsAction.tap), isTrue);
        final size = tester.getSize(tool);
        final gesture =
            find.descendant(of: tool, matching: find.byType(GestureDetector));
        Focus.of(tester.element(gesture)).requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsNothing);
        expect(service.isPaused, playback == 'active');
        expect(service.isExploring, isTrue);
        expect(service.pausedByUserCorrection, isFalse);
        await _openMore(tester);
        await Scrollable.ensureVisible(tester.element(tool), alignment: 0.5);
        await tester.pumpAndSettle();
        expect(tester.getSize(tool), size);
        service.stop();
        await tester.pump();
      } finally {
        semantics.dispose();
      }
    });
  }
}
