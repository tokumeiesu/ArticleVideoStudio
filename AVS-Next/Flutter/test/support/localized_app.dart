import 'package:avs_next/avs_language822.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

/// Test the same locale/delegate configuration as the actual shared GUI.
Widget localizedTestApp(Locale locale, Widget home) => MaterialApp(
  locale: locale, supportedLocales: avsLocales822,
  localizationsDelegates: const [AvsUi822.delegate, ...GlobalMaterialLocalizations.delegates],
  home: home,
);
