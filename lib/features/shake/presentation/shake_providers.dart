import 'dart:async';

import 'package:bloodlink/app/router.dart';
import 'package:bloodlink/core/storage/local_settings.dart';
import 'package:bloodlink/features/shake/data/sensors_shake_service.dart';
import 'package:bloodlink/features/shake/domain/shake_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

final shakeServiceProvider = Provider<ShakeService>(
  (ref) => const SensorsShakeService(),
);

/// Shake to request: off unless the user turns it on in Settings.
class ShakeToRequestController extends Notifier<bool> {
  @override
  bool build() => ref.watch(localSettingsProvider).shakeToRequest;

  Future<void> set({required bool enabled}) async {
    await ref.read(localSettingsProvider).setShakeToRequest(enabled);
    state = enabled;
  }
}

final shakeToRequestProvider = NotifierProvider<ShakeToRequestController, bool>(
  ShakeToRequestController.new,
);

/// While enabled, a shake opens the new-request form pre-filled as urgent.
/// It never posts: the user checks the form and taps Post.
class ShakeListener extends ConsumerStatefulWidget {
  const ShakeListener({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<ShakeListener> createState() => _ShakeListenerState();
}

class _ShakeListenerState extends ConsumerState<ShakeListener> {
  StreamSubscription<void>? _sub;

  void _sync(bool enabled) {
    if (enabled && _sub == null) {
      _sub = ref.read(shakeServiceProvider).shakes().listen((_) => _onShake());
    } else if (!enabled && _sub != null) {
      unawaited(_sub!.cancel());
      _sub = null;
    }
  }

  void _onShake() {
    final router = ref.read(routerProvider);
    if (router.state.uri.path == AppRoutes.newRequest) return;
    unawaited(HapticFeedback.mediumImpact());
    router.go(AppRoutes.newRequestFromShake);
  }

  @override
  void initState() {
    super.initState();
    _sync(ref.read(shakeToRequestProvider));
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(shakeToRequestProvider, (_, enabled) => _sync(enabled));
    return widget.child;
  }
}
