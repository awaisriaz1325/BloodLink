import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The source of "now". Overridden in tests with a fixed time.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// The current time, refreshed every 30 seconds so countdowns and expiry
/// update while a screen stays open.
class NowController extends Notifier<DateTime> {
  static const refreshEvery = Duration(seconds: 30);

  @override
  DateTime build() {
    final timer = Timer.periodic(refreshEvery, (_) => tick());
    ref.onDispose(timer.cancel);
    return ref.watch(clockProvider)();
  }

  void tick() => state = ref.read(clockProvider)();
}

final nowProvider = NotifierProvider<NowController, DateTime>(
  NowController.new,
);
