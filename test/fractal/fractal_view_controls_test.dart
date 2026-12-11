import 'dart:ui' show Tristate;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_fractals/core/theme/app_theme.dart';
import 'package:flutter_fractals/features/viewer/chrome/fractal_view_controls.dart';
import 'package:flutter_fractals/features/viewer/chrome/viewer_tools.dart';
import 'package:flutter_fractals/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

/// Minimal host that supplies the [AnimationController] FractalViewControls
/// needs for its entrance transition.
class _Host extends StatefulWidget {
  const _Host(this.build);
  final Widget Function(AnimationController controller) build;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    value: 1.0,
    duration: const Duration(milliseconds: 1),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.build(_controller);
}

Future<bool> _pumpControls(
  WidgetTester tester, {
  Locale locale = const Locale('en'),
  required bool isExporting,
  VoidCallback? onOpenExport,
  VoidCallback? onShareLink,
  VoidCallback? onShareImage,
  VoidCallback? onOpenLooper,
  VoidCallback? onToggleLooper,
  VoidCallback? onToggleFourier,
  VoidCallback? onOpenFourierSettings,
  VoidCallback? onOpenPalettePicker,
  VoidCallback? onRandomizePalette,
  VoidCallback? onPreviousFractal,
  VoidCallback? onNextFractal,
  bool canGoNextFractal = false,
  VoidCallback? onOpenRandomFractal,
  VoidCallback? onOpenRandomCategories,
  VoidCallback? onOpenControls,
  VoidCallback? onRandomizeParams,
  VoidCallback? onCycleColorScheme,
  VoidCallback? onToggleFullscreen,
  VoidCallback? onToggleTextOverlay,
  VoidCallback? onEditTextOverlay,
  bool kaleidoscopeEnabled = false,
  int kaleidoscopeSectors = 8,
  bool kaleidoscopeMirror = true,
  bool looperPlaying = false,
  bool fourierEnabled = false,
  bool textOverlayEnabled = false,
  bool showFractalReport = false,
  bool supportsAuxiliaryTools = true,
  bool reduceMotion = false,
  double textScale = 1,
  ThemeData? theme,
  VoidCallback? onToggleKaleidoscope,
  VoidCallback? onReportFractal,
  required VoidCallback onOpenWallpaper,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: reduceMotion,
          textScaler: TextScaler.linear(textScale),
        ),
        child: child!,
      ),
      home: Scaffold(
        body: _Host(
          (controller) => FractalViewControls(
            fabController: controller,
            canGoPreviousFractal: true,
            canGoNextFractal: canGoNextFractal,
            isExporting: isExporting,
            kaleidoscopeEnabled: kaleidoscopeEnabled,
            kaleidoscopeSectors: kaleidoscopeSectors,
            kaleidoscopeMirror: kaleidoscopeMirror,
            looperPlaying: looperPlaying,
            fourierEnabled: fourierEnabled,
            textOverlayEnabled: textOverlayEnabled,
            showFractalReport: showFractalReport,
            supportsAuxiliaryTools: supportsAuxiliaryTools,
            commands: ViewerCommands(
              motion: ViewerMotionCommands(
                toggleLooper: onToggleLooper ?? () {},
                openLooper: onOpenLooper ?? () {},
                toggleFourier: onToggleFourier ?? () {},
                openFourierSettings: onOpenFourierSettings ?? () {},
              ),
              presentation: ViewerPresentationCommands(
                openControls: onOpenControls ?? () {},
                randomizeParams: onRandomizeParams ?? () {},
                openRandomFractal: onOpenRandomFractal ?? () {},
                openRandomCategories: onOpenRandomCategories,
                toggleFullscreen: onToggleFullscreen ?? () {},
                cycleColorScheme: onCycleColorScheme ?? () {},
                openPalettePicker: onOpenPalettePicker ?? () {},
                toggleKaleidoscope: onToggleKaleidoscope ?? () {},
                setKaleidoscopeSectors: (_) {},
                setKaleidoscopeMirror: (_) {},
                toggleTextOverlay: onToggleTextOverlay ?? () {},
                editTextOverlay: onEditTextOverlay ?? () {},
                randomizePalette: onRandomizePalette,
                previousFractal: onPreviousFractal ?? () {},
                nextFractal: onNextFractal,
              ),
              share: ViewerShareCommands(
                openExport: onOpenExport ?? () {},
                shareLink: onShareLink ?? () {},
                shareImage: onShareImage ?? () {},
                reportFractal: onReportFractal ?? () {},
                openWallpaper: onOpenWallpaper,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return true;
}

const _primaryKeys = [
  'viewerPreviousFractalButton',
  'viewerPlayButton',
  'viewerControlsButton',
  'viewerPaletteButton',
  'viewerRandomFractalFab',
  'viewerSaveShareButton',
  'viewerToolsButton',
];
const _saveShareKeys = {
  'viewerOpenExportAction',
  'viewerShareLinkAction',
  'viewerShareImageAction',
  'viewerWallpaperAction',
};
const _secondaryKeys = [
  'viewerRandomOptionsAction',
  'viewerColorCycleButton',
  'viewerKaleidoscopeFab',
  'viewerFourierFab',
  'viewerTextOverlayFab',
  'viewerRedoButton',
  'viewerFullscreenButton',
  'viewerSaveShareOptions',
];

Finder _key(String key) => find.byKey(ValueKey(key));
Future<void> _openMore(WidgetTester tester) async {
  await _openTools(tester, 'viewerRandomOptionsAction');
}

Future<void> _openTools(WidgetTester tester, String key) async {
  final sheet = find.byType(BottomSheet);
  if (sheet.evaluate().isNotEmpty &&
      find.descendant(of: sheet, matching: _key(key)).evaluate().isNotEmpty) {
    return;
  }
  if (find.byType(BottomSheet).evaluate().isNotEmpty) {
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
  }
  final button = _saveShareKeys.contains(key)
      ? 'viewerSaveShareButton'
      : 'viewerToolsButton';
  await tester.ensureVisible(_key(button));
  await tester.tap(_key(button));
  await tester.pumpAndSettle();
}

Future<Finder> _reveal(WidgetTester tester, String key) async {
  final sheet = find.byType(BottomSheet);
  if (_primaryKeys.contains(key) &&
      sheet.evaluate().isNotEmpty &&
      find.descendant(of: sheet, matching: _key(key)).evaluate().isEmpty) {
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
  }
  if (_key(key).evaluate().isEmpty || !_primaryKeys.contains(key))
    await _openTools(tester, key);
  final tool = _key(key);
  await tester.ensureVisible(tool);
  await tester.pumpAndSettle();
  return tool;
}

Future<void> _tapTool(WidgetTester tester, String key,
    {bool secondary = false}) async {
  final tool = await _reveal(tester, key);
  if (secondary) {
    await tester.longPress(tool);
  } else {
    await tester.tap(tool);
  }
  await tester.pumpAndSettle();
}

Future<void> _focus(WidgetTester tester, String key) async {
  final tool = await _reveal(tester, key);
  final gesture =
      find.descendant(of: tool, matching: find.byType(GestureDetector));
  Focus.of(tester.element(gesture)).requestFocus();
  await tester.pumpAndSettle();
}

void main() {
  for (final locale in const [Locale('en'), Locale('es')]) {
    for (final method in ['pointer', 'keyboard', 'semantics']) {
      testWidgets(
          'Tools opens without holding via $method ${locale.languageCode}',
          (tester) async {
        final handle = tester.ensureSemantics();
        await _pumpControls(tester,
            locale: locale, isExporting: false, onOpenWallpaper: () {});
        await _focus(tester, 'viewerToolsButton');
        final focusBefore = FocusManager.instance.primaryFocus;
        final label = locale.languageCode == 'en' ? 'Tools' : 'Herramientas';
        final node = tester.getSemantics(find.bySemanticsLabel(label));
        expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
        expect(node.getSemanticsData().hasAction(SemanticsAction.longPress),
            isFalse);
        if (method == 'keyboard') {
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        } else if (method == 'semantics') {
          tester.binding.renderViews.single.owner!.semanticsOwner!
              .performAction(node.id, SemanticsAction.tap);
        } else {
          await tester.tap(_key('viewerToolsButton'));
        }
        await tester.pumpAndSettle();
        expect(_key('viewerEditParametersAction'), findsOneWidget);
        expect(_key('viewerRandomOptionsAction'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(FocusManager.instance.primaryFocus, focusBefore);
        expect(_key('viewerToolsButton').hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
        handle.dispose();
      });
    }
    testWidgets('secondary-action hints in ${locale.languageCode}',
        (tester) async {
      await _pumpControls(tester,
          locale: locale, isExporting: false, onOpenWallpaper: () {});
      final l10n =
          AppLocalizations.of(tester.element(_key('viewerControlsButton')))!;
      final spanish = locale.languageCode == 'es';
      final shortcut = spanish ? 'Mayús+Intro' : 'Shift+Enter';
      final touchHint = spanish
          ? 'Mantén pulsado para abrir la acción secundaria.'
          : 'Long press opens the secondary action.';
      final editHint = tester
          .getSemantics(find.bySemanticsLabel(l10n.hudRandomizeTooltip))
          .getSemanticsData()
          .hint;
      await _reveal(tester, 'viewerFourierFab');
      final fourierHint = tester
          .getSemantics(find.bySemanticsLabel(l10n.fourierSettingsTitle))
          .getSemanticsData()
          .hint;
      if (defaultTargetPlatform == TargetPlatform.linux) {
        expect(editHint, contains(shortcut));
        expect(fourierHint, contains(shortcut));
      } else {
        expect(editHint, touchHint);
        expect(editHint, isNot(contains(shortcut)));
        expect(fourierHint, '${l10n.fourierOptionsDescription} $touchHint');
        expect(fourierHint, isNot(contains(shortcut)));
      }
    },
        variant: const TargetPlatformVariant({
          TargetPlatform.android,
          TargetPlatform.iOS,
          TargetPlatform.linux,
        }));
    testWidgets(
        'Edit Shift+Enter and semantic hold open Controls ${locale.languageCode}',
        (tester) async {
      final handle = tester.ensureSemantics();
      var opened = 0;
      var randomized = 0;
      await _pumpControls(tester,
          locale: locale,
          isExporting: false,
          onOpenControls: () => opened++,
          onRandomizeParams: () => randomized++,
          onOpenWallpaper: () {});
      await _focus(tester, 'viewerControlsButton');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(opened, 1);
      final l10n =
          AppLocalizations.of(tester.element(_key('viewerControlsButton')))!;
      final node =
          tester.getSemantics(find.bySemanticsLabel(l10n.hudRandomizeTooltip));
      expect(node.getSemanticsData().hint, l10n.viewerSecondaryActionTouchHint);
      tester.binding.renderViews.single.owner!.semanticsOwner!
          .performAction(node.id, SemanticsAction.longPress);
      await tester.pumpAndSettle();
      expect(opened, 2);
      expect(randomized, 0);
      expect(find.byType(BottomSheet), findsNothing);
      handle.dispose();
    }, variant: const TargetPlatformVariant({TargetPlatform.android}));
  }

  testWidgets('exact walls retain ordinary tools but omit auxiliary tools',
      (tester) async {
    for (final supported in [false, true]) {
      await _pumpControls(tester,
          isExporting: false,
          supportsAuxiliaryTools: supported,
          onOpenWallpaper: () {});
      await _openMore(tester);
      for (final key in [
        'viewerKaleidoscopeFab',
        'viewerTextOverlayFab',
        'viewerFourierFab',
        'viewerAutoExploreButton'
      ]) {
        // This harness has no AutoExploreService; its row is absent in either mode.
        expect(
            _key(key),
            supported && key != 'viewerAutoExploreButton'
                ? findsOneWidget
                : findsNothing);
      }
      for (final key in [
        'viewerRandomOptionsAction',
        'viewerColorCycleButton',
        'viewerFullscreenButton'
      ]) {
        expect(_key(key), findsOneWidget);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await _openTools(tester, 'viewerOpenExportAction');
      expect(_key('viewerOpenExportAction'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
    }
  });

  testWidgets(
      'NumberWall ordinary color and parameter callbacks retain their full action path',
      (tester) async {
    final calls = <String>[];
    await _pumpControls(tester,
        isExporting: false,
        supportsAuxiliaryTools: false,
        onCycleColorScheme: () => calls.add('color'),
        onRandomizeParams: () => calls.add('params'),
        onOpenWallpaper: () {});
    await _tapTool(tester, 'viewerColorCycleButton');
    await _tapTool(tester, 'viewerRandomOptionsAction');
    await _tapTool(tester, 'randomOption_params');
    expect(calls, ['color', 'params']);
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('text and fullscreen primary row callbacks remain distinct',
      (tester) async {
    var text = 0;
    var fullscreen = 0;
    await _pumpControls(tester,
        isExporting: false,
        onToggleTextOverlay: () => text++,
        onToggleFullscreen: () => fullscreen++,
        onOpenWallpaper: () {});
    await _tapTool(tester, 'viewerTextOverlayFab');
    expect(text, 1);
    expect(fullscreen, 0);
    await _tapTool(tester, 'viewerFullscreenButton');
    expect(text, 1);
    expect(fullscreen, 1);
  });

  for (final locale in const [Locale('en'), Locale('es')]) {
    for (final highContrast in [false, true]) {
      testWidgets(
          'More keyboard and named export actions ${locale.languageCode} contrast=$highContrast',
          (tester) async {
        final calls = <String>[];
        await _pumpControls(tester,
            locale: locale,
            theme: highContrast ? AppTheme.highContrast : AppTheme.dark,
            isExporting: false,
            onOpenExport: () => calls.add('export'),
            onShareLink: () => calls.add('link'),
            onShareImage: () => calls.add('image'),
            onOpenWallpaper: () => calls.add('wallpaper'));
        await _focus(tester, 'viewerSaveShareButton');
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(calls, isEmpty);
        expect(find.byType(BottomSheet), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsNothing);
        for (final entry in const {
          'viewerOpenExportAction': 'export',
          'viewerShareLinkAction': 'link',
          'viewerShareImageAction': 'image',
          'viewerWallpaperAction': 'wallpaper'
        }.entries) {
          await _focus(tester, entry.key);
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();
          expect(calls.last, entry.value);
          expect(find.byType(BottomSheet), findsNothing);
        }
        expect(calls, ['export', 'link', 'image', 'wallpaper']);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('More omits wallpaper on Linux', (tester) async {
    await _pumpControls(tester, isExporting: false, onOpenWallpaper: () {});
    await _openTools(tester, 'viewerOpenExportAction');
    expect(_key('viewerWallpaperAction'), findsNothing);
    for (final key in [
      'viewerOpenExportAction',
      'viewerShareLinkAction',
      'viewerShareImageAction'
    ]) {
      expect(_key(key), findsOneWidget);
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  for (final method in ['pointer', 'keyboard', 'semantics']) {
    testWidgets(
        'short landscape More scrolls to and activates report via $method',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(640, 240);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final semantics = tester.ensureSemantics();

      var reports = 0;
      await _pumpControls(tester,
          isExporting: false,
          showFractalReport: true,
          onReportFractal: () => reports++,
          onOpenWallpaper: () {});
      await _openMore(tester);
      final report = _key('viewerReportFractalFab');
      expect(report.hitTestable(), findsNothing);
      await tester.ensureVisible(report);
      await tester.pumpAndSettle();
      expect(report.hitTestable(), findsOneWidget);
      expect(reports, 0);
      if (method == 'pointer') {
        await tester.tap(report);
      } else if (method == 'keyboard') {
        await _focus(tester, 'viewerReportFractalFab');
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      } else {
        final node =
            tester.getSemantics(find.bySemanticsLabel('Report fractal'));
        expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
        tester.binding.renderViews.single.owner!.semanticsOwner!
            .performAction(node.id, SemanticsAction.tap);
      }
      await tester.pumpAndSettle();
      expect(reports, 1);
      expect(find.byType(BottomSheet), findsNothing);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });
  }

  testWidgets(
      'adaptive primaries replace the rail without a duplicate share FAB',
      (tester) async {
    var exported = false;
    await _pumpControls(tester,
        isExporting: false,
        onOpenExport: () => exported = true,
        onOpenWallpaper: () {});
    for (final key in _primaryKeys) {
      expect(_key(key), findsOneWidget, reason: '$key must stay on the rail');
    }
    for (final key in _secondaryKeys) {
      expect(_key(key), findsNothing);
    }
    expect(_key('viewerShareImageButton'), findsNothing);
    await tester.tap(_key('viewerExportButton'));
    await tester.pumpAndSettle();
    expect(exported, isFalse);
    for (final label in ['Export', 'Copy view link', 'Share image']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('Share & export'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await _openMore(tester);
    for (final key in _secondaryKeys) {
      expect(_key(key), findsOneWidget);
    }
  });

  testWidgets(
      'primary controls and scrollable More stay usable at 3x phone text scale',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await _pumpControls(tester,
        isExporting: false,
        textScale: 3,
        showFractalReport: true,
        onOpenWallpaper: () {});
    for (final key in _primaryKeys) {
      await _reveal(tester, key);
      final rect = tester.getRect(_key(key));
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(320));
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.bottom, lessThanOrEqualTo(568));
    }
    await _openTools(tester, 'viewerOpenExportAction');
    expect(
        find.ancestor(
            of: find.text('Export'),
            matching: find.byType(SingleChildScrollView)),
        findsOneWidget);
    await _openMore(tester);
    for (final key in [..._secondaryKeys, 'viewerReportFractalFab']) {
      await tester.ensureVisible(_key(key));
      await tester.pumpAndSettle();
      final rect = tester.getRect(_key(key));
      expect(rect.left, greaterThanOrEqualTo(0), reason: key);
      expect(rect.right, lessThanOrEqualTo(320), reason: key);
      expect(rect.top, greaterThanOrEqualTo(0), reason: key);
      expect(rect.bottom, lessThanOrEqualTo(568), reason: key);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('Tools sheet has the same heading as its button', (tester) async {
    final handle = tester.ensureSemantics();
    await _pumpControls(tester, isExporting: false, onOpenWallpaper: () {});
    await _openMore(tester);
    final heading = find.descendant(
      of: _key('viewerShortMoreViewport'),
      matching: find.text('Tools'),
    );
    expect(heading, findsOneWidget);
    expect(find.text('Edit fractal'), findsNothing);
    expect(
        tester
            .getSemantics(heading)
            .getSemanticsData()
            .flagsCollection
            .isHeader,
        isTrue);
    handle.dispose();
  });

  for (final (key, name) in const [
    ('viewerKaleidoscopeFab', 'Kaleidoscope'),
    ('viewerFourierFab', 'Fourier view'),
    ('viewerTextOverlayFab', 'Text overlay'),
  ]) {
    testWidgets('$name shows its name and a separate toggle state',
        (tester) async {
      final handle = tester.ensureSemantics();
      var enabled = false;
      for (final expected in [false, true]) {
        await _pumpControls(tester,
            isExporting: false,
            kaleidoscopeEnabled: key == 'viewerKaleidoscopeFab' && enabled,
            fourierEnabled: key == 'viewerFourierFab' && enabled,
            textOverlayEnabled: key == 'viewerTextOverlayFab' && enabled,
            onToggleKaleidoscope: () => enabled = true,
            onToggleFourier: () => enabled = true,
            onToggleTextOverlay: () => enabled = true,
            onOpenWallpaper: () {});
        await _openMore(tester);
        await _reveal(tester, key);
        final row =
            find.ancestor(of: _key(key), matching: find.byType(Stack)).first;
        Finder rowText(String text) =>
            find.descendant(of: row, matching: find.text(text));
        expect(rowText(name), findsOneWidget);
        expect(
            find.descendant(
                of: row,
                matching: find.byIcon(expected
                    ? Icons.toggle_on_outlined
                    : Icons.toggle_off_outlined)),
            findsOneWidget);
        final semantics = find.bySemanticsLabel(name);
        expect(semantics, findsOneWidget);
        final data = tester.getSemantics(semantics).getSemanticsData();
        expect(data.flagsCollection.isToggled,
            expected ? Tristate.isTrue : Tristate.isFalse);
        if (!expected) {
          await _tapTool(tester, key);
          expect(find.byType(BottomSheet), findsNothing);
        }
      }
      handle.dispose();
    });
  }

  testWidgets('Fourier row separates toggle, long press, and explicit Options',
      (tester) async {
    var toggles = 0;
    var settings = 0;
    await _pumpControls(tester,
        isExporting: false,
        fourierEnabled: true,
        onToggleFourier: () => toggles++,
        onOpenFourierSettings: () => settings++,
        onOpenWallpaper: () {});
    await _tapTool(tester, 'viewerFourierFab');
    expect(toggles, 1);
    expect(settings, 0);
    await _tapTool(tester, 'viewerFourierFab', secondary: true);
    expect(toggles, 1);
    expect(settings, 1);
    await _tapTool(tester, 'viewerFourierFabOptions');
    expect(toggles, 1);
    expect(settings, 2);
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets(
      'play starts the looper and a long press opens it; callbacks stay distinct',
      (tester) async {
    var random = 0;
    var looper = 0;
    var play = 0;
    var kaleidoscope = 0;
    await _pumpControls(tester,
        isExporting: false,
        onOpenRandomFractal: () => random++,
        onOpenLooper: () => looper++,
        onToggleLooper: () => play++,
        onToggleKaleidoscope: () => kaleidoscope++,
        onOpenWallpaper: () {});
    // The play button owns the loop; a quick press starts it, a long press
    // opens the editor. There is no separate rail loop button any more.
    for (final entry in const [
      (key: 'viewerRandomFractalFab', expected: [1, 0, 0, 0]),
      (key: 'viewerPlayButton', expected: [1, 0, 1, 0]),
      (key: 'viewerKaleidoscopeFab', expected: [1, 0, 1, 1]),
    ]) {
      await _tapTool(tester, entry.key);
      expect([random, looper, play, kaleidoscope], entry.expected);
    }
    await _tapTool(tester, 'viewerPlayButton', secondary: true);
    expect([random, looper, play, kaleidoscope], [1, 1, 1, 1]);
  });

  for (final locale in const [Locale('en'), Locale('es')]) {
    testWidgets(
        'Mix and Tools offer the same localized random actions ($locale)',
        (tester) async {
      final handle = tester.ensureSemantics();
      final calls = List.filled(4, 0);
      await _pumpControls(tester,
          locale: locale,
          isExporting: false,
          onOpenRandomFractal: () => calls[0]++,
          onRandomizeParams: () => calls[1]++,
          onRandomizePalette: () => calls[2]++,
          onOpenRandomCategories: () => calls[3]++,
          onCycleColorScheme: () => fail('Palette fallback must not run'),
          onOpenWallpaper: () {});
      final l10n =
          AppLocalizations.of(tester.element(_key('viewerRandomFractalFab')))!;
      final entries = [
        ('fractal', l10n.tooltipRandomFractal, Icons.shuffle_rounded),
        ('params', l10n.hudRandomizeTooltip, Icons.casino_outlined),
        ('colors', l10n.randomOptionsColors, Icons.palette_outlined),
        ('categories', l10n.randomCategoriesTitle, Icons.category_outlined),
      ];
      final sheet = find.byType(BottomSheet);
      void expectMenu() {
        expect(find.text(l10n.randomOptionsTitle), findsOneWidget);
        var top = double.negativeInfinity;
        for (final (id, label, icon) in entries) {
          final row = _key('randomOption_$id');
          expect(row, findsOneWidget);
          final y = tester.getTopLeft(row).dy;
          expect(y, greaterThan(top));
          top = y;
          final visualRow =
              find.ancestor(of: row, matching: find.byType(Stack)).first;
          expect(find.descendant(of: visualRow, matching: find.text(label)),
              findsOneWidget);
          expect(
              find.descendant(of: row, matching: find.bySemanticsLabel(label)),
              findsOneWidget);
          final button = tester.widget<FloatingActionButtonWidget>(row);
          expect(button.tooltip, label);
          expect(button.icon, icon);
        }
      }

      for (var i = 0; i < entries.length; i++) {
        await _tapTool(tester, 'viewerRandomFractalFab', secondary: true);
        expectMenu();
        expect(calls, List.generate(4, (index) => index < i ? 1 : 0));
        await _tapTool(tester, 'randomOption_${entries[i].$1}');
        expect(sheet, findsNothing);
        expect(calls, List.generate(4, (index) => index <= i ? 1 : 0));
      }
      await _openMore(tester);
      expect(_key('viewerRandomParamsButton'), findsNothing);
      for (final tool in tester.widgetList<FloatingActionButtonWidget>(
          find.descendant(
              of: sheet, matching: find.byType(FloatingActionButtonWidget)))) {
        if (tool.icon != Icons.tune_rounded) continue;
        final row = find
            .ancestor(of: find.byWidget(tool), matching: find.byType(Stack))
            .first;
        expect(find.descendant(of: row, matching: find.text(l10n.randomize)),
            findsNothing);
      }
      await _tapTool(tester, 'viewerRandomOptionsAction');
      expectMenu();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      expect(calls, [1, 1, 1, 1]);
      handle.dispose();
    });
  }

  testWidgets(
      'random options omit unavailable categories and fall back to cycling colors',
      (tester) async {
    var colors = 0;
    await _pumpControls(tester,
        isExporting: false,
        onCycleColorScheme: () => colors++,
        onOpenWallpaper: () {});
    await _tapTool(tester, 'viewerRandomOptionsAction');
    expect(find.text('Random options'), findsOneWidget);
    expect(_key('randomOption_categories'), findsNothing);
    await _tapTool(tester, 'randomOption_colors');
    expect(colors, 1);
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('kaleidoscope options retain their sheet', (tester) async {
    await _pumpControls(tester, isExporting: false, onOpenWallpaper: () {});
    await _tapTool(tester, 'viewerKaleidoscopeFab', secondary: true);
    expect(find.text('Kaleidoscope sections'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('text row long press edits and report stays conditional',
      (tester) async {
    var edits = 0;
    var reports = 0;
    await _pumpControls(tester,
        isExporting: false,
        onEditTextOverlay: () => edits++,
        onOpenWallpaper: () {});
    await _tapTool(tester, 'viewerTextOverlayFab', secondary: true);
    expect(edits, 1);
    await _openMore(tester);
    expect(_key('viewerReportFractalFab'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await _pumpControls(tester,
        isExporting: false,
        showFractalReport: true,
        onReportFractal: () => reports++,
        onOpenWallpaper: () {});
    await _tapTool(tester, 'viewerReportFractalFab');
    expect(reports, 1);
  });

  testWidgets('all primary and secondary tools keep minimum 48dp tap targets',
      (tester) async {
    await _pumpControls(tester, isExporting: false, onOpenWallpaper: () {});
    for (final key in [..._primaryKeys, ..._secondaryKeys]) {
      final tool = await _reveal(tester, key);
      final size = tester.getSize(tool);
      expect(size.width, greaterThanOrEqualTo(48), reason: key);
      expect(size.height, greaterThanOrEqualTo(48), reason: key);
    }
  });

  testWidgets('landscape toolbar is a bounded rail with named tools',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(844, 390);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final semantics = tester.ensureSemantics();
    await _pumpControls(tester, isExporting: false, onOpenWallpaper: () {});
    final rail = tester.getSize(_key('viewerFabColumn'));
    expect(rail.height, greaterThan(rail.width));
    expect(rail.height, lessThan(390));
    final first = tester.getTopLeft(_key(_primaryKeys.first));
    final last = tester.getTopLeft(_key(_primaryKeys.last));
    expect(last.dx, first.dx);
    expect(last.dy, greaterThan(first.dy));
    for (final key in _primaryKeys) {
      final tool = _key(key);
      await tester.ensureVisible(tool);
      await tester.pumpAndSettle();
      expect(tool.hitTestable(), findsOneWidget);
      final button = tester.widget<FloatingActionButtonWidget>(tool);
      expect(find.bySemanticsLabel(button.tooltip), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  for (final locale in const [Locale('en'), Locale('es')]) {
    for (final width in [320.0, 390.0, 768.0]) {
      testWidgets('labeled toolbar fits $width ${locale.languageCode}',
          (tester) async {
        await tester.binding.setSurfaceSize(Size(width, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await _pumpControls(tester,
            locale: locale,
            theme: AppTheme.dark,
            isExporting: false,
            onOpenWallpaper: () {});
        final l10n =
            AppLocalizations.of(tester.element(_key('viewerFabColumn')))!;
        for (final label in [
          l10n.viewerUndo,
          l10n.viewerPlayCompact,
          l10n.viewerEditCompact,
          l10n.viewerColorCompact,
          l10n.viewerMixCompact,
          l10n.viewerSaveCompact,
        ]) {
          expect(find.text(label), findsOneWidget);
          await tester.ensureVisible(find.text(label));
          final caption = tester.getRect(find.text(label));
          expect(caption.left, greaterThanOrEqualTo(0));
          expect(caption.right, lessThanOrEqualTo(width));
        }
        for (final key in _primaryKeys) {
          await tester.ensureVisible(_key(key));
          final rect = tester.getRect(_key(key));
          expect(rect.left, greaterThanOrEqualTo(0));
          expect(rect.right, lessThanOrEqualTo(width));
          expect(rect.width, greaterThanOrEqualTo(48));
          expect(rect.height, greaterThanOrEqualTo(48));
        }
        final toolbar = tester.widget<Material>(_key('viewerFabColumn'));
        expect(toolbar.color, AppTheme.dark.colorScheme.surface);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('short large-text toolbar keeps all primary targets visible',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await _pumpControls(tester,
        isExporting: false, textScale: 2, onOpenWallpaper: () {});
    for (final key in _primaryKeys) {
      await tester.ensureVisible(_key(key));
      final rect = tester.getRect(_key(key));
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.bottom, lessThanOrEqualTo(568));
      expect(_key(key).hitTestable(), findsOneWidget);
      expect(tester.widget<FloatingActionButtonWidget>(_key(key)).tooltip,
          isNotEmpty);
    }
    expect(tester.takeException(), isNull);
  });

  for (final locale in const [Locale('en'), Locale('es')]) {
    testWidgets(
        'Edit opens Controls directly without the tip row ${locale.languageCode}',
        (tester) async {
      var opened = 0;
      var randomized = 0;
      await _pumpControls(tester,
          locale: locale,
          isExporting: false,
          onOpenControls: () => opened++,
          onRandomizeParams: () => randomized++,
          onOpenWallpaper: () {});
      expect(_key('viewerOverflowMenu'), findsNothing);
      expect(_key('viewerDismissRandomHint'), findsNothing);
      await _tapTool(tester, 'viewerControlsButton');
      expect(find.byType(BottomSheet), findsNothing);
      expect(randomized, 1);
      await _tapTool(tester, 'viewerControlsButton', secondary: true);
      expect(find.byType(BottomSheet), findsNothing);
      expect(randomized, 1);
      expect(opened, 1);
      expect(find.byType(BottomSheet), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('keyboard traversal follows the visible primary actions',
      (tester) async {
    await _pumpControls(tester, isExporting: false, onOpenWallpaper: () {});
    for (final key
        in _primaryKeys.where((key) => _key(key).evaluate().isNotEmpty)) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      final gesture = find.descendant(
          of: _key(key), matching: find.byType(GestureDetector));
      expect(Focus.of(tester.element(gesture)).hasFocus, isTrue, reason: key);
    }
  });

  testWidgets(
      'More tab order retains secondary shortcuts and scrolls to fullscreen',
      (tester) async {
    await _pumpControls(tester,
        isExporting: false,
        canGoNextFractal: true,
        onNextFractal: () {},
        onOpenWallpaper: () {});
    await _focus(tester, 'viewerEditParametersAction');
    final menuTools = tester
        .widgetList<FloatingActionButtonWidget>(find.descendant(
            of: find.byType(BottomSheet),
            matching: find.byType(FloatingActionButtonWidget)))
        .map((tool) => (tool.key! as ValueKey<String>).value)
        .toList();
    expect(
        menuTools,
        containsAll([
          'viewerRandomOptionsAction',
          'viewerColorCycleButton',
          'viewerColorCycleButtonOptions',
          'viewerKaleidoscopeFab',
          'viewerKaleidoscopeFabOptions',
          'viewerFourierFab',
          'viewerFourierFabOptions',
          'viewerTextOverlayFab',
          'viewerTextOverlayFabOptions',
          'viewerRedoButton',
          'viewerFullscreenButton'
        ]));
    for (final key in menuTools.skip(1)) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      final gesture = find.descendant(
          of: _key(key), matching: find.byType(GestureDetector));
      expect(Focus.of(tester.element(gesture)).hasFocus, isTrue, reason: key);
      expect(_key(key).hitTestable(), findsOneWidget, reason: key);
    }
  });

  for (final theme in [AppTheme.dark, AppTheme.highContrast]) {
    final highContrast = theme == AppTheme.highContrast;
    testWidgets('filled Play contrast (high contrast: $highContrast)',
        (tester) async {
      await _pumpControls(tester,
          theme: theme, isExporting: false, onOpenWallpaper: () {});
      final cell = find
          .ancestor(of: _key('viewerPlayButton'), matching: find.byType(Stack))
          .first;
      final paint =
          find.descendant(of: cell, matching: find.byType(IgnorePointer)).first;
      final surface =
          find.descendant(of: paint, matching: find.byType(Container)).first;
      final fill =
          (tester.widget<Container>(surface).decoration! as BoxDecoration)
              .color!;
      final caption = tester.widget<Text>(
          find.descendant(of: paint, matching: find.text('Play')));
      final icon = tester.widget<Icon>(find.descendant(
          of: paint, matching: find.byIcon(Icons.play_arrow_rounded)));
      final colors = theme.colorScheme;
      expect(fill, colors.primary);
      expect(icon.color, colors.onPrimary);
      expect(caption.style!.color, colors.onPrimary);
      final luminances = [
        fill.computeLuminance(),
        caption.style!.color!.computeLuminance()
      ]..sort();
      expect((luminances.last + 0.05) / (luminances.first + 0.05),
          greaterThanOrEqualTo(4.5));
    });
  }

  testWidgets('toggle rows and Play expose state and a changed neutral surface',
      (tester) async {
    final handle = tester.ensureSemantics();

    final offColors = <String, Color?>{};
    Color? surface(String key) => tester
        .widgetList<Container>(find.descendant(
            of: find
                .ancestor(of: _key(key), matching: find.byType(Stack))
                .first,
            matching: find.byType(Container)))
        .map((c) => c.decoration)
        .whereType<BoxDecoration>()
        .where((d) => d.shape == BoxShape.circle)
        .last
        .color;
    for (final selected in [false, true]) {
      await _pumpControls(tester,
          theme: AppTheme.dark,
          isExporting: false,
          textOverlayEnabled: selected,
          kaleidoscopeEnabled: selected,
          looperPlaying: selected,
          fourierEnabled: selected,
          onOpenWallpaper: () {});
      await _openMore(tester);
      for (final key in [
        'viewerTextOverlayFab',
        'viewerKaleidoscopeFab',
        'viewerPlayButton',
        'viewerFourierFab'
      ]) {
        await _reveal(tester, key);
        final button = tester.widget<FloatingActionButtonWidget>(_key(key));
        expect(button.selected, selected);
        final data = tester
            .getSemantics(find.bySemanticsLabel(button.tooltip))
            .getSemanticsData();
        final play = key == 'viewerPlayButton';
        final state = selected ? Tristate.isTrue : Tristate.isFalse;
        expect(data.flagsCollection.isSelected, play ? state : Tristate.none);
        expect(data.flagsCollection.isToggled, play ? Tristate.none : state);
        if (!selected) {
          offColors[key] = surface(key);
        } else {
          expect(surface(key), isNot(offColors[key]));
        }
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
    }
    handle.dispose();
  });

  for (final locale in const [Locale('en'), Locale('es')]) {
    testWidgets('Redo requires forward history ${locale.languageCode}',
        (tester) async {
      final semantics = tester.ensureSemantics();
      const key = 'viewerRedoButton';
      final label = locale.languageCode == 'en' ? 'Redo' : 'Rehacer';
      var calls = 0;
      for (final canGoNext in [false, true]) {
        await _pumpControls(tester,
            locale: locale,
            isExporting: false,
            canGoNextFractal: canGoNext,
            onNextFractal: () => calls++,
            onOpenWallpaper: () {});
        expect(_key(key), findsNothing);
        final redo = await _reveal(tester, key);
        final button = tester.widget<FloatingActionButtonWidget>(redo);
        expect(button.icon, Icons.redo_rounded);
        expect(button.tooltip, label);
        expect(
            find.descendant(of: redo, matching: find.bySemanticsLabel(label)),
            findsOneWidget);
        if (canGoNext) {
          expect(button.onPressed, isNotNull);
          await tester.tap(redo);
          await tester.pumpAndSettle();
          expect(calls, 1);
        } else {
          expect(button.onPressed, isNull);
          expect(calls, 0);
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
        }
      }
      semantics.dispose();
    });

    testWidgets(
        'primary and secondary screen-reader labels ${locale.languageCode}',
        (tester) async {
      final handle = tester.ensureSemantics();

      await _pumpControls(tester,
          locale: locale, isExporting: false, onOpenWallpaper: () {});
      final labels = locale.languageCode == 'en'
          ? const {
              'viewerPreviousFractalButton': 'Undo',
              'viewerPlayButton': 'Start auto-explore',
              'viewerControlsButton': 'Randomize parameters',
              'viewerPaletteButton':
                  'Randomize palette. Long press for palette settings',
              'viewerRandomFractalFab': 'Random Fractal',
            }
          : const {
              'viewerPreviousFractalButton': 'Deshacer',
              'viewerPlayButton': 'Iniciar auto-exploración',
              'viewerControlsButton': 'Aleatorizar parámetros',
              'viewerPaletteButton':
                  'Aleatorizar paleta. Mantén presionado para ajustes de paleta',
              'viewerRandomFractalFab': 'Fractal aleatorio',
            };
      for (final entry in labels.entries) {
        await _reveal(tester, entry.key);
        final button =
            tester.widget<FloatingActionButtonWidget>(_key(entry.key));
        final expectedLabel = entry.value;
        expect(button.tooltip, expectedLabel, reason: entry.key);
        expect(
            find.descendant(
                of: _key(entry.key),
                matching: find.bySemanticsLabel(expectedLabel)),
            findsOneWidget);
      }
      await _openMore(tester);
      for (final key in _secondaryKeys) {
        await _reveal(tester, key);
        final button = tester.widget<FloatingActionButtonWidget>(_key(key));
        expect(button.tooltip, isNotEmpty);
        expect(
            find.descendant(
                of: _key(key), matching: find.bySemanticsLabel(button.tooltip)),
            findsOneWidget);
      }
      handle.dispose();
    });
  }

  testWidgets('Random parameters keeps Controls closed and Tools opens it',
      (tester) async {
    var randomized = 0;
    var opened = 0;
    await _pumpControls(tester,
        isExporting: false,
        onOpenControls: () => opened++,
        onRandomizeParams: () => randomized++,
        onOpenWallpaper: () {});
    await _tapTool(tester, 'viewerRandomOptionsAction');
    await _tapTool(tester, 'randomOption_params');
    expect(randomized, 1);
    expect(opened, 0);
    await _tapTool(tester, 'viewerEditParametersAction');
    expect(randomized, 1);
    expect(opened, 1);
    await _tapTool(tester, 'viewerControlsButton');
    expect(find.byType(BottomSheet), findsNothing);
    expect(randomized, 2);
    expect(opened, 1);
    await _tapTool(tester, 'viewerControlsButton', secondary: true);
    expect(find.byType(BottomSheet), findsNothing);
    expect(randomized, 2);
    expect(opened, 2);
  });

  testWidgets('Enter activates Randomize parameters from the menu',
      (tester) async {
    var randomized = 0;
    await _pumpControls(tester,
        isExporting: false,
        onRandomizeParams: () => randomized++,
        onOpenWallpaper: () {});
    await _tapTool(tester, 'viewerRandomOptionsAction');
    await _focus(tester, 'randomOption_params');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(randomized, 1);
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('Color randomizes and long press opens the picker',
      (tester) async {
    var opened = 0;
    var randomized = 0;
    await _pumpControls(tester,
        isExporting: false,
        onOpenPalettePicker: () => opened++,
        onRandomizePalette: () => randomized++,
        onOpenWallpaper: () {});
    await _tapTool(tester, 'viewerColorCycleButton', secondary: true);
    expect(opened, 1);
    await _tapTool(tester, 'viewerPaletteButton');
    expect(randomized, 1);
    expect(opened, 1);
    await _tapTool(tester, 'viewerPaletteButton', secondary: true);
    expect(randomized, 1);
    expect(opened, 2);
  });

  testWidgets(
      'export disables callbacks, More pointer and keyboard, semantics and dimming',
      (tester) async {
    final handle = tester.ensureSemantics();

    var tapped = false;
    await _pumpControls(tester,
        isExporting: true,
        onOpenControls: () => tapped = true,
        onOpenWallpaper: () => tapped = true);
    for (final key
        in _primaryKeys.where((key) => _key(key).evaluate().isNotEmpty)) {
      final button = tester.widget<FloatingActionButtonWidget>(_key(key));
      expect(button.onPressed, isNull);
      expect(button.onLongPress, isNull);
      await tester.tap(_key(key), warnIfMissed: false);
      await tester.pump();
      final node = tester
          .getSemantics(find.bySemanticsLabel(button.tooltip))
          .getSemanticsData();
      expect(node.hasAction(SemanticsAction.tap), isFalse);
      expect(node.hasAction(SemanticsAction.longPress), isFalse);
      // ignore: deprecated_member_use
      expect(node.hasFlag(SemanticsFlag.isEnabled), isFalse);
      final visualStack =
          find.ancestor(of: _key(key), matching: find.byType(Stack)).first;
      expect(
          find.descendant(
              of: visualStack,
              matching: find
                  .byWidgetPredicate((w) => w is Opacity && w.opacity == 0.38)),
          findsWidgets);
    }
    await _focus(tester, 'viewerControlsButton');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(tapped, isFalse);
    for (final key in _secondaryKeys) {
      expect(_key(key), findsNothing);
    }
    handle.dispose();
  });

  testWidgets('each primary has exactly one labeled screen-reader stop',
      (tester) async {
    final handle = tester.ensureSemantics();

    await _pumpControls(tester, isExporting: false, onOpenWallpaper: () {});
    final labels = <String>[];
    var unlabeled = 0;
    void walk(SemanticsNode node) {
      if (!node.isMergedIntoParent) {
        final data = node.getSemanticsData();
        // Scroll containers are not extra button stops.
        // ignore: deprecated_member_use
        if (data.hasFlag(SemanticsFlag.isButton)) {
          if (data.label.isEmpty) {
            unlabeled++;
          } else {
            labels.add(data.label);
          }
        }
      }
      node.visitChildren((child) {
        walk(child);
        return true;
      });
    }

    // ignore: deprecated_member_use
    walk(tester.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode!);
    expect(unlabeled, 0);
    final visibleCount =
        _primaryKeys.where((key) => _key(key).evaluate().isNotEmpty).length;
    expect(labels, hasLength(visibleCount));
    expect(labels.toSet(), hasLength(visibleCount));
    expect(_key('viewerDismissRandomHint'), findsNothing);
    handle.dispose();
  });

  testWidgets('taps keep haptics under reduced motion', (tester) async {
    final log = <MethodCall>[];
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      log.add(call);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    await _pumpControls(tester,
        isExporting: false, reduceMotion: true, onOpenWallpaper: () {});
    await _tapTool(tester, 'viewerRandomOptionsAction');
    await _tapTool(tester, 'randomOption_params');
    expect(
        log.where((call) =>
            call.method == 'HapticFeedback.vibrate' &&
            call.arguments == 'HapticFeedbackType.mediumImpact'),
        isNotEmpty);
  });
}
