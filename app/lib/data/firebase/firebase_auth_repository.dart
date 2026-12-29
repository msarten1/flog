import 'package:firebase_auth/firebase_auth.dart';

import '../auth_repository.dart';

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository([FirebaseAuth? auth]) : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  static SesionUsuario? _sesion(User? u) =>
      u == null ? null : SesionUsuario(uid: u.uid, nombre: u.displayName, email: u.email);

  @override
  SesionUsuario? get actual => _sesion(_auth.currentUser);

  @override
  Stream<SesionUsuario?> get cambios => _auth.authStateChanges().map(_sesion);

  Future<void> _intentar(Future<void> Function() f) async {
    try {
      await f();
    } on FirebaseAuthException catch (e) {
      throw ErrorSesion(_mensaje(e.code));
    }
  }

  @override
  Future<void> entrarConGoogle() => _intentar(() async {
        final google = GoogleAuthProvider()
          ..addScope('email')
          ..setCustomParameters({'prompt': 'select_account'});
        await _auth.signInWithProvider(google);
      });

  @override
  Future<void> entrarConEmail(String email, String contrasena) =>
      _intentar(() => _auth.signInWithEmailAndPassword(email: email.trim(), password: contrasena));

  @override
  Future<void> registrarConEmail(String email, String contrasena) =>
      _intentar(() => _auth.createUserWithEmailAndPassword(email: email.trim(), password: contrasena));

  @override
  Future<void> recuperarContrasena(String email) =>
      _intentar(() => _auth.sendPasswordResetEmail(email: email.trim()));

  @override
  Future<void> salir() => _auth.signOut();

  @override
  Future<void> borrarCuenta() => _intentar(() async => _auth.currentUser?.delete());

  static String _mensaje(String code) {
    switch (code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return 'Email o contraseña incorrectos.';
      case 'email-already-in-use':
        return 'Ya hay una cuenta con ese email. Prueba a entrar.';
      case 'weak-password':
        return 'La contraseña debe tener al menos 6 caracteres.';
      case 'invalid-email':
        return 'El email no es válido.';
      case 'network-request-failed':
        return 'Sin conexión. Inténtalo de nuevo.';
      case 'too-many-requests':
        return 'Demasiados intentos. Espera un momento.';
      case 'requires-recent-login':
        return 'Por seguridad, sal y vuelve a entrar antes de borrar la cuenta.';
      case 'web-context-canceled':
      case 'canceled':
      case 'popup-closed-by-user':
        return '';
      default:
        return 'No se ha podido iniciar sesión ($code).';
    }
  }
}
