import 'package:bloodlink/core/storage/local_settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the intro has been shown. Saved so it appears only once.
class OnboardingController extends Notifier<bool> {
  @override
  bool build() => ref.read(localSettingsProvider).onboardingSeen;

  Future<void> complete() async {
    await ref.read(localSettingsProvider).markOnboardingSeen();
    state = true;
  }
}

final onboardingSeenProvider = NotifierProvider<OnboardingController, bool>(
  OnboardingController.new,
);
