import 'package:bloodlink/core/widgets/not_found_screen.dart';
import 'package:bloodlink/features/home/presentation/home_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Route paths, in one place so screens never hard-code strings.
abstract final class AppRoutes {
  static const String home = '/';
}

/// The app's router. Phase 2 replaces the single home route with the
/// bottom-tab shell (Radar, Requests, Donate, Impact).
final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: AppRoutes.home,
    routes: [
      GoRoute(
        path: AppRoutes.home,
        name: 'home',
        builder: (context, state) => const HomeScreen(),
      ),
    ],
    errorBuilder: (context, state) => const NotFoundScreen(),
  );
  ref.onDispose(router.dispose);
  return router;
});
