import 'package:bloodlink/app/shell/app_drawer.dart';
import 'package:bloodlink/core/widgets/empty_state.dart';
import 'package:material_ui/material_ui.dart';

/// Impact tab. Badges and the lives-impacted counter arrive in Phase 4.
class ImpactScreen extends StatelessWidget {
  const ImpactScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Impact')),
      drawer: const AppDrawer(),
      body: const EmptyState(
        icon: Icons.emoji_events,
        title: 'Your impact will show here',
        message: 'Badges and the lives you have helped arrive soon.',
      ),
    );
  }
}
