import 'package:bloodlink/app/router.dart';
import 'package:bloodlink/core/config/medical_config.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Help')),
      body: ListView(
        children: [
          const ExpansionTile(
            leading: Icon(Icons.bloodtype),
            title: Text('How do requests work?'),
            childrenPadding: EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              SelectableText(
                'Post the blood group, units, hospital and how soon it is '
                'needed. Everyone signed in sees open requests until they '
                'are fulfilled, cancelled or reach their deadline. You can '
                'have one open request at a time.',
              ),
            ],
          ),
          const ExpansionTile(
            leading: Icon(Icons.lock_outline),
            title: Text('Who can see my phone number?'),
            childrenPadding: EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              SelectableText(
                'Nobody, for now. Requests never include your name or '
                'number. Later, contact details are shared only after a '
                'donor and a requester both agree.',
              ),
            ],
          ),
          const ExpansionTile(
            leading: Icon(Icons.verified_outlined),
            title: Text('What does "verified" mean?'),
            childrenPadding: EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              SelectableText(
                'Hospital staff can confirm a request is real. Users cannot '
                'mark their own requests as verified.',
              ),
            ],
          ),
          ListTile(
            leading: const Icon(Icons.open_in_new),
            title: const Text(
              'Official FAQ (Punjab Blood Transfusion Authority)',
            ),
            subtitle: const Text('Opens inside the app'),
            onTap: () => context.push(AppRoutes.helpFaq),
          ),
          const ExpansionTile(
            leading: Icon(Icons.health_and_safety_outlined),
            title: Text('Can I donate?'),
            childrenPadding: EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [SelectableText(MedicalConfig.eligibilityDisclaimer)],
          ),
        ],
      ),
    );
  }
}
