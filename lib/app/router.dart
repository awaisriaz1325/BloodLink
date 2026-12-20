import 'package:bloodlink/app/session/session_providers.dart';
import 'package:bloodlink/app/session/session_status.dart';
import 'package:bloodlink/core/widgets/not_found_screen.dart';
import 'package:bloodlink/features/admin/presentation/admin_screen.dart';
import 'package:bloodlink/features/auth/presentation/sign_in_screen.dart';
import 'package:bloodlink/app/shell/app_shell.dart';
import 'package:bloodlink/features/donate/presentation/donate_screen.dart';
import 'package:bloodlink/features/help/presentation/faq_screen.dart';
import 'package:bloodlink/features/help/presentation/help_screen.dart';
import 'package:bloodlink/features/hospitals/presentation/hospitals_screen.dart';
import 'package:bloodlink/features/impact/presentation/impact_screen.dart';
import 'package:bloodlink/features/radar/presentation/radar_screen.dart';
import 'package:bloodlink/features/requests/presentation/new_request_screen.dart';
import 'package:bloodlink/features/requests/presentation/request_detail_screen.dart';
import 'package:bloodlink/features/requests/presentation/requests_feed_screen.dart';
import 'package:bloodlink/features/settings/presentation/settings_screen.dart';
import 'package:bloodlink/features/onboarding/presentation/intro_screen.dart';
import 'package:bloodlink/features/onboarding/presentation/splash_screen.dart';
import 'package:bloodlink/features/profile/domain/user_role.dart';
import 'package:bloodlink/features/profile/presentation/profile_setup_screen.dart';
import 'package:bloodlink/features/profile/presentation/role_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Route paths, in one place so screens never hard-code strings.
abstract final class AppRoutes {
  static const String root = '/';

  /// Where a signed-in, set-up user lands.
  static const String home = requests;

  static const String radar = '/radar';
  static const String requests = '/requests';
  static const String newRequest = '/requests/new';
  static const String newRequestFromShake = '$newRequest?from=shake';
  static const String donate = '/donate';
  static const String impact = '/impact';
  static const String settings = '/settings';
  static const String hospitals = '/hospitals';
  static const String help = '/help';
  static const String helpFaq = '/help/faq';
  static const String admin = '/admin';
  static const String editProfile = '/profile/edit';

  static String requestDetail(String id) => '$requests/$id';
  static const String splash = '/splash';
  static const String intro = '/intro';
  static const String signIn = '/sign-in';
  static const String setupRole = '/setup/role';
  static const String setupProfile = '/setup/profile';

  static String setupProfileFor(UserRole role) =>
      '$setupProfile?role=${role.name}';
}

const _gatePaths = {
  AppRoutes.root,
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
    SessionReady(:final profile) =>
      _gatePaths.contains(location) ||
              (location == AppRoutes.admin && !profile.isAdmin)
          ? AppRoutes.home
          : null,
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
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.radar,
                builder: (context, state) => const RadarScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.requests,
                builder: (context, state) => const RequestsFeedScreen(),
                routes: [
                  GoRoute(
                    path: 'new',
                    builder: (context, state) => NewRequestScreen(
                      fromShake: state.uri.queryParameters['from'] == 'shake',
                    ),
                  ),
                  GoRoute(
                    path: ':id',
                    builder: (context, state) => RequestDetailScreen(
                      requestId: state.pathParameters['id']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.donate,
                builder: (context, state) => const DonateScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.impact,
                builder: (context, state) => const ImpactScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.settings,
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: AppRoutes.hospitals,
        builder: (context, state) => const HospitalsScreen(),
      ),
      GoRoute(
        path: AppRoutes.help,
        builder: (context, state) => const HelpScreen(),
      ),
      GoRoute(
        path: AppRoutes.helpFaq,
        builder: (context, state) => const FaqScreen(),
      ),
      GoRoute(
        path: AppRoutes.admin,
        builder: (context, state) => const AdminScreen(),
      ),
      GoRoute(
        path: AppRoutes.editProfile,
        builder: (context, state) => const EditProfileRoute(),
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

/// Edit profile, for anyone signed in and set up.
class EditProfileRoute extends ConsumerWidget {
  const EditProfileRoute({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      switch (ref.watch(sessionStatusProvider)) {
        SessionReady(:final profile) => ProfileSetupScreen(
          key: ValueKey('edit-${profile.uid}'),
          role: profile.role,
          initial: profile,
        ),
        _ => const SizedBox.shrink(),
      };
}
