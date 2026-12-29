/// Usuario con sesión iniciada.
class SesionUsuario {
  const SesionUsuario({required this.uid, this.nombre, this.email});
  final String uid;
  final String? nombre;
  final String? email;
}

/// Error de inicio de sesión con un mensaje ya preparado para mostrar.
class ErrorSesion implements Exception {
  const ErrorSesion(this.mensaje);
  final String mensaje;
  @override
  String toString() => mensaje;
}

/// Cuentas de usuario. Las pantallas solo conocen esta interfaz.
abstract class AuthRepository {
  SesionUsuario? get actual;
  Stream<SesionUsuario?> get cambios;

  Future<void> entrarConGoogle();
  Future<void> entrarConEmail(String email, String contrasena);
  Future<void> registrarConEmail(String email, String contrasena);
  Future<void> recuperarContrasena(String email);
  Future<void> salir();

  /// Borra la cuenta (requisito de Google Play).
  Future<void> borrarCuenta();
}
