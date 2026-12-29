import 'dart:async';

import 'package:flog/data/amigos_repository.dart';
import 'package:flog/data/auth_repository.dart';
import 'package:flog/data/campos_repository.dart';
import 'package:flog/data/torneos_propios_repository.dart';
import 'package:flog/models/campo.dart';
import 'package:flog/models/social.dart';
import 'package:flog/models/torneo_propio.dart';
import 'package:flog/state/amigos_state.dart';
import 'package:flog/state/perfil_state.dart';
import 'package:flog/state/sesion_state.dart';
import 'package:flog/state/torneos_propios_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ------------------------------------------------------------ repositorios falsos

class FakeAuth implements AuthRepository {
  final _ctrl = StreamController<SesionUsuario?>.broadcast();
  SesionUsuario? _u;

  void entrarComo(String uid, {String? nombre}) {
    _u = SesionUsuario(uid: uid, nombre: nombre);
    _ctrl.add(_u);
  }

  @override
  SesionUsuario? get actual => _u;
  @override
  Stream<SesionUsuario?> get cambios => _ctrl.stream;
  @override
  Future<void> entrarConGoogle() async => entrarComo('g1', nombre: 'Gina Google');
  @override
  Future<void> entrarConEmail(String email, String contrasena) async => entrarComo(email);
  @override
  Future<void> registrarConEmail(String email, String contrasena) async => entrarComo(email);
  @override
  Future<void> recuperarContrasena(String email) async {}
  @override
  Future<void> salir() async {
    _u = null;
    _ctrl.add(null);
  }

  @override
  Future<void> borrarCuenta() => salir();
}

class FakeCampos implements CamposRepository {
  final campos = <String, Campo>{};
  @override
  Future<List<Campo>> todos() async => campos.values.toList();
  @override
  Future<Campo?> porId(String id) async => campos[id];
  @override
  Future<String> crear(Campo campo) async {
    final id = 'c${campos.length + 1}';
    campos[id] = campo.copyWith(id: id);
    return id;
  }

  @override
  Future<void> actualizar(Campo campo) async => campos[campo.id] = campo;
}

class FakeTorneos implements TorneosPropiosRepository {
  final torneos = <String, TorneoPropio>{};
  final jugadoresDe = <String, Map<String, JugadorTorneo>>{};
  final invitaciones = <String, Invitacion>{};
  final _cambios = StreamController<void>.broadcast();

  void _avisar() => _cambios.add(null);

  Stream<T> _vivo<T>(T Function() f) async* {
    yield f();
    await for (final _ in _cambios.stream) {
      yield f();
    }
  }

  @override
  Stream<List<TorneoPropio>> mios(String uid) => _vivo(() => torneos.values.where((t) => t.miembros.contains(uid)).toList());
  @override
  Stream<TorneoPropio?> torneo(String id) => _vivo(() => torneos[id]);
  @override
  Stream<List<JugadorTorneo>> jugadores(String torneoId) => _vivo(() => jugadoresDe[torneoId]?.values.toList() ?? []);

  @override
  Future<TorneoPropio> crear(TorneoPropio borrador, {JugadorTorneo? jugador}) async {
    final id = 't${torneos.length + 1}';
    final t = borrador.copyWith(id: id, codigo: 'ABC23${torneos.length}', miembros: [borrador.organizador]);
    torneos[id] = t;
    jugadoresDe[id] = {?jugador?.uid: ?jugador};
    _avisar();
    return t;
  }

  @override
  Future<String?> buscarPorCodigo(String codigo) async =>
      torneos.values.where((t) => t.codigo == codigo.toUpperCase()).firstOrNull?.id;
  @override
  Future<TorneoPropio?> leer(String id) async => torneos[id];

  @override
  Future<void> unirse(String torneoId, JugadorTorneo jugador) async {
    final t = torneos[torneoId]!;
    torneos[torneoId] = t.copyWith(miembros: {...t.miembros, jugador.uid}.toList());
    jugadoresDe[torneoId]![jugador.uid] = jugador;
    _avisar();
  }

