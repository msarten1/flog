import '../models/social.dart';

/// Perfiles públicos y amistades.
abstract class AmigosRepository {
  Future<void> guardarPerfil(UsuarioPublico perfil);

  Future<UsuarioPublico?> perfil(String uid);

  Future<List<UsuarioPublico>> perfiles(List<String> uids);

  /// Perfiles buscables cuyo nombre empieza por [texto] (sin acentos ni mayúsculas).
  Future<List<UsuarioPublico>> buscar(String texto);

  Stream<List<Amistad>> amistades(String uid);

  Future<void> solicitar(String yo, String otro);

  Future<void> aceptar(Amistad amistad);

  Future<void> eliminar(Amistad amistad);

  /// Borra el perfil público (al borrar la cuenta).
  Future<void> borrarPerfil(String uid);
}
