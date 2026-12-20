import 'package:bloodlink/app/shell/app_drawer.dart';
import 'package:bloodlink/core/widgets/empty_state.dart';
import 'package:material_ui/material_ui.dart';

/// Radar tab. The live map arrives in Phase 3.
class RadarScreen extends StatelessWidget {
  const RadarScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Radar')),
      drawer: const AppDrawer(),
      body: const EmptyState(
        icon: Icons.radar,
        title: 'Live map coming soon',
        message:
            'You will see the hospital and donors on their way here, '
            'with approximate distances only.',
      ),
    );
  }
}
