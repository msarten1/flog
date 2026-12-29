/// Error de datos con un mensaje ya preparado para mostrar.
class ErrorDatos implements Exception {
  const ErrorDatos(this.mensaje);
  final String mensaje;
  @override
  String toString() => mensaje;
}
