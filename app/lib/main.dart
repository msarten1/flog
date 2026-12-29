import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'data/firebase/firebase_auth_repository.dart';
import 'data/firebase/emuladores.dart';
import 'data/firebase/firebase_datos.dart';
import 'services/push_service.dart';
import 'services/torneos_repository.dart';
import 'state/amigos_state.dart';
import 'state/perfil_state.dart';
import 'state/sesion_state.dart';
import 'state/torneos_propios_state.dart';
import 'state/torneos_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es_ES');
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light),
  );

  // Único punto que decide el backend: para migrar, se cambian estas implementaciones.
  final firebase = await iniciarFirebase();
  if (firebase) await conectarEmuladores();

  final push = PushService();
  final state = TorneosState(TorneosRepository());
  final perfil = PerfilState();
  perfil.addListener(() => state.setInscritos(perfil.inscritos));

  final amigosRepo = firebase ? FirestoreAmigosRepository() : null;
  final sesion = SesionState(auth: firebase ? FirebaseAuthRepository() : null, amigos: amigosRepo, perfil: perfil);
  final propios = TorneosPropiosState(
    sesion: sesion,
    perfil: perfil,
    torneos: firebase ? FirestoreTorneosPropiosRepository() : null,
    campos: firebase ? FirestoreCamposRepository() : null,
  );
  final amigos = AmigosState(sesion: sesion, repo: amigosRepo);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<TorneosState>.value(value: state),
        ChangeNotifierProvider<PushService>.value(value: push),
        ChangeNotifierProvider<PerfilState>.value(value: perfil),
        ChangeNotifierProvider<SesionState>.value(value: sesion),
        ChangeNotifierProvider<TorneosPropiosState>.value(value: propios),
        ChangeNotifierProvider<AmigosState>.value(value: amigos),
      ],
      child: const FlogApp(),
    ),
  );

  // Sin bloquear el primer frame.
  state.iniciar();
  push.init();
  perfil.cargar();
  sesion.iniciar();
}
