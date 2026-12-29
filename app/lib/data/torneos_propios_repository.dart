import '../models/social.dart';
import '../models/torneo_propio.dart';

/// Torneos creados por usuarios, sus jugadores (con la tarjeta) e invitaciones.
abstract class TorneosPropiosRepository {
  /// Torneos en los que soy organizador o jugador.
  Stream<List<TorneoPropio>> mios(String uid);

  Stream<TorneoPropio?> torneo(String id);

  Stream<List<JugadorTorneo>> jugadores(String torneoId);

  /// Crea el torneo con un código único y, si [jugador] no es null, inscribe al organizador.
  Future<TorneoPropio> crear(TorneoPropio borrador, {JugadorTorneo? jugador});

  /// Id del torneo con ese código, o `null`.
  Future<String?> buscarPorCodigo(String codigo);

  Future<TorneoPropio?> leer(String id);

  Future<void> unirse(String torneoId, JugadorTorneo jugador);

  Future<void> abandonar(String torneoId, String uid);

  Future<void> guardarJugador(String torneoId, JugadorTorneo jugador);

  Future<void> guardarGolpes(String torneoId, String uid, List<int?> golpes);

  Future<void> cambiarEstado(String torneoId, EstadoTorneo estado);

  Future<void> eliminar(TorneoPropio torneo);

  // ----- invitaciones -----
  Stream<List<Invitacion>> invitacionesPara(String uid);

  Future<void> invitar(Invitacion invitacion);

  Future<void> responderInvitacion(String id, {required bool aceptar});
}
