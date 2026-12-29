import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/amigos_repository.dart';
import '../data/errores.dart';
import '../models/social.dart';
import 'sesion_state.dart';

/// Amigos y solicitudes de amistad del usuario.
class AmigosState extends ChangeNotifier {
  AmigosState({required this._sesion, this._repo}) {
    _sesion.addListener(_alCambiarSesion);
    _alCambiarSesion();
  }

  final SesionState _sesion;
  final AmigosRepository? _repo;

  String? _uid;
  StreamSubscription<List<Amistad>>? _sub;
  List<Amistad> _amistades = const [];
  final Map<String, UsuarioPublico> _perfiles = {};

  bool get disponible => _repo != null;
  AmigosRepository get _r => _repo ?? (throw const ErrorDatos('El servicio no está disponible.'));

  UsuarioPublico perfilDe(String uid) => _perfiles[uid] ?? UsuarioPublico(uid: uid, nombre: '…');

  List<UsuarioPublico> get amigos => _lista((a) => a.aceptada);
  List<UsuarioPublico> get recibidas => _lista((a) => a.recibidaPor(_uid!));
  List<UsuarioPublico> get enviadas => _lista((a) => !a.aceptada && a.solicitante == _uid);

  List<UsuarioPublico> _lista(bool Function(Amistad) f) {
    if (_uid == null) return const [];
    return [for (final a in _amistades.where(f)) perfilDe(a.otro(_uid!))]
      ..sort((a, b) => a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()));
  }

  Amistad? amistadCon(String otro) {
    for (final a in _amistades) {
      if (a.miembros.contains(otro)) return a;
    }
    return null;
  }

  void _alCambiarSesion() {
    final uid = _sesion.uid;
    if (uid == _uid) return;
    _uid = uid;
    _sub?.cancel();
    _amistades = const [];
    final repo = _repo;
    if (uid != null && repo != null) {
      _sub = repo.amistades(uid).listen((l) async {
        _amistades = l;
        notifyListeners();
        final faltan = [for (final a in l) a.otro(uid)].where((u) => !_perfiles.containsKey(u)).toList();
        if (faltan.isNotEmpty) {
          for (final p in await repo.perfiles(faltan)) {
            _perfiles[p.uid] = p;
          }
          notifyListeners();
        }
      }, onError: (Object e) => debugPrint('amistades: $e'));
    }
    notifyListeners();
  }

  Future<List<UsuarioPublico>> buscar(String texto) async {
    final r = await _r.buscar(texto);
    for (final p in r) {
      _perfiles[p.uid] = p;
    }
    return r.where((p) => p.uid != _uid).toList();
  }

  /// Envía la solicitud; si el otro ya me la había enviado, la acepta.
  Future<void> solicitar(UsuarioPublico otro) async {
    final yo = _uid ?? (throw const ErrorDatos('Inicia sesión primero.'));
    _perfiles[otro.uid] = otro;
    final existente = amistadCon(otro.uid);
    if (existente != null) {
      if (existente.recibidaPor(yo)) await _r.aceptar(existente);
      return;
    }
    await _r.solicitar(yo, otro.uid);
  }

  Future<void> aceptar(UsuarioPublico otro) async {
    final a = amistadCon(otro.uid);
    if (a != null) await _r.aceptar(a);
  }

  Future<void> eliminar(UsuarioPublico otro) async {
    final a = amistadCon(otro.uid);
    if (a != null) await _r.eliminar(a);
  }

  @override
  void dispose() {
    _sesion.removeListener(_alCambiarSesion);
    _sub?.cancel();
    super.dispose();
  }
}
