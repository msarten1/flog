import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/dates.dart';
import '../data/campos_repository.dart';
import '../data/errores.dart';
import '../data/torneos_propios_repository.dart';
import '../models/campo.dart';
import '../models/social.dart';
import '../models/torneo_propio.dart';
import 'perfil_state.dart';
import 'sesion_state.dart';

/// Torneos creados por usuarios, catálogo de campos e invitaciones del usuario.
class TorneosPropiosState extends ChangeNotifier {
  TorneosPropiosState({
    required this._sesion,
    required this._perfil,
    TorneosPropiosRepository? torneos,
    this._campos,
  }) : _repo = torneos {
    _sesion.addListener(_alCambiarSesion);
    _alCambiarSesion();
  }

  final SesionState _sesion;
  final PerfilState _perfil;
  final TorneosPropiosRepository? _repo;
  final CamposRepository? _campos;

  String? _uid;
  StreamSubscription<List<TorneoPropio>>? _subTorneos;
  StreamSubscription<List<Invitacion>>? _subInvitaciones;
  List<TorneoPropio> _mios = const [];
  List<Invitacion> _invitaciones = const [];
  bool _cargado = false;
  List<Campo>? _catalogo;

  bool get disponible => _repo != null && _campos != null;
  bool get cargado => _cargado;
  List<TorneoPropio> get mios => _mios;
  List<Invitacion> get invitaciones => _invitaciones;
  String? get uid => _uid;

  TorneosPropiosRepository get _r => _repo ?? (throw const ErrorDatos('El servicio no está disponible.'));
  CamposRepository get _c => _campos ?? (throw const ErrorDatos('El servicio no está disponible.'));

  /// Hoy y próximos (de antes a después), sin cerrar.
  List<TorneoPropio> get proximos {
    final hoy = Fechas.iso(Fechas.hoy());
    return _mios.where((t) => !t.cerrado && t.fecha.compareTo(hoy) >= 0).toList()..sort((a, b) => a.fecha.compareTo(b.fecha));
  }

  /// Cerrados o de días pasados (de más reciente a más antiguo).
  List<TorneoPropio> get jugados {
    final hoy = Fechas.iso(Fechas.hoy());
    return _mios.where((t) => t.cerrado || t.fecha.compareTo(hoy) < 0).toList()..sort((a, b) => b.fecha.compareTo(a.fecha));
  }

  /// El torneo propio de hoy en el que juego (para la pantalla Hoy).
  TorneoPropio? get deHoy {
    for (final t in _mios) {
      if (t.deHoy) return t;
    }
    return null;
  }

  void _alCambiarSesion() {
    final uid = _sesion.uid;
    if (uid == _uid) return;
    _uid = uid;
    _subTorneos?.cancel();
    _subInvitaciones?.cancel();
    _mios = const [];
    _invitaciones = const [];
    _cargado = false;
    final repo = _repo;
    if (uid != null && repo != null) {
      _subTorneos = repo.mios(uid).listen((l) {
        _mios = l;
        _cargado = true;
        notifyListeners();
      }, onError: (Object e) => debugPrint('mios: $e'));
      _subInvitaciones = repo.invitacionesPara(uid).listen((l) {
        _invitaciones = l;
        notifyListeners();
      }, onError: (Object e) => debugPrint('invitaciones: $e'));
    }
    notifyListeners();
  }

  // ----- lectura en vivo de un torneo -----
  Stream<TorneoPropio?> torneo(String id) => _r.torneo(id);
  Stream<List<JugadorTorneo>> jugadores(String id) => _r.jugadores(id);

  TorneoPropio? enCache(String id) {
    for (final t in _mios) {
      if (t.id == id) return t;
    }
    return null;
  }

  // ----- campos -----
  List<Campo>? get catalogo => _catalogo;

  Future<List<Campo>> cargarCampos({bool forzar = false}) async {
    if (_catalogo != null && !forzar) return _catalogo!;
    _catalogo = await _c.todos();
    notifyListeners();
    return _catalogo!;
  }

  /// Crea o actualiza el campo y devuelve la versión guardada (con id).
  Future<Campo> guardarCampo(Campo campo) async {
    final uid = _uid ?? (throw const ErrorDatos('Inicia sesión para guardar campos.'));
    if (campo.id.isEmpty) {
      final c = campo.copyWith(creadoPor: uid);
      final id = await _c.crear(c);
      final guardado = c.copyWith(id: id);
      _catalogo = [...?_catalogo, guardado]..sort((a, b) => a.nombre.compareTo(b.nombre));
      notifyListeners();
      return guardado;
    }
    await _c.actualizar(campo);
    _catalogo = [for (final c in _catalogo ?? const <Campo>[]) c.id == campo.id ? campo : c];
    notifyListeners();
    return campo;
  }

