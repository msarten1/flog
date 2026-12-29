import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../models/social.dart';
import '../../state/amigos_state.dart';
import '../../state/sesion_state.dart';
import '../../widgets/comunes.dart';
import '../jugar/comunes_jugar.dart';

/// Amigos: buscar, solicitudes y lista.
class AmigosPage extends StatelessWidget {
  const AmigosPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Amigos')),
      body: const RequiereSesion(
        texto: 'Entra para añadir amigos e invitarlos a tus torneos.',
        child: _Contenido(),
      ),
    );
  }
}

class _Contenido extends StatefulWidget {
  const _Contenido();

  @override
  State<_Contenido> createState() => _ContenidoState();
}

class _ContenidoState extends State<_Contenido> {
  Timer? _espera;
  String _q = '';
  List<UsuarioPublico>? _resultados;
  bool _buscando = false;

  @override
  void dispose() {
    _espera?.cancel();
    super.dispose();
  }

  void _alEscribir(String q) {
    _q = q;
    _espera?.cancel();
    if (q.trim().length < 2) {
      setState(() => _resultados = null);
      return;
    }
    _espera = Timer(const Duration(milliseconds: 400), _buscar);
  }

  Future<void> _buscar() async {
    final q = _q;
    setState(() => _buscando = true);
    try {
      final r = await context.read<AmigosState>().buscar(q);
      if (mounted && q == _q) setState(() => _resultados = r);
    } catch (e) {
      if (mounted) mostrarError(context, e);
    } finally {
      if (mounted) setState(() => _buscando = false);
    }
  }

  Future<void> _hacer(Future<void> Function() f) async {
    try {
      await f();
    } catch (e) {
      if (mounted) mostrarError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = context.watch<AmigosState>();
    final sesion = context.watch<SesionState>();
    final text = Theme.of(context).textTheme;
    final tokens = context.flog;
    final recibidas = a.recibidas;
    final amigos = a.amigos;
    final enviadas = a.enviadas;

    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: TextField(
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.person_search_outlined),
              hintText: 'Buscar por nombre',
              suffixIcon: _buscando ? const Padding(padding: EdgeInsets.all(14), child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))) : null,
            ),
            textCapitalization: TextCapitalization.words,
            onChanged: _alEscribir,
          ),
        ),
        if (_resultados != null) ...[
          const TituloSeccion('Resultados'),
          if (_resultados!.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text('Nadie con ese nombre. Puede que no aparezca en búsquedas: pásale el código de un torneo.', style: text.bodyMedium?.copyWith(color: tokens.textoSuave)),
            )
          else
            Card(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  for (final u in _resultados!)
                    _FilaPersona(
                      persona: u,
                      accion: switch (a.amistadCon(u.uid)) {
                        null => TextButton(onPressed: () => _hacer(() => a.solicitar(u)), child: const Text('Añadir')),
                        final am when am.aceptada => const Etiqueta('Amigo', color: FlogColors.verde700, fondo: Colors.transparent, icono: Icons.check),
                        final am when am.recibidaPor(sesion.uid!) => TextButton(onPressed: () => _hacer(() => a.aceptar(u)), child: const Text('Aceptar')),
                        _ => Etiqueta('Pendiente', color: tokens.textoSuave, fondo: Colors.transparent),
                      },
                    ),
                ],
              ),
            ),
        ],
        if (recibidas.isNotEmpty) ...[
          const TituloSeccion('Solicitudes'),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                for (final u in recibidas)
                  _FilaPersona(
                    persona: u,
                    accion: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(tooltip: 'Rechazar', icon: const Icon(Icons.close), onPressed: () => _hacer(() => a.eliminar(u))),
                        FilledButton(
                          onPressed: () => _hacer(() => a.aceptar(u)),
                          style: FilledButton.styleFrom(minimumSize: const Size(0, 40), padding: const EdgeInsets.symmetric(horizontal: 14)),
                          child: const Text('Aceptar'),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
        TituloSeccion('Tus amigos', derecha: Text('${amigos.length}', style: text.titleMedium?.copyWith(color: tokens.textoSuave))),
        if (amigos.isEmpty)
          const EstadoVacio(
            titulo: 'Aún no tienes amigos en Flog',
            texto: 'Búscalos por su nombre. Cuando acepten, podrás invitarlos a tus torneos.',
            icono: Icons.group_outlined,
          )
        else
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                for (final u in amigos)
                  _FilaPersona(
                    persona: u,
                    accion: PopupMenuButton<String>(
                      onSelected: (_) => _hacer(() => a.eliminar(u)),
                      itemBuilder: (_) => const [PopupMenuItem(value: 'quitar', child: Text('Quitar de amigos'))],
                    ),
                  ),
              ],
            ),
          ),
        if (enviadas.isNotEmpty) ...[
          const TituloSeccion('Enviadas'),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                for (final u in enviadas)
                  _FilaPersona(
                    persona: u,
                    accion: TextButton(onPressed: () => _hacer(() => a.eliminar(u)), child: const Text('Cancelar')),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 20),
          title: const Text('Aparecer en búsquedas'),
          subtitle: Text('Otros pueden encontrarte como «${sesion.nombrePublico}».'),
          value: sesion.buscable,
          onChanged: sesion.setBuscable,
        ),
      ],
    );
  }
}

class _FilaPersona extends StatelessWidget {
  const _FilaPersona({required this.persona, required this.accion});
  final UsuarioPublico persona;
  final Widget accion;

  @override
  Widget build(BuildContext context) {
    final p = persona;
    return ListTile(
      leading: CircleAvatar(backgroundColor: FlogColors.lima, child: Text(p.iniciales, style: const TextStyle(color: FlogColors.verde900))),
      title: Text(p.nombre),
      subtitle: switch ([if (p.club.isNotEmpty) p.club, if (p.handicap != null) 'hcp ${p.handicap!.toStringAsFixed(1)}'].join(' · ')) {
        '' => null,
        final d => Text(d),
      },
      trailing: accion,
    );
  }
}
