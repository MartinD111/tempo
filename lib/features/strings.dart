import 'package:flutter/widgets.dart';

typedef SaveSettings = Future<void> Function({bool? night, bool? slovene});

extension Translation on BuildContext {
  String words(String sl, String en) =>
      Localizations.localeOf(this).languageCode == 'sl' ? sl : en;
}
