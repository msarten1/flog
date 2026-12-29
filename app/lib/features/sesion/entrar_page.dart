import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../state/sesion_state.dart';
import '../jugar/comunes_jugar.dart';

/// Entrar con Google o con email. Solo hace falta para Jugar y Amigos.
class EntrarPage extends StatefulWidget {
  const EntrarPage({super.key});

  @override
  State<EntrarPage> createState() => _EntrarPageState();
}

class _EntrarPageState extends State<EntrarPage> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _registro = false;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  void _salirSiConectado() {
    if (!mounted || !context.read<SesionState>().conectado) return;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/jugar');
    }
  }

  Future<void> _hacer(Future<void> Function(SesionState s) f) async {
    try {
      await f(context.read<SesionState>());
      _salirSiConectado();
    } catch (e) {
      if (mounted) mostrarError(context, e);
    }
  }

  Future<void> _conEmail() {
    final email = _email.text.trim();
    final pass = _pass.text;
    if (email.isEmpty || pass.isEmpty) {
      avisar(context, 'Escribe tu email y tu contraseña.');
      return Future.value();
    }
    return _hacer((s) => _registro ? s.registrarConEmail(email, pass) : s.entrarConEmail(email, pass));
  }

  Future<void> _recuperar() async {
    final email = _email.text.trim();
    if (email.isEmpty) return avisar(context, 'Escribe tu email y pulsa otra vez.');
    try {
      await context.read<SesionState>().recuperarContrasena(email);
      if (mounted) avisar(context, 'Te hemos enviado un correo para cambiar la contraseña.');
    } catch (e) {
      if (mounted) mostrarError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SesionState>();
    final text = Theme.of(context).textTheme;
    final tokens = context.flog;
    return Scaffold(
      appBar: AppBar(title: const Text('Entrar')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
        children: [
          Text('Juega con tus amigos', style: text.headlineSmall),
          const SizedBox(height: 6),
          Text(
            'Con una cuenta puedes crear torneos, unirte a los de otros y apuntar tu tarjeta.',
            style: text.bodyMedium?.copyWith(color: tokens.textoSuave),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: s.ocupado ? null : () => _hacer((s) => s.entrarConGoogle()),
            icon: const Icon(Icons.account_circle_outlined),
            label: const Text('Continuar con Google'),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              const Expanded(child: Divider()),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text('o con tu email', style: text.labelMedium?.copyWith(color: tokens.textoSuave)),
              ),
              const Expanded(child: Divider()),
            ],
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _email,
            decoration: const InputDecoration(labelText: 'Email'),
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _pass,
            decoration: InputDecoration(labelText: _registro ? 'Contraseña nueva (mín. 6)' : 'Contraseña'),
            obscureText: true,
            autofillHints: [_registro ? AutofillHints.newPassword : AutofillHints.password],
            onSubmitted: (_) => _conEmail(),
          ),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: s.ocupado ? null : _conEmail,
            child: s.ocupado
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(_registro ? 'Crear cuenta' : 'Entrar'),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton(
                onPressed: () => setState(() => _registro = !_registro),
                child: Text(_registro ? 'Ya tengo cuenta' : 'Crear una cuenta'),
              ),
              if (!_registro) TextButton(onPressed: _recuperar, child: const Text('He olvidado la contraseña')),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'Tus amigos y compañeros de torneo verán tu nombre, club y hándicap. '
            'Tu licencia y tu email no se comparten.',
            style: text.labelMedium?.copyWith(color: tokens.textoSuave, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}