  // ----- crear y unirse -----

  /// Jugador con mis datos para el torneo [t] en las barras indicadas.
  JugadorTorneo miJugador(TorneoPropio t, {required String barraId, required Categoria categoria, double? handicapIndex}) {
    final hi = handicapIndex ?? _perfil.perfil.handicap ?? 36.0;
    final hj = t.campo.handicapJuego(handicapIndex: hi, barraId: barraId, categoria: categoria, porcentaje: t.porcentajeHandicap) ?? 0;
    return JugadorTorneo(
      uid: _uid!,
      nombre: _sesion.nombrePublico,
      handicapIndex: hi,
      barraId: barraId,
      categoria: categoria,
      handicapJuego: hj,
      golpes: List<int?>.filled(t.campo.numHoyos, null),
    );
  }

  Future<TorneoPropio> crear({
    required String nombre,
    required String fecha,
    required Campo campo,
    double porcentaje = 95,
    ({String barraId, Categoria categoria, double handicapIndex})? juego,
  }) async {
    final uid = _uid ?? (throw const ErrorDatos('Inicia sesión para crear torneos.'));
    final borrador = TorneoPropio(id: '', nombre: nombre.trim(), fecha: fecha, organizador: uid, campo: campo, porcentajeHandicap: porcentaje);
    final jugador = juego == null
        ? null
        : miJugador(borrador, barraId: juego.barraId, categoria: juego.categoria, handicapIndex: juego.handicapIndex);
    return _r.crear(borrador, jugador: jugador);
  }

  /// Busca un torneo por código. Lanza [ErrorDatos] si no existe o está cerrado.
  Future<TorneoPropio> buscarPorCodigo(String codigo) async {
    final id = await _r.buscarPorCodigo(codigo);
    final t = id == null ? null : await _r.leer(id);
    if (t == null) throw const ErrorDatos('No hay ningún torneo con ese código.');
    return t;
  }

  Future<TorneoPropio?> leer(String id) => _r.leer(id);

  Future<void> unirse(TorneoPropio t, {required String barraId, required Categoria categoria, required double handicapIndex}) async {
    if (t.cerrado) throw const ErrorDatos('Este torneo ya está cerrado.');
    await _r.unirse(t.id, miJugador(t, barraId: barraId, categoria: categoria, handicapIndex: handicapIndex));
    // Si venía de una invitación, se marca como aceptada.
    for (final i in _invitaciones.where((i) => i.torneoId == t.id)) {
      await _r.responderInvitacion(i.id, aceptar: true);
    }
  }

  Future<void> abandonar(TorneoPropio t) => _r.abandonar(t.id, _uid!);

  // ----- durante el juego -----

  Future<void> apuntar(TorneoPropio t, JugadorTorneo j, int hoyo, int? golpes) {
    final nuevo = j.conGolpe(hoyo, golpes, t.campo.numHoyos);
    return _r.guardarGolpes(t.id, j.uid, nuevo.golpes);
  }

  /// Cambia barras, categoría o hándicap de un jugador y recalcula su hándicap de juego.
  Future<void> actualizarJugador(TorneoPropio t, JugadorTorneo j) {
    final hj = t.campo.handicapJuego(handicapIndex: j.handicapIndex, barraId: j.barraId, categoria: j.categoria, porcentaje: t.porcentajeHandicap);
    return _r.guardarJugador(t.id, j.copyWith(handicapJuego: hj ?? j.handicapJuego));
  }

  Future<void> cambiarEstado(TorneoPropio t, EstadoTorneo e) => _r.cambiarEstado(t.id, e);

  Future<void> eliminar(TorneoPropio t) => _r.eliminar(t);

  // ----- invitaciones -----

  Future<void> invitar(TorneoPropio t, UsuarioPublico amigo) => _r.invitar(Invitacion(
        id: '',
        torneoId: t.id,
        nombreTorneo: t.nombre,
        fecha: t.fecha,
        de: _uid!,
        deNombre: _sesion.nombrePublico,
        para: amigo.uid,
      ));

  Future<void> rechazar(Invitacion i) => _r.responderInvitacion(i.id, aceptar: false);

  @override
  void dispose() {
    _sesion.removeListener(_alCambiarSesion);
    _subTorneos?.cancel();
    _subInvitaciones?.cancel();
    super.dispose();
  }
}