  @override
  Future<void> abandonar(String torneoId, String uid) async {
    final t = torneos[torneoId]!;
    torneos[torneoId] = t.copyWith(miembros: t.miembros.where((m) => m != uid).toList());
    jugadoresDe[torneoId]!.remove(uid);
    _avisar();
  }

  @override
  Future<void> guardarJugador(String torneoId, JugadorTorneo jugador) async {
    jugadoresDe[torneoId]![jugador.uid] = jugador;
    _avisar();
  }

  @override
  Future<void> guardarGolpes(String torneoId, String uid, List<int?> golpes) async {
    jugadoresDe[torneoId]![uid] = jugadoresDe[torneoId]![uid]!.copyWith(golpes: golpes);
    _avisar();
  }

  @override
  Future<void> cambiarEstado(String torneoId, EstadoTorneo estado) async {
    torneos[torneoId] = torneos[torneoId]!.copyWith(estado: estado);
    _avisar();
  }

  @override
  Future<void> eliminar(TorneoPropio torneo) async {
    torneos.remove(torneo.id);
    _avisar();
  }

  @override
  Stream<List<Invitacion>> invitacionesPara(String uid) =>
      _vivo(() => invitaciones.values.where((i) => i.para == uid && i.pendiente).toList());

  @override
  Future<void> invitar(Invitacion i) async {
    invitaciones['${i.torneoId}_${i.para}'] = Invitacion(
      id: '${i.torneoId}_${i.para}', torneoId: i.torneoId, nombreTorneo: i.nombreTorneo, fecha: i.fecha, de: i.de, deNombre: i.deNombre, para: i.para,
    );
    _avisar();
  }

  @override
  Future<void> responderInvitacion(String id, {required bool aceptar}) async {
    final i = invitaciones[id]!;
    invitaciones[id] = Invitacion(
      id: id, torneoId: i.torneoId, nombreTorneo: i.nombreTorneo, fecha: i.fecha, de: i.de, deNombre: i.deNombre, para: i.para,
      estado: aceptar ? 'aceptada' : 'rechazada',
    );
    _avisar();
  }
}

class FakeAmigos implements AmigosRepository {
  final perfilesGuardados = <String, UsuarioPublico>{};
  final amistadesPorId = <String, Amistad>{};
  final _cambios = StreamController<void>.broadcast();

  @override
  Future<void> guardarPerfil(UsuarioPublico perfil) async => perfilesGuardados[perfil.uid] = perfil;
  @override
  Future<UsuarioPublico?> perfil(String uid) async => perfilesGuardados[uid];
  @override
  Future<List<UsuarioPublico>> perfiles(List<String> uids) async => [for (final u in uids) ?perfilesGuardados[u]];
  @override
  Future<List<UsuarioPublico>> buscar(String texto) async =>
      perfilesGuardados.values.where((p) => p.buscable && normalizar(p.nombre).startsWith(normalizar(texto))).toList();

  @override
  Stream<List<Amistad>> amistades(String uid) async* {
    List<Amistad> mias() => amistadesPorId.values.where((a) => a.miembros.contains(uid)).toList();
    yield mias();
    await for (final _ in _cambios.stream) {
      yield mias();
    }
  }

  @override
  Future<void> solicitar(String yo, String otro) async {
    final a = Amistad(miembros: Amistad.ordenar(yo, otro), solicitante: yo, aceptada: false);
    amistadesPorId[a.id] = a;
    _cambios.add(null);
  }

  @override
  Future<void> aceptar(Amistad amistad) async {
    amistadesPorId[amistad.id] = Amistad(miembros: amistad.miembros, solicitante: amistad.solicitante, aceptada: true);
    _cambios.add(null);
  }

  @override
  Future<void> eliminar(Amistad amistad) async {
    amistadesPorId.remove(amistad.id);
    _cambios.add(null);
  }

  @override
  Future<void> borrarPerfil(String uid) async => perfilesGuardados.remove(uid);
}

// ------------------------------------------------------------ datos

