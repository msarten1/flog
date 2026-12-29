import '../models/campo.dart';

/// Catálogo compartido de campos.
abstract class CamposRepository {
  /// Todos los campos, ordenados por nombre (el catálogo es pequeño).
  Future<List<Campo>> todos();

  Future<Campo?> porId(String id);

  /// Crea el campo y devuelve su id.
  Future<String> crear(Campo campo);

  /// Solo su creador puede actualizarlo.
  Future<void> actualizar(Campo campo);
}
