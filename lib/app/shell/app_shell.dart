import 'package:bloodlink/features/location/presentation/location_providers.dart';
import 'package:bloodlink/features/matching/presentation/match_providers.dart';
import 'package:bloodlink/features/matching/presentation/new_match_listener.dart';
import 'package:bloodlink/features/requests/presentation/outbox_providers.dart';
import 'package:bloodlink/features/responses/presentation/trip_host.dart';
import 'package:bloodlink/features/shake/presentation/shake_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Bottom tabs around the four main areas. Each tab keeps its own
/// navigation stack (StatefulShellRoute.indexedStack).
class AppShell extends ConsumerStatefulWidget {
  const AppShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Coming back from Android settings may have changed location access.
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.read(locationAccessProvider.notifier).recheck(),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shell = widget.navigationShell;
    final matches = ref.watch(matchCountProvider);

    Widget withBadge(IconData icon) => Badge(
      isLabelVisible: matches > 0,
      label: Text('$matches'),
      child: Icon(icon),
    );

    return Scaffold(
      body: ShakeListener(
        child: OutboxHost(
          child: TripHost(child: NewMatchListener(child: shell)),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (index) => shell.goBranch(
          index,
          // Tapping the current tab again returns to its first screen.
          initialLocation: index == shell.currentIndex,
        ),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.radar_outlined),
            selectedIcon: Icon(Icons.radar),
            label: 'Radar',
          ),
          NavigationDestination(
            icon: withBadge(Icons.list_alt_outlined),
            selectedIcon: withBadge(Icons.list_alt),
            label: 'Requests',
          ),
          const NavigationDestination(
            icon: Icon(Icons.volunteer_activism_outlined),
            selectedIcon: Icon(Icons.volunteer_activism),
            label: 'Donate',
          ),
          const NavigationDestination(
            icon: Icon(Icons.emoji_events_outlined),
            selectedIcon: Icon(Icons.emoji_events),
            label: 'Impact',
          ),
        ],
      ),
    );
  }
}