Campo campoSaler() => Campo(
      id: 'c1',
      nombre: 'El Saler',
      club: 'Parador',
      provincia: 'Valencia',
      creadoPor: 'ana',
      hoyos: [for (var i = 1; i <= 18; i++) Hoyo(n: i, par: 4, si: i)],
      barras: const [
        Barra(id: 'amarillas', nombre: 'Amarillas', color: 0xFFF2C230, crCab: 71.2, slopeCab: 128, crDam: 77.0, slopeDam: 135),
        Barra(id: 'rojas', nombre: 'Rojas', color: 0xFFD23C32, crDam: 73.0, slopeDam: 126),
      ],
    );

Future<void> pausa() => Future<void>.delayed(Duration.zero);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('modelos', () {
    test('campo: validación', () {
      expect(campoSaler().errores(), isEmpty);
      expect(Campo.nuevo().errores(), contains('Falta el nombre del campo'));
      final repetido = campoSaler().copyWith(hoyos: [for (var i = 1; i <= 18; i++) Hoyo(n: i, par: 4, si: i == 2 ? 1 : i)]);
      expect(repetido.errores().single, contains('sin repetirse'));
      final sinValoracion = campoSaler().copyWith(barras: const [Barra(id: 'b', nombre: 'Blancas', color: 0)]);
      expect(sinValoracion.errores().single, contains('falta el CR'));
    });

    test('campo: json de ida y vuelta', () {
      final c = campoSaler();
      final r = Campo.fromJson('c1', c.toJson());
      expect(r.par, 72);
      expect(r.barras[0].slopeCab, 128);
      expect(r.barras[1].crCab, isNull);
      expect(r.barras[1].crDam, 73.0);
      expect(r.toJson(), c.toJson());
    });

    test('hándicap de juego por barras y categoría', () {
      final c = campoSaler();
      expect(c.handicapJuego(handicapIndex: 18.4, barraId: 'amarillas', categoria: Categoria.caballeros, porcentaje: 100), 20);
      expect(c.handicapJuego(handicapIndex: 18.4, barraId: 'rojas', categoria: Categoria.caballeros), isNull);
      // 18,4 × 126/113 + 1 = 21,52 → × 95 % = 20,44
      expect(c.handicapJuego(handicapIndex: 18.4, barraId: 'rojas', categoria: Categoria.damas), 20);
    });

    test('torneo y jugador: json y clasificación', () {
      final t = TorneoPropio(id: 't1', nombre: 'Liga', fecha: '2026-12-20', organizador: 'ana', campo: campoSaler(), codigo: 'ABC234', miembros: const ['ana']);
      final r = TorneoPropio.fromJson('t1', t.toJson());
      expect(r.campo.par, 72);
      expect(r.codigo, 'ABC234');
      expect(r.estado, EstadoTorneo.abierto);

      const j = JugadorTorneo(uid: 'ana', nombre: 'Ana', handicapIndex: 18.4, barraId: 'amarillas', categoria: Categoria.caballeros, handicapJuego: 18);
      final conGolpes = j.conGolpe(0, 5, 18).conGolpe(1, 0, 18);
      final rj = JugadorTorneo.fromJson('ana', conGolpes.toJson());
      expect(rj.golpes.take(3), [5, 0, null]);
      expect(t.tarjeta(rj).total, 2);
      expect(t.clasificacion([rj]).single.puntos, 2);
    });

    test('amistad: id ordenado y solicitudes recibidas', () {
      expect(Amistad.idPara('zoe', 'ana'), 'ana_zoe');
      const a = Amistad(miembros: ['ana', 'zoe'], solicitante: 'zoe', aceptada: false);
      expect(a.recibidaPor('ana'), isTrue);
      expect(a.recibidaPor('zoe'), isFalse);
      expect(a.otro('ana'), 'zoe');
    });
  });

  group('estado con repositorios falsos', () {
    late FakeAuth auth;
    late FakeAmigos amigosRepo;
    late FakeTorneos torneosRepo;
    late PerfilState perfil;
    late SesionState sesion;
    late TorneosPropiosState propios;
    late AmigosState amigos;

    setUp(() async {
      auth = FakeAuth();
      amigosRepo = FakeAmigos();
      torneosRepo = FakeTorneos();
      perfil = PerfilState();
      await perfil.cargar();
      await perfil.guardar(const Perfil(nombre: 'Ana López', club: 'Escorpión', handicap: 18.4));
      sesion = SesionState(auth: auth, amigos: amigosRepo, perfil: perfil);
      await sesion.iniciar();
      propios = TorneosPropiosState(sesion: sesion, perfil: perfil, torneos: torneosRepo, campos: FakeCampos());
      amigos = AmigosState(sesion: sesion, repo: amigosRepo);
    });

    test('al entrar se publica el perfil público (sin licencia ni email)', () async {
      auth.entrarComo('ana');
      await pausa();
      final p = amigosRepo.perfilesGuardados['ana']!;
      expect(p.nombre, 'Ana López');
      expect(p.handicap, 18.4);
      expect(p.toJson().keys, isNot(contains('licencia')));
      expect(p.toJson()['nombreBusqueda'], 'ana lopez');
    });

    test('crear torneo, unirse con código y apuntar golpes', () async {
      auth.entrarComo('ana');
      await pausa();
      final t = await propios.crear(
        nombre: 'Liga de amigos',
        fecha: '2026-12-20',
        campo: campoSaler(),
        juego: (barraId: 'amarillas', categoria: Categoria.caballeros, handicapIndex: 18.4),
      );
      await pausa();
      expect(propios.mios.single.id, t.id);
      expect(torneosRepo.jugadoresDe[t.id]!['ana']!.handicapJuego, 19);

      // Bea se une con el código.
      auth.entrarComo('bea');
      await pausa();
      final encontrado = await propios.buscarPorCodigo(t.codigo.toLowerCase());
      await propios.unirse(encontrado, barraId: 'rojas', categoria: Categoria.damas, handicapIndex: 10);
      await pausa();
      expect(propios.mios.single.miembros, ['ana', 'bea']);

      final bea = torneosRepo.jugadoresDe[t.id]!['bea']!;
      await propios.apuntar(encontrado, bea, 0, 4);
      expect(torneosRepo.jugadoresDe[t.id]!['bea']!.golpes.take(2), [4, null]);
      expect(torneosRepo.jugadoresDe[t.id]!['bea']!.golpes.length, 18);
    });

    test('código inexistente o torneo cerrado', () async {
      auth.entrarComo('ana');
      await pausa();
      expect(() => propios.buscarPorCodigo('ZZZZZZ'), throwsA(anything));
      final t = await propios.crear(nombre: 'X', fecha: '2026-12-20', campo: campoSaler());
      await propios.cambiarEstado(t, EstadoTorneo.cerrado);
      final cerrado = await propios.leer(t.id);
      expect(
        () => propios.unirse(cerrado!, barraId: 'amarillas', categoria: Categoria.caballeros, handicapIndex: 5),
        throwsA(anything),
      );
    });

    test('amistad: si el otro ya me la pidió, solicitar la acepta', () async {
      await amigosRepo.guardarPerfil(const UsuarioPublico(uid: 'bea', nombre: 'Bea Martí'));
      await amigosRepo.solicitar('bea', 'ana');
      auth.entrarComo('ana');
      await pausa();
      await pausa();
      expect(amigos.recibidas.single.nombre, 'Bea Martí');
      final resultados = await amigos.buscar('bea');
      await amigos.solicitar(resultados.single);
      await pausa();
      expect(amigos.amigos.single.uid, 'bea');
      expect(amigos.recibidas, isEmpty);
    });

    test('invitar a un amigo y aceptar uniéndose', () async {
      auth.entrarComo('ana');
      await pausa();
      final t = await propios.crear(nombre: 'Liga', fecha: '2026-12-20', campo: campoSaler());
      await propios.invitar(t, const UsuarioPublico(uid: 'bea', nombre: 'Bea'));

      auth.entrarComo('bea');
      await pausa();
      await pausa();
      expect(propios.invitaciones.single.deNombre, 'Ana López');
      await propios.unirse(t, barraId: 'amarillas', categoria: Categoria.caballeros, handicapIndex: 12);
      await pausa();
      expect(propios.invitaciones, isEmpty);
      expect(propios.mios.single.id, t.id);
    });
  });
}
