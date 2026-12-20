import 'package:bloodlink/features/responses/domain/donor_response.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens a link in another app (dialler, WhatsApp). Tests override it.
final urlLauncherProvider = Provider<Future<bool> Function(Uri)>(
  (ref) =>
      (uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
);

/// The other side's shared number, with Call and WhatsApp buttons.
class ContactActions extends ConsumerWidget {
  const ContactActions({required this.contact, this.role, super.key});

  final ContactCard contact;

  /// Who this is, e.g. "Requester" or "Donor".
  final String? role;

  Future<void> _open(BuildContext context, WidgetRef ref, Uri uri) async {
    final messenger = ScaffoldMessenger.of(context);
    var opened = false;
    try {
      opened = await ref.read(urlLauncherProvider)(uri);
    } on Object {
      opened = false;
    }
    if (!opened) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No app on this phone can open that.')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          children: [
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: Text(contact.name),
              subtitle: Text(contact.phone),
              trailing: role == null ? null : Text(role!),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FilledButton.tonalIcon(
                  onPressed: () =>
                      _open(context, ref, Uri.parse('tel:${contact.phone}')),
                  icon: const Icon(Icons.call),
                  label: const Text('Call'),
                ),
                const SizedBox(width: 12),
                FilledButton.tonalIcon(
                  onPressed: () => _open(
                    context,
                    ref,
                    Uri.parse('https://wa.me/${contact.whatsAppDigits}'),
                  ),
                  icon: const Icon(Icons.chat_outlined),
                  label: const Text('WhatsApp'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
