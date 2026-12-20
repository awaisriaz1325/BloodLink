import 'package:bloodlink/features/hospitals/data/hospital_providers.dart';
import 'package:bloodlink/features/hospitals/data/sqlite_hospital_cache.dart';
import 'package:bloodlink/app/app.dart';
import 'package:bloodlink/core/storage/app_database.dart';
import 'package:bloodlink/core/storage/local_settings.dart';
import 'package:bloodlink/features/impact/data/sqlite_donation_log_store.dart';
import 'package:bloodlink/features/impact/domain/donation_log.dart';
import 'package:bloodlink/features/requests/data/sqlite_pending_request_store.dart';
import 'package:bloodlink/features/requests/domain/pending_request_store.dart';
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
  final db = await AppDatabase.open();

  runApp(
    ProviderScope(
      overrides: [
        localSettingsProvider.overrideWithValue(settings),
        donationLogStoreProvider.overrideWithValue(SqliteDonationLogStore(db)),
        hospitalCacheProvider.overrideWithValue(SqliteHospitalCache(db)),
        pendingRequestStoreProvider.overrideWithValue(
          SqlitePendingRequestStore(db),
        ),
      ],
      child: const BloodLinkApp(),
    ),
  );
}
