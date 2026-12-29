import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Con `--dart-define=FLOG_EMULADOR=true` la app usa los emuladores locales de
/// Firebase (`firebase emulators:start --project demo-flog` en app/) en vez del
/// proyecto real. Desde el emulador de Android, el Mac es 10.0.2.2.
const usarEmuladores = bool.fromEnvironment('FLOG_EMULADOR');

Future<void> conectarEmuladores() async {
  if (!usarEmuladores) return;
  const host = String.fromEnvironment('FLOG_EMULADOR_HOST', defaultValue: '10.0.2.2');
  FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
  await FirebaseAuth.instance.useAuthEmulator(host, 9099);
  debugPrint('Flog: usando emuladores de Firebase en $host');
}
