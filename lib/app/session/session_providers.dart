import 'package:bloodlink/app/session/session_status.dart';
import 'package:bloodlink/features/auth/data/firebase_auth_repository.dart';
import 'package:bloodlink/features/auth/domain/app_user.dart';
import 'package:bloodlink/features/onboarding/data/onboarding_controller.dart';
import 'package:bloodlink/features/profile/data/firestore_profile_repository.dart';
import 'package:bloodlink/features/profile/domain/user_profile.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final authStateProvider = StreamProvider<AppUser?>(
  (ref) => ref.watch(authRepositoryProvider).authStateChanges(),
);

/// Keyed by uid so a different account never sees a stale profile.
final profileProvider = StreamProvider.family<UserProfile?, String>(
  (ref, uid) => ref.watch(profileRepositoryProvider).watchProfile(uid),
);

final sessionStatusProvider = Provider<SessionStatus>((ref) {
  if (!ref.watch(onboardingSeenProvider)) return const NeedsOnboarding();

  switch (ref.watch(authStateProvider)) {
    case AsyncData(value: null):
      return const SignedOut();
    case AsyncData(value: final AppUser user):
      return switch (ref.watch(profileProvider(user.uid))) {
        AsyncData(value: null) => NeedsSetup(user),
        AsyncData(value: final UserProfile profile) => SessionReady(
          user,
          profile,
        ),
        AsyncError() => const SessionError(
          'We could not load your profile. Check your connection and try '
          'again.',
        ),
        _ => const SessionLoading(),
      };
    case AsyncError():
      return const SessionError(
        'We could not check your sign-in. Check your connection and try '
        'again.',
      );
    default:
      return const SessionLoading();
  }
});
