import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';

const _maxContentWidth = 640.0;

extension ContextHelpers on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);

  /// Padding for scroll views that keeps the content at a readable width in
  /// large windows, while the pointer can still scroll anywhere.
  EdgeInsets pageInsets({double margin = 16, double top = 0, double end = 16}) {
    final width = MediaQuery.sizeOf(this).width;
    final side = math.max(margin, (width - _maxContentWidth) / 2);
    return EdgeInsets.fromLTRB(side, top, side, end);
  }

  Future<T?> push<T>(Widget screen) =>
      Navigator.of(this).push<T>(MaterialPageRoute(builder: (_) => screen));
}
