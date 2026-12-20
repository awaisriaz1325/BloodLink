import 'package:bloodlink/app/session/session_providers.dart';
import 'package:bloodlink/app/session/session_status.dart';
import 'package:bloodlink/core/widgets/not_found_screen.dart';
import 'package:bloodlink/features/auth/presentation/sign_in_screen.dart';
import 'package:bloodlink/features/home/presentation/home_screen.dart';
import 'package:bloodlink/features/onboarding/presentation/intro_screen.dart';
import 'package:bloodlink/features/onboarding/presentation/splash_screen.dart';
import 'package:bloodlink/features/profile/domain/user_role.dart';
import 'package:bloodlink/features/profile/presentation/profile_setup_screen.dart';
import 'package:bloodlink/features/profile/presentation/role_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Route paths, in one place so screens never hard-code strings.
abstract final class AppRoutes {
  static const String home = '/';
  static const String splash = '/splash';
  static const String intro = '/intro';
  static const String signIn = '/sign-in';
  static const String setupRole = '/setup/role';
  static const String setupProfile = '/setup/profile';

  static String setupProfileFor(UserRole role) =>
      '$setupProfile?role=${role.name}';
}

const _gatePaths = {
  AppRoutes.splash,
  AppRoutes.intro,
  AppRoutes.signIn,
  AppRoutes.setupRole,
  AppRoutes.setupProfile,
};

/// Decides where the user may be, given their [status]. Returns the path
/// to send them to, or null to let them stay on [location] (a path, no
/// query string).
String? redirectFor(SessionStatus status, String location) {
  String? onlyAt(Set<String> allowed, String fallback) =>
      allowed.contains(location) ? null : fallback;

  return switch (status) {
    SessionLoading() ||
    SessionError() => onlyAt({AppRoutes.splash}, AppRoutes.splash),
    NeedsOnboarding() => onlyAt({AppRoutes.intro}, AppRoutes.intro),
    SignedOut() => onlyAt({AppRoutes.signIn}, AppRoutes.signIn),
    NeedsSetup() => onlyAt({
      AppRoutes.setupRole,
      AppRoutes.setupProfile,
    }, AppRoutes.setupRole),
    SessionReady() => _gatePaths.contains(location) ? AppRoutes.home : null,
  };
}

final routerProvider = Provider<GoRouter>((ref) {
  final status = ValueNotifier<SessionStatus>(ref.read(sessionStatusProvider));
  ref.listen(sessionStatusProvider, (_, next) => status.value = next);

  final router = GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: status,
    redirect: (context, state) => redirectFor(status.value, state.uri.path),
    routes: [
      GoRoute(
        path: AppRoutes.home,
        builder: (context, state) => const HomeScreen(),
      ),
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.intro,
        builder: (context, state) => const IntroScreen(),
      ),
      GoRoute(
        path: AppRoutes.signIn,
        builder: (context, state) => const SignInScreen(),
      ),
      GoRoute(
        path: AppRoutes.setupRole,
        builder: (context, state) => const RoleScreen(),
      ),
      GoRoute(
        path: AppRoutes.setupProfile,
        redirect: (context, state) =>
            UserRole.fromName(state.uri.queryParameters['role']) == null
            ? AppRoutes.setupRole
            : null,
        builder: (context, state) => ProfileSetupScreen(
          role: UserRole.fromName(state.uri.queryParameters['role'])!,
        ),
      ),
    ],
    errorBuilder: (context, state) => const NotFoundScreen(),
  );
  ref.onDispose(() {
    router.dispose();
    status.dispose();
  });
  return router;
});
