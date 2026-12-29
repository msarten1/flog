import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/config.dart';
import 'core/theme.dart';
import 'features/amigos/amigos_page.dart';
import 'features/bienvenida/bienvenida_page.dart';
import 'features/calendario/calendario_page.dart';
import 'features/campos/editar_campo_page.dart';
import 'features/campos/elegir_campo_page.dart';
import 'features/configuracion/configuracion_page.dart';
import 'features/hoy/hoy_page.dart';
import 'features/inscripcion/inscripcion_page.dart';
import 'features/jugar/jugar_page.dart';
import 'features/jugar/nuevo_torneo_page.dart';
import 'features/jugar/partida_page.dart';
import 'features/jugar/tarjeta_page.dart';
import 'features/perfil/perfil_page.dart';
import 'features/sesion/entrar_page.dart';
import 'features/torneos/detalle_page.dart';
import 'models/campo.dart';
import 'services/push_service.dart';
import 'state/perfil_state.dart';

final _rootKey = GlobalKey<NavigatorState>();

late GoRouter flogRouter;

GoRouter crearRouter(PerfilState perfil) => GoRouter(
  navigatorKey: _rootKey,
  initialLocation: '/hoy',
  refreshListenable: perfil,
  redirect: (_, state) {
    if (!perfil.cargado) return null;
    final enBienvenida = state.matchedLocation == '/bienvenida';
    if (!perfil.bienvenidaHecha && !enBienvenida) return '/bienvenida';
    if (perfil.bienvenidaHecha && enBienvenida) return '/hoy';
    return null;
  },
  routes: [
    GoRoute(path: '/bienvenida', parentNavigatorKey: _rootKey, builder: (_, _) => const BienvenidaPage()),
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => _Shell(shell: shell),
      branches: [
        StatefulShellBranch(routes: [GoRoute(path: '/hoy', builder: (_, _) => const HoyPage())]),
        StatefulShellBranch(routes: [GoRoute(path: '/calendario', builder: (_, _) => const CalendarioPage())]),
        StatefulShellBranch(routes: [GoRoute(path: '/jugar', builder: (_, _) => const JugarPage())]),
        StatefulShellBranch(routes: [GoRoute(path: '/perfil', builder: (_, _) => const PerfilPage())]),
      ],
    ),
    GoRoute(
      path: '/torneo/:id',
      parentNavigatorKey: _rootKey,
      builder: (_, state) => DetallePage(id: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/configuracion',
      parentNavigatorKey: _rootKey,
      builder: (_, _) => const ConfiguracionPage(),
    ),
    GoRoute(
      path: '/inscribir/:id',
      parentNavigatorKey: _rootKey,
      builder: (_, state) => InscripcionPage(id: state.pathParameters['id']!),
    ),
    GoRoute(path: '/entrar', parentNavigatorKey: _rootKey, builder: (_, _) => const EntrarPage()),
    GoRoute(path: '/amigos', parentNavigatorKey: _rootKey, builder: (_, _) => const AmigosPage()),
    GoRoute(path: '/jugar/nuevo', parentNavigatorKey: _rootKey, builder: (_, _) => const NuevoTorneoPage()),
    GoRoute(path: '/campo/elegir', parentNavigatorKey: _rootKey, builder: (_, _) => const ElegirCampoPage()),
    GoRoute(path: '/campo/nuevo', parentNavigatorKey: _rootKey, builder: (_, _) => const EditarCampoPage()),
    GoRoute(
      path: '/campo/:id',
      parentNavigatorKey: _rootKey,
      builder: (_, state) => EditarCampoPage(inicial: state.extra as Campo?),
    ),
    GoRoute(
      path: '/partida/:id',
      parentNavigatorKey: _rootKey,
      builder: (_, state) => PartidaPage(id: state.pathParameters['id']!),
      routes: [
        GoRoute(
          path: 'tarjeta',
          parentNavigatorKey: _rootKey,
          builder: (_, state) => TarjetaPage(id: state.pathParameters['id']!, jugadorUid: state.uri.queryParameters['j']),
        ),
      ],
    ),
  ],
);

class FlogApp extends StatefulWidget {
  const FlogApp({super.key});

  @override
  State<FlogApp> createState() => _FlogAppState();
}

class _FlogAppState extends State<FlogApp> {
  StreamSubscription<String?>? _sub;

  @override
  void initState() {
    super.initState();
    flogRouter = crearRouter(context.read<PerfilState>());
    // Al tocar una notificación: abrir el torneo o la pantalla de inicio.
    _sub = context.read<PushService>().alAbrir.listen((id) {
      if (id != null && id.isNotEmpty) {
        flogRouter.push('/torneo/$id');
      } else {
        flogRouter.go('/hoy');
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: FlogConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: FlogTheme.claro,
      darkTheme: FlogTheme.oscuro,
      themeMode: ThemeMode.system,
      routerConfig: flogRouter,
      locale: const Locale('es', 'ES'),
      supportedLocales: const [Locale('es', 'ES')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    );
  }
}

class _Shell extends StatelessWidget {
  const _Shell({required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Hoy'),
          NavigationDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month), label: 'Calendario'),
          NavigationDestination(icon: Icon(Icons.sports_golf_outlined), selectedIcon: Icon(Icons.sports_golf), label: 'Jugar'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Perfil'),
        ],
      ),
    );
  }
}
