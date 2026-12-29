import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/dates.dart';
import '../../core/theme.dart';
import '../../golf/clasificacion.dart';
import '../../models/torneo_propio.dart';
import '../../state/amigos_state.dart';
import '../../state/torneos_propios_state.dart';
import '../../widgets/comunes.dart';
import 'comunes_jugar.dart';

/// Un torneo propio: datos, código, invitar y clasificación en directo.
class PartidaPage extends StatelessWidget {
  const PartidaPage({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    return TorneoEnVivo(id: id, builder: (context, t, jugadores) => _Vista(torneo: t, jugadores: jugadores));
  }
}

class _Vista extends StatelessWidget {
  const _Vista({required this.torneo, required this.jugadores});
  final TorneoPropio torneo;
  final List<JugadorTorneo>? jugadores;

  Future<void> _accion(BuildContext context, String a) async {
    final s = context.read<TorneosPropiosState>();
    final t = torneo;
    try {
      switch (a) {
        case 'empezar':
          await s.cambiarEstado(t, EstadoTorneo.enJuego);
        case 'cerrar':
          if (await _confirmar(context, 'Cerrar el torneo', 'Nadie podrá apuntar más golpes. Puedes reabrirlo después.')) {
            await s.cambiarEstado(t, EstadoTorneo.cerrado);
          }
        case 'reabrir':
          await s.cambiarEstado(t, EstadoTorneo.enJuego);
        case 'eliminar':
          if (await _confirmar(context, 'Eliminar el torneo', 'Se borran el torneo y todas las tarjetas.')) {
            await s.eliminar(t);
            if (context.mounted) context.pop();
          }
        case 'abandonar':
          if (await _confirmar(context, 'Salir del torneo', 'Se borrará tu tarjeta de este torneo.')) {
            await s.abandonar(t);
            if (context.mounted) context.pop();
          }
      }
    } catch (e) {
      if (context.mounted) mostrarError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<TorneosPropiosState>();
    final t = torneo;
    final uid = s.uid;
    final org = t.esOrganizador(uid);
    final yo = jugadores?.where((j) => j.uid == uid).firstOrNull;
    final esMiembro = t.miembros.contains(uid);
    final text = Theme.of(context).textTheme;
    final filas = jugadores == null ? null : t.clasificacion(jugadores!);

    return Scaffold(
      appBar: AppBar(
        title: Text(t.nombre, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(tooltip: 'Compartir código', icon: const Icon(Icons.ios_share), onPressed: () => compartirTorneo(t)),
          PopupMenuButton<String>(
            onSelected: (a) => _accion(context, a),
            itemBuilder: (_) => [
              if (org && t.estado == EstadoTorneo.abierto) const PopupMenuItem(value: 'empezar', child: Text('Empezar el torneo')),
              if (org && !t.cerrado) const PopupMenuItem(value: 'cerrar', child: Text('Cerrar el torneo')),
              if (org && t.cerrado) const PopupMenuItem(value: 'reabrir', child: Text('Reabrir')),
              if (org) const PopupMenuItem(value: 'eliminar', child: Text('Eliminar')),
              if (!org && esMiembro && !t.cerrado) const PopupMenuItem(value: 'abandonar', child: Text('Salir del torneo')),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 0), child: _Cabecera(torneo: t)),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Row(
              children: [
                if (yo != null && !t.cerrado)
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => context.push('/partida/${t.id}/tarjeta'),
                      icon: const Icon(Icons.edit_note),
                      label: const Text('Mi tarjeta'),
                    ),
                  )
                else if (yo == null && !t.cerrado)
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => mostrarUnirse(context, t),
                      icon: const Icon(Icons.person_add_alt),
                      label: Text(esMiembro ? 'Jugar yo también' : 'Unirme'),
                    ),
                  ),
                if (esMiembro && !t.cerrado) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _invitar(context, t),
                      icon: const Icon(Icons.group_add_outlined),
                      label: const Text('Invitar'),
                    ),
                  ),
                ],
              ],
            ),
          ),
          TituloSeccion(
            t.cerrado ? 'Clasificación final' : 'Clasificación',
            derecha: Text('Stableford neto', style: text.labelMedium?.copyWith(color: context.flog.textoSuave)),
          ),
          if (filas == null)
            const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
          else if (filas.isEmpty)
            const EstadoVacio(titulo: 'Aún no hay jugadores', texto: 'Comparte el código o invita a tus amigos.', icono: Icons.group_outlined)
          else
            Card(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  for (var i = 0; i < filas.length; i++) ...[
                    _FilaClasificacion(
                      fila: filas[i],
                      jugador: jugadores!.firstWhere((j) => j.uid == filas[i].entrada.id),
                      numHoyos: t.campo.numHoyos,
                      soyYo: filas[i].entrada.id == uid,
                      onTap: () => context.push('/partida/${t.id}/tarjeta?j=${filas[i].entrada.id}'),
                    ),
                    if (i < filas.length - 1) const Divider(indent: 64),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

Future<bool> _confirmar(BuildContext context, String titulo, String texto) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(titulo),
      content: Text(texto),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Aceptar')),
      ],
    ),
  );
  return r ?? false;
}

