import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../models/campo.dart';
import '../../models/social.dart';
import '../../models/torneo_propio.dart';
import '../amigos_repository.dart';
import '../campos_repository.dart';
import '../errores.dart';
import '../torneos_propios_repository.dart';

/// Escrituras que necesitan confirmación del servidor (crear, unirse…):
/// sin conexión, Firestore no las confirma nunca, así que se corta a los 20 s.
Future<T> _servidor<T>(Future<T> f) async {
  try {
    return await f.timeout(const Duration(seconds: 20));
  } on TimeoutException {
    throw const ErrorDatos('Sin conexión. Inténtalo cuando tengas cobertura.');
  } on FirebaseException catch (e) {
    if (e.code == 'permission-denied') throw const ErrorDatos('No tienes permiso para hacer esto.');
    if (e.code == 'unavailable') throw const ErrorDatos('Sin conexión. Inténtalo cuando tengas cobertura.');
    throw ErrorDatos('Error del servidor (${e.code}).');
  }
}

Map<String, dynamic> _datos(DocumentSnapshot<Map<String, dynamic>> d) => d.data() ?? const {};

// ---------------------------------------------------------------- campos

class FirestoreCamposRepository implements CamposRepository {
  FirestoreCamposRepository([FirebaseFirestore? db]) : _db = db ?? FirebaseFirestore.instance;
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _col => _db.collection('campos');

  @override
  Future<List<Campo>> todos() async {
    final q = await _col.orderBy('nombre').limit(500).get();
    return [for (final d in q.docs) Campo.fromJson(d.id, d.data())];
  }

  @override
  Future<Campo?> porId(String id) async {
    final d = await _col.doc(id).get();
    return d.exists ? Campo.fromJson(d.id, _datos(d)) : null;
  }

  @override
  Future<String> crear(Campo campo) async {
    final ref = _col.doc();
    await _servidor(ref.set({...campo.toJson(), 'actualizado': FieldValue.serverTimestamp()}));
    return ref.id;
  }

  @override
  Future<void> actualizar(Campo campo) =>
      _servidor(_col.doc(campo.id).set({...campo.toJson(), 'actualizado': FieldValue.serverTimestamp()}));
}

// ---------------------------------------------------------------- torneos propios

class FirestoreTorneosPropiosRepository implements TorneosPropiosRepository {
  FirestoreTorneosPropiosRepository([FirebaseFirestore? db, Random? random])
      : _db = db ?? FirebaseFirestore.instance,
        _random = random ?? Random.secure();

  final FirebaseFirestore _db;
  final Random _random;

  CollectionReference<Map<String, dynamic>> get _col => _db.collection('torneos_propios');
  CollectionReference<Map<String, dynamic>> _jugadores(String id) => _col.doc(id).collection('jugadores');
  CollectionReference<Map<String, dynamic>> get _codigos => _db.collection('codigos');
  CollectionReference<Map<String, dynamic>> get _invitaciones => _db.collection('invitaciones');

  /// Sin letras ni números que se confunden (0/O, 1/I/L).
  static const _alfabeto = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

  String _codigo() => List.generate(6, (_) => _alfabeto[_random.nextInt(_alfabeto.length)]).join();

  @override
  Stream<List<TorneoPropio>> mios(String uid) => _col.where('miembros', arrayContains: uid).snapshots().map(
        (q) => [for (final d in q.docs) TorneoPropio.fromJson(d.id, d.data())]..sort((a, b) => b.fecha.compareTo(a.fecha)),
      );

  @override
  Stream<TorneoPropio?> torneo(String id) =>
      _col.doc(id).snapshots().map((d) => d.exists ? TorneoPropio.fromJson(d.id, _datos(d)) : null);

  @override
  Stream<List<JugadorTorneo>> jugadores(String torneoId) =>
      _jugadores(torneoId).snapshots().map((q) => [for (final d in q.docs) JugadorTorneo.fromJson(d.id, d.data())]);

  @override
  Future<TorneoPropio?> leer(String id) async {
    final d = await _servidor(_col.doc(id).get());
    return d.exists ? TorneoPropio.fromJson(d.id, _datos(d)) : null;
  }

  @override
  Future<TorneoPropio> crear(TorneoPropio borrador, {JugadorTorneo? jugador}) async {
    // El documento del código no puede existir ya (las reglas solo permiten crearlo):
    // si choca con otro torneo, se prueba con otro código.
    for (var intento = 0; intento < 5; intento++) {
      final codigo = _codigo();
      if ((await _servidor(_codigos.doc(codigo).get())).exists) continue;
      final ref = _col.doc();
      final t = borrador.copyWith(id: ref.id, codigo: codigo, miembros: [borrador.organizador]);
      final b = _db.batch()
        ..set(ref, {...t.toJson(), 'creado': FieldValue.serverTimestamp()})
        ..set(_codigos.doc(codigo), {'torneoId': ref.id});
      if (jugador != null) {
        b.set(_jugadores(ref.id).doc(jugador.uid), {...jugador.toJson(), 'actualizado': FieldValue.serverTimestamp()});
      }
      await _servidor(b.commit());
      return t;
    }
    throw const ErrorDatos('No se ha podido generar un código. Inténtalo de nuevo.');
  }

  @override
  Future<String?> buscarPorCodigo(String codigo) async {
    final c = codigo.trim().toUpperCase();
    if (c.length != 6) return null;
    final d = await _servidor(_codigos.doc(c).get());
    return d.exists ? _datos(d)['torneoId'] as String? : null;
  }

