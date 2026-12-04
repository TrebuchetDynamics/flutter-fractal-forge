import 'package:flutter/material.dart';
import 'package:flutter_fractals/l10n/app_localizations.dart';

MaterialApp localizedMaterialApp({
  required Widget home,
  Locale locale = const Locale('en'),
  ThemeData? theme,
  double? textScale,
}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: theme,
    builder: textScale == null
        ? null
        : (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
    home: home,
  );
}
