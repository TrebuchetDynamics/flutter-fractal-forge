import 'package:flutter/material.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/core/services/platform/accessibility_service.dart';
import 'package:flutter_fractals/core/services/storage/exploration_stats_service.dart';
import 'package:flutter_fractals/core/services/storage/renderer_settings_service.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'localized_material_app.dart';

/// Localized shell for `FractalViewerScreen` and `FractalCatalogScreen` tests.
///
/// Set up mock preferences before calling if using default services. The tree
/// disposes its own notifiers; the caller still owns any supplied overrides.
Future<Widget> viewerTestApp({
  required Widget home,
  ModuleRegistry? registry,
  FractalController? controller,
  AccessibilityService? accessibility,
  RendererSettingsService? rendererSettings,
  ExplorationStatsService? explorationStats,
  Locale locale = const Locale('en'),
  ThemeData? theme,
  double? textScale,
  List<SingleChildWidget> extraProviders = const [],
}) async {
  final appRegistry = registry ?? controller?.registry ?? ModuleRegistry();
  final prefs = accessibility == null || rendererSettings == null
      ? await SharedPreferences.getInstance()
      : null;
  return MultiProvider(
    providers: [
      Provider<ModuleRegistry>.value(value: appRegistry),
      if (controller != null)
        ChangeNotifierProvider<FractalController>.value(value: controller)
      else
        ChangeNotifierProvider(create: (_) => FractalController(appRegistry)),
      if (accessibility != null)
        ChangeNotifierProvider<AccessibilityService>.value(value: accessibility)
      else
        ChangeNotifierProvider(create: (_) => AccessibilityService(prefs!)),
      if (rendererSettings != null)
        ChangeNotifierProvider<RendererSettingsService>.value(
          value: rendererSettings,
        )
      else
        ChangeNotifierProvider(create: (_) => RendererSettingsService(prefs!)),
      ChangeNotifierProvider<ExplorationStatsService?>.value(
        value: explorationStats,
      ),
      ...extraProviders,
    ],
    child: localizedMaterialApp(
      home: home,
      locale: locale,
      theme: theme,
      textScale: textScale,
    ),
  );
}