  @override
  Future<void> unirse(String torneoId, JugadorTorneo jugador) => _servidor(
        (_db.batch()
              ..update(_col.doc(torneoId), {'miembros': FieldValue.arrayUnion([jugador.uid])})
              ..set(_jugadores(torneoId).doc(jugador.uid), {...jugador.toJson(), 'actualizado': FieldValue.serverTimestamp()}))
            .commit(),
      );

  @override
  Future<void> abandonar(String torneoId, String uid) => _servidor(
        (_db.batch()
              ..delete(_jugadores(torneoId).doc(uid))
              ..update(_col.doc(torneoId), {'miembros': FieldValue.arrayRemove([uid])}))
            .commit(),
      );

  @override
  Future<void> guardarJugador(String torneoId, JugadorTorneo jugador) => _servidor(
        _jugadores(torneoId).doc(jugador.uid).set({...jugador.toJson(), 'actualizado': FieldValue.serverTimestamp()}),
      );

  /// No espera al servidor: en el campo puede no haber cobertura y Firestore
  /// guarda el cambio en el móvil y lo sube al recuperarla.
  @override
  Future<void> guardarGolpes(String torneoId, String uid, List<int?> golpes) async {
    unawaited(
      _jugadores(torneoId)
          .doc(uid)
          .update({'golpes': golpes, 'actualizado': FieldValue.serverTimestamp()})
          .catchError((Object e) => debugPrint('guardarGolpes: $e')),
    );
  }

  @override
  Future<void> cambiarEstado(String torneoId, EstadoTorneo estado) =>
      _servidor(_col.doc(torneoId).update({'estado': estado.clave}));

  @override
  Future<void> eliminar(TorneoPropio torneo) async {
    final jugadores = await _servidor(_jugadores(torneo.id).get());
    final b = _db.batch();
    for (final d in jugadores.docs) {
      b.delete(d.reference);
    }
    if (torneo.codigo.isNotEmpty) b.delete(_codigos.doc(torneo.codigo));
    b.delete(_col.doc(torneo.id));
    await _servidor(b.commit());
  }

  // ----- invitaciones -----

  @override
  Stream<List<Invitacion>> invitacionesPara(String uid) => _invitaciones
      .where('para', isEqualTo: uid)
      .where('estado', isEqualTo: 'pendiente')
      .snapshots()
      .map((q) => [for (final d in q.docs) Invitacion.fromJson(d.id, d.data())]..sort((a, b) => a.fecha.compareTo(b.fecha)));

  /// Id fijo por torneo y destinatario: invitar dos veces no duplica.
  @override
  Future<void> invitar(Invitacion i) => _servidor(
        _invitaciones.doc('${i.torneoId}_${i.para}').set({...i.toJson(), 'creado': FieldValue.serverTimestamp()}),
      );

  @override
  Future<void> responderInvitacion(String id, {required bool aceptar}) =>
      _servidor(_invitaciones.doc(id).update({'estado': aceptar ? 'aceptada' : 'rechazada'}));
}

// ---------------------------------------------------------------- amigos

class FirestoreAmigosRepository implements AmigosRepository {
  FirestoreAmigosRepository([FirebaseFirestore? db]) : _db = db ?? FirebaseFirestore.instance;
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _usuarios => _db.collection('usuarios');
  CollectionReference<Map<String, dynamic>> get _amistades => _db.collection('amistades');

  @override
  Future<void> guardarPerfil(UsuarioPublico p) async {
    // Como los golpes: se guarda en el móvil y se sube cuando haya red.
    unawaited(
      _usuarios
          .doc(p.uid)
          .set({...p.toJson(), 'actualizado': FieldValue.serverTimestamp()}, SetOptions(merge: true))
          .catchError((Object e) => debugPrint('guardarPerfil: $e')),
    );
  }

  @override
  Future<UsuarioPublico?> perfil(String uid) async {
    final d = await _usuarios.doc(uid).get();
    return d.exists ? UsuarioPublico.fromJson(d.id, _datos(d)) : null;
  }

  @override
  Future<List<UsuarioPublico>> perfiles(List<String> uids) async {
    final unicos = uids.toSet().toList();
    final out = <UsuarioPublico>[];
    for (var i = 0; i < unicos.length; i += 30) {
      final trozo = unicos.sublist(i, min(i + 30, unicos.length));
      final q = await _usuarios.where(FieldPath.documentId, whereIn: trozo).get();
      out.addAll([for (final d in q.docs) UsuarioPublico.fromJson(d.id, d.data())]);
    }
    return out;
  }

  @override
  Future<List<UsuarioPublico>> buscar(String texto) async {
    final n = normalizar(texto);
    if (n.length < 2) return const [];
    final q = await _servidor(
      _usuarios
          .where('buscable', isEqualTo: true)
          .orderBy('nombreBusqueda')
          .startAt([n])
          .endAt(['$n'])
          .limit(20)
          .get(),
    );
    return [for (final d in q.docs) UsuarioPublico.fromJson(d.id, d.data())];
  }

  @override
  Stream<List<Amistad>> amistades(String uid) => _amistades
      .where('miembros', arrayContains: uid)
      .snapshots()
      .map((q) => [for (final d in q.docs) Amistad.fromJson(d.data())]);

  @override
  Future<void> solicitar(String yo, String otro) {
    final a = Amistad(miembros: Amistad.ordenar(yo, otro), solicitante: yo, aceptada: false);
    return _servidor(_amistades.doc(a.id).set({...a.toJson(), 'creado': FieldValue.serverTimestamp()}));
  }

  @override
  Future<void> aceptar(Amistad a) => _servidor(_amistades.doc(a.id).update({'estado': 'aceptada'}));

  @override
  Future<void> eliminar(Amistad a) => _servidor(_amistades.doc(a.id).delete());

  @override
  Future<void> borrarPerfil(String uid) => _servidor(_usuarios.doc(uid).delete());
}
