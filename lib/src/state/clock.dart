import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The current Unix time in seconds, updated as each second begins.
final clockProvider = NotifierProvider.autoDispose<Clock, int>(Clock.new);

class Clock extends Notifier<int> {
  late Timer _timer;

  @override
  int build() {
    ref.onDispose(() => _timer.cancel());
    return _tick();
  }

  int _tick() {
    final now = DateTime.now().millisecondsSinceEpoch;
    _timer = Timer(
      Duration(milliseconds: 1000 - now % 1000),
      () => state = _tick(),
    );
    return now ~/ 1000;
  }
}
