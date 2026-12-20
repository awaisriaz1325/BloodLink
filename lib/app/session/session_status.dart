import 'package:bloodlink/features/auth/domain/app_user.dart';
import 'package:bloodlink/features/profile/domain/user_profile.dart';

/// Where the user is in the app's life cycle. The router turns this into
/// a screen (see `redirectFor`).
sealed class SessionStatus {
  const SessionStatus();
}

class SessionLoading extends SessionStatus {
  const SessionLoading();
}

/// Something failed while loading the session, e.g. no connection on the
/// very first launch or security rules not published yet.
class SessionError extends SessionStatus {
  const SessionError(this.message);
  final String message;
}

class NeedsOnboarding extends SessionStatus {
  const NeedsOnboarding();
}

class SignedOut extends SessionStatus {
  const SignedOut();
}

/// Signed in but has not finished role and profile setup.
class NeedsSetup extends SessionStatus {
  const NeedsSetup(this.user);
  final AppUser user;
}

class SessionReady extends SessionStatus {
  const SessionReady(this.user, this.profile);
  final AppUser user;
  final UserProfile profile;
}
