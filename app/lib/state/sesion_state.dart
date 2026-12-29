import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/amigos_repository.dart';
import '../data/auth_repository.dart';
import '../models/social.dart';
import 'perfil_state.dart';

/// Sesión del usuario y su perfil público (nombre, club y hándicap).
///
/// Si Firebase no está disponible, [disponible] es false y la parte de
/// "Jugar" muestra un aviso; el resto de la app funciona igual.
class SesionState extends ChangeNotifier {
  SesionState({this._auth, this._amigos, required this._perfil});

  final AuthRepository? _auth;
  final AmigosRepository? _amigos;
  final PerfilState _perfil;

  static const _kBuscable = 'perfil_buscable';

  StreamSubscription<SesionUsuario?>? _sub;
  SesionUsuario? _usuario;
  bool _buscable = true;
  bool _ocupado = false;
  String? _firmaPublicada;

  bool get disponible => _auth != null;
  SesionUsuario? get usuario => _usuario;
  String? get uid => _usuario?.uid;
  bool get conectado => _usuario != null;
  bool get buscable => _buscable;
  bool get ocupado => _ocupado;

  /// Nombre que ven los demás: el del perfil o, si está vacío, el de la cuenta.
  String get nombrePublico {
    final n = _perfil.perfil.nombre.trim();
    if (n.isNotEmpty) return n;
    final c = _usuario?.nombre?.trim() ?? '';
    if (c.isNotEmpty) return c;
    return _usuario?.email?.split('@').first ?? 'Jugador';
  }

  Future<void> iniciar() async {
    final prefs = await SharedPreferences.getInstance();
    _buscable = prefs.getBool(_kBuscable) ?? true;
    final auth = _auth;
    if (auth == null) return;
    _usuario = auth.actual;
    _sub = auth.cambios.listen((u) {
      final cambio = u?.uid != _usuario?.uid;
      _usuario = u;
      if (cambio) _firmaPublicada = null;
      _publicarPerfil();
      notifyListeners();
    });
    _perfil.addListener(_publicarPerfil);
    notifyListeners();
  }

  /// Sube el perfil público si ha cambiado algo de lo que se comparte.
  void _publicarPerfil() {
    final u = _usuario;
    final amigos = _amigos;
    if (u == null || amigos == null || !_perfil.cargado) return;
    final p = _perfil.perfil;
    final publico = UsuarioPublico(uid: u.uid, nombre: nombrePublico, club: p.club, handicap: p.handicap, buscable: _buscable);
    final firma = '${u.uid}|${publico.nombre}|${publico.club}|${publico.handicap}|${publico.buscable}';
    if (firma == _firmaPublicada) return;
    _firmaPublicada = firma;
    amigos.guardarPerfil(publico);
  }

  Future<void> setBuscable(bool v) async {
    _buscable = v;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kBuscable, v);
    _publicarPerfil();
  }

  Future<void> _accion(Future<void> Function(AuthRepository a) f) async {
    final a = _auth;
    if (a == null) throw const ErrorSesion('El servicio no está disponible.');
    _ocupado = true;
    notifyListeners();
    try {
      await f(a);
    } finally {
      _ocupado = false;
      notifyListeners();
    }
  }

  Future<void> entrarConGoogle() => _accion((a) => a.entrarConGoogle());
  Future<void> entrarConEmail(String email, String pass) => _accion((a) => a.entrarConEmail(email, pass));
  Future<void> registrarConEmail(String email, String pass) => _accion((a) => a.registrarConEmail(email, pass));
  Future<void> recuperarContrasena(String email) => _accion((a) => a.recuperarContrasena(email));
  Future<void> salir() => _accion((a) => a.salir());

  /// Borra el perfil público y la cuenta. Los datos locales del móvil se conservan.
  Future<void> borrarCuenta() => _accion((a) async {
        final u = _usuario;
        if (u != null) await _amigos?.borrarPerfil(u.uid);
        await a.borrarCuenta();
      });

  @override
  void dispose() {
    _sub?.cancel();
    _perfil.removeListener(_publicarPerfil);
    super.dispose();
  }
}