class _Cabecera extends StatelessWidget {
  const _Cabecera({required this.torneo});
  final TorneoPropio torneo;

  @override
  Widget build(BuildContext context) {
    final t = torneo;
    final text = Theme.of(context).textTheme;
    final blanco70 = Colors.white.withValues(alpha: 0.75);
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF17573F), FlogColors.verde900]),
      ),
      child: Row(
        children: [
          CajaFecha(fecha: t.dia, claro: true),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.campo.nombre, style: text.titleMedium?.copyWith(color: Colors.white), maxLines: 2, overflow: TextOverflow.ellipsis),
                Text('${t.campo.numHoyos} hoyos · par ${t.campo.par} · ${t.porcentajeHandicap.round()} %', style: text.labelMedium?.copyWith(color: blanco70)),
                const SizedBox(height: 8),
                Etiqueta(t.estado.nombre, color: FlogColors.verde900, fondo: t.cerrado ? Colors.white70 : FlogColors.lima),
              ],
            ),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              Clipboard.setData(ClipboardData(text: t.codigo));
              avisar(context, 'Código copiado');
            },
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Column(
                children: [
                  Text('CÓDIGO', style: text.labelSmall?.copyWith(color: FlogColors.lima, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
                  Text(t.codigo, style: text.titleLarge?.copyWith(color: Colors.white, letterSpacing: 2)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilaClasificacion extends StatelessWidget {
  const _FilaClasificacion({required this.fila, required this.jugador, required this.numHoyos, required this.soyYo, required this.onTap});
  final FilaClasificacion fila;
  final JugadorTorneo jugador;
  final int numHoyos;
  final bool soyYo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final tokens = context.flog;
    final jugados = fila.jugados;
    final progreso = jugados == 0 ? 'Sin empezar' : (jugados == numHoyos ? 'Terminado' : 'Hoyo $jugados de $numHoyos');
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Row(
          children: [
            SizedBox(
              width: 36,
              child: Text(
                fila.empatado ? '${fila.posicion}=' : '${fila.posicion}',
                style: text.titleLarge?.copyWith(color: fila.posicion <= 3 ? FlogColors.dorado : tokens.textoSuave),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    soyYo ? '${jugador.nombre} (tú)' : jugador.nombre,
                    style: text.titleMedium?.copyWith(fontWeight: soyYo ? FontWeight.w700 : null),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text('HJ ${jugador.handicapJuego} · $progreso', style: text.bodyMedium?.copyWith(color: tokens.textoSuave)),
                ],
              ),
            ),
            Column(
              children: [
                Text('${fila.puntos}', style: text.headlineSmall?.copyWith(color: FlogColors.verde700)),
                Text('puntos', style: text.labelSmall?.copyWith(color: tokens.textoSuave)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Lista de amigos para invitar al torneo.
Future<void> _invitar(BuildContext context, TorneoPropio t) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: context.flog.superficie,
    builder: (_) => _HojaInvitar(torneo: t),
  );
}

class _HojaInvitar extends StatefulWidget {
  const _HojaInvitar({required this.torneo});
  final TorneoPropio torneo;

  @override
  State<_HojaInvitar> createState() => _HojaInvitarState();
}

class _HojaInvitarState extends State<_HojaInvitar> {
  final _enviadas = <String>{};

  @override
  Widget build(BuildContext context) {
    final amigos = context.watch<AmigosState>().amigos.where((a) => !widget.torneo.miembros.contains(a.uid)).toList();
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Invitar', style: text.titleLarge),
            const SizedBox(height: 8),
            if (amigos.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text('No tienes amigos por invitar. Añádelos desde Amigos o comparte el código.', style: text.bodyMedium),
              )
            else
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.5),
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final a in amigos)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(backgroundColor: FlogColors.lima, child: Text(a.iniciales, style: const TextStyle(color: FlogColors.verde900))),
                        title: Text(a.nombre),
                        subtitle: a.handicap == null ? null : Text('hcp ${a.handicap!.toStringAsFixed(1)}'),
                        trailing: _enviadas.contains(a.uid)
                            ? const Icon(Icons.check, color: FlogColors.verde500)
                            : TextButton(
                                onPressed: () async {
                                  try {
                                    await context.read<TorneosPropiosState>().invitar(widget.torneo, a);
                                    setState(() => _enviadas.add(a.uid));
                                  } catch (e) {
                                    if (context.mounted) mostrarError(context, e);
                                  }
                                },
                                child: const Text('Invitar'),
                              ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      context.push('/amigos');
                    },
                    icon: const Icon(Icons.person_search_outlined),
                    label: const Text('Amigos'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => compartirTorneo(widget.torneo),
                    icon: const Icon(Icons.ios_share),
                    label: const Text('Compartir'),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '${Fechas.larga(widget.torneo.dia)} · código ${widget.torneo.codigo}',
                style: text.labelMedium?.copyWith(color: context.flog.textoSuave),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
