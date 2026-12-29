import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/dates.dart';
import '../../core/theme.dart';
import '../../models/social.dart';
import '../../models/torneo_propio.dart';
import '../../state/torneos_propios_state.dart';
import '../../widgets/comunes.dart';
import 'comunes_jugar.dart';

/// Pestaña "Jugar": mis torneos propios, invitaciones, crear y unirse.
class JugarPage extends StatelessWidget {
  const JugarPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Jugar'),
        actions: [
          IconButton(tooltip: 'Amigos', icon: const Icon(Icons.group_outlined), onPressed: () => context.push('/amigos')),
        ],
      ),
      body: const RequiereSesion(child: _Contenido()),
    );
  }
}

class _Contenido extends StatelessWidget {
  const _Contenido();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<TorneosPropiosState>();
    final text = Theme.of(context).textTheme;
    final proximos = s.proximos;
    final jugados = s.jugados;
    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => context.push('/jugar/nuevo'),
                  icon: const Icon(Icons.add),
                  label: const Text('Crear torneo'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => mostrarUnirseConCodigo(context),
                  icon: const Icon(Icons.pin_outlined),
                  label: const Text('Con código'),
                ),
              ),
            ],
          ),
        ),
        if (s.invitaciones.isNotEmpty) ...[
          const TituloSeccion('Invitaciones'),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(children: [for (final i in s.invitaciones) _FilaInvitacion(invitacion: i)]),
          ),
        ],
        if (!s.cargado)
          const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator()))
        else if (proximos.isEmpty && jugados.isEmpty)
          const EstadoVacio(
            titulo: 'Aún no tienes torneos',
            texto: 'Crea uno e invita a tus amigos, o únete con el código que te hayan pasado.',
            icono: Icons.emoji_events_outlined,
          )
        else ...[
          if (proximos.isNotEmpty) ...[
            const TituloSeccion('Próximos'),
            _Lista(torneos: proximos),
          ],
          if (jugados.isNotEmpty) ...[
            TituloSeccion('Jugados', derecha: Text('${jugados.length}', style: text.titleMedium?.copyWith(color: context.flog.textoSuave))),
            _Lista(torneos: jugados),
          ],
        ],
      ],
    );
  }
}

class _Lista extends StatelessWidget {
  const _Lista({required this.torneos});
  final List<TorneoPropio> torneos;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: [
            for (var i = 0; i < torneos.length; i++) ...[
              FilaTorneoPropio(torneo: torneos[i]),
              if (i < torneos.length - 1) const Divider(indent: 86),
            ],
          ],
        ),
      );
}

class _FilaInvitacion extends StatefulWidget {
  const _FilaInvitacion({required this.invitacion});
  final Invitacion invitacion;

  @override
  State<_FilaInvitacion> createState() => _FilaInvitacionState();
}

class _FilaInvitacionState extends State<_FilaInvitacion> {
  bool _ocupado = false;

  Future<void> _aceptar() async {
    final s = context.read<TorneosPropiosState>();
    setState(() => _ocupado = true);
    try {
      final t = await s.leer(widget.invitacion.torneoId);
      if (!mounted) return;
      if (t == null) {
        await s.rechazar(widget.invitacion);
        if (mounted) avisar(context, 'Ese torneo ya no existe.');
        return;
      }
      if (await mostrarUnirse(context, t) && mounted) context.push('/partida/${t.id}');
    } catch (e) {
      if (mounted) mostrarError(context, e);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _rechazar() async {
    try {
      await context.read<TorneosPropiosState>().rechazar(widget.invitacion);
    } catch (e) {
      if (mounted) mostrarError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final i = widget.invitacion;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Row(
        children: [
          const Icon(Icons.mail_outline, color: FlogColors.verde700),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(i.nombreTorneo, style: text.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(
                  '${i.deNombre} · ${i.fecha.isEmpty ? '' : Fechas.corta(Fechas.parse(i.fecha))}',
                  style: text.bodyMedium?.copyWith(color: context.flog.textoSuave),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Rechazar',
            onPressed: _ocupado ? null : _rechazar,
            icon: const Icon(Icons.close),
          ),
          FilledButton(
            onPressed: _ocupado ? null : _aceptar,
            style: FilledButton.styleFrom(minimumSize: const Size(0, 40), padding: const EdgeInsets.symmetric(horizontal: 14)),
            child: const Text('Unirme'),
          ),
        ],
      ),
    );
  }
}

/// Pide un código, busca el torneo y abre la hoja para unirse.
Future<void> mostrarUnirseConCodigo(BuildContext context) async {
  final t = await showModalBottomSheet<TorneoPropio>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: context.flog.superficie,
    builder: (_) => const _HojaCodigo(),
  );
  if (t == null || !context.mounted) return;
  final s = context.read<TorneosPropiosState>();
  if (t.miembros.contains(s.uid)) {
    context.push('/partida/${t.id}');
    return;
  }
  if (await mostrarUnirse(context, t) && context.mounted) context.push('/partida/${t.id}');
}

class _HojaCodigo extends StatefulWidget {
  const _HojaCodigo();

  @override
  State<_HojaCodigo> createState() => _HojaCodigoState();
}

class _HojaCodigoState extends State<_HojaCodigo> {
  final _codigo = TextEditingController();
  bool _buscando = false;

  @override
  void dispose() {
    _codigo.dispose();
    super.dispose();
  }

  Future<void> _buscar() async {
    if (_codigo.text.trim().length != 6) return avisar(context, 'El código tiene 6 caracteres.');
    setState(() => _buscando = true);
    try {
      final t = await context.read<TorneosPropiosState>().buscarPorCodigo(_codigo.text);
      if (mounted) Navigator.of(context).pop(t);
    } catch (e) {
      if (mounted) mostrarError(context, e);
    } finally {
      if (mounted) setState(() => _buscando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Unirme con código', style: text.titleLarge),
          const SizedBox(height: 14),
          TextField(
            controller: _codigo,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            maxLength: 6,
            textAlign: TextAlign.center,
            style: text.headlineMedium?.copyWith(letterSpacing: 8),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
              TextInputFormatter.withFunction((_, v) => v.copyWith(text: v.text.toUpperCase())),
            ],
            decoration: const InputDecoration(hintText: 'ABC234', counterText: ''),
            onSubmitted: (_) => _buscar(),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _buscando ? null : _buscar,
            child: _buscando ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Buscar torneo'),
          ),
        ],
      ),
    );
  }
}
