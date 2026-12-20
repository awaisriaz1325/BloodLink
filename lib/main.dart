import 'package:bloodlink/app/app.dart';
import 'package:bloodlink/core/storage/local_settings.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:material_ui/material_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // On Android, options come from android/app/google-services.json.
  await Firebase.initializeApp();
  await GoogleSignIn.instance.initialize();
  final settings = await SharedPrefsLocalSettings.create();

  runApp(
    ProviderScope(
      overrides: [localSettingsProvider.overrideWithValue(settings)],
      child: const BloodLinkApp(),
    ),
  );
}
