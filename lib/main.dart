import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/firebase/firebase_providers.dart';
import 'firebase_options.dart';

/// Lancer avec `--dart-define=USE_EMULATORS=true` pour utiliser la suite
/// d'émulateurs Firebase locale (aucun forfait Blaze requis).
const _useEmulators = bool.fromEnvironment('USE_EMULATORS');

/// 10.0.2.2 = machine hôte vue depuis l'émulateur Android. Sur un téléphone
/// réel, passer l'IP locale du PC : `--dart-define=EMULATOR_HOST=192.168.1.20`.
const _emulatorHost = String.fromEnvironment(
  'EMULATOR_HOST',
  defaultValue: '10.0.2.2',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('fr');
  Intl.defaultLocale = 'fr';

  final prefs = await SharedPreferences.getInstance();

  Object? initError;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    if (_useEmulators) {
      await FirebaseAuth.instance.useAuthEmulator(_emulatorHost, 9099);
      FirebaseFirestore.instance.useFirestoreEmulator(_emulatorHost, 8080);
    }
  } catch (e) {
    initError = e;
  }

  runApp(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: initError == null
          ? const TawsilaApp()
          : FirebaseSetupErrorApp(error: initError),
    ),
  );
}
