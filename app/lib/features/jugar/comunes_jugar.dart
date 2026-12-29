import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/dates.dart';
import '../../core/theme.dart';
import '../../data/auth_repository.dart';
import '../../data/errores.dart';
import '../../models/campo.dart';
import '../../models/torneo_propio.dart';
import '../../state/perfil_state.dart';
import '../../state/sesion_state.dart';
import '../../state/torneos_propios_state.dart';
import '../../widgets/comunes.dart';

const playStoreFlog = 'https://play.google.com/store/apps/details?id=com.flog.flog';

/// Muestra el mensaje de un error de datos o de sesión.
void mostrarError(BuildContext context, Object e) {
  final m = switch (e) {
    ErrorSesion(:final mensaje) => mensaje,
    ErrorDatos(:final mensaje) => mensaje,
    _ => 'Algo ha fallado. Inténtalo de nuevo.',
  };
  debugPrint('error: $e');
  if (m.isEmpty || !context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
}

void avisar(BuildContext context, String m) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

/// Envuelve una pantalla que necesita cuenta: si no hay sesión, invita a entrar.
class RequiereSesion extends StatelessWidget {
  const RequiereSesion({super.key, required this.child, this.texto});
  final Widget child;
  final String? texto;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SesionState>();
    if (!s.disponible) {
      return const EstadoVacio(
        titulo: 'No disponible',
        texto: 'Esta parte de Flog necesita conexión con el servidor. Vuelve a intentarlo más tarde.',
        icono: Icons.cloud_off_outlined,
      );
    }
    if (!s.conectado) {
      return EstadoVacio(
        titulo: 'Juega con tus amigos',
        texto: texto ?? 'Crea torneos, invita a tus amigos y apuntad la tarjeta desde el móvil con la clasificación en directo.',
        icono: Icons.sports_golf,
        accion: FilledButton(
          onPressed: () => context.push('/entrar'),
          style: FilledButton.styleFrom(minimumSize: const Size(200, 52)),
          child: const Text('Entrar'),
        ),
      );
    }
    return child;
  }
}

/// Punto de color de unas barras.
class PuntoBarra extends StatelessWidget {
  const PuntoBarra(this.color, {super.key, this.tamano = 12});
  final int color;
  final double tamano;

  @override
  Widget build(BuildContext context) => Container(
        width: tamano,
        height: tamano,
        decoration: BoxDecoration(
          color: Color(color),
          shape: BoxShape.circle,
          border: Border.all(color: context.flog.linea),
        ),
      );
}

Color colorEstado(EstadoTorneo e) => switch (e) {
      EstadoTorneo.abierto => FlogColors.verde700,
      EstadoTorneo.enJuego => FlogColors.aviso,
      EstadoTorneo.cerrado => FlogColors.textoSuaveClaro,
    };

class EtiquetaEstado extends StatelessWidget {
  const EtiquetaEstado(this.estado, {super.key});
  final EstadoTorneo estado;
  @override
  Widget build(BuildContext context) {
    final c = colorEstado(estado);
    return Etiqueta(estado.nombre, color: c, fondo: c.withValues(alpha: context.esOscuro ? 0.22 : 0.12));
  }
}

/// Fila de un torneo propio (fecha · nombre · campo · estado).
class FilaTorneoPropio extends StatelessWidget {
  const FilaTorneoPropio({super.key, required this.torneo});
  final TorneoPropio torneo;

  @override
  Widget build(BuildContext context) {
    final t = torneo;
    final text = Theme.of(context).textTheme;
    return InkWell(
      onTap: () => context.push('/partida/${t.id}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(
          children: [
            CajaFecha(fecha: t.dia, tamano: 56),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.nombre, style: text.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text(t.campo.nombre, style: text.bodyMedium?.copyWith(color: context.flog.textoSuave), maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 6),
                  EtiquetaEstado(t.estado),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: context.flog.textoSuave),
          ],
        ),
      ),
    );
  }
}

Future<void> compartirTorneo(TorneoPropio t) => SharePlus.instance.share(ShareParams(
      subject: t.nombre,
      text: 'Juega conmigo "${t.nombre}" el ${Fechas.larga(t.dia)} en ${t.campo.nombre}.\n'
          'Abre Flog → Jugar → Unirme con código: ${t.codigo}\n\n'
          'Descarga Flog: $playStoreFlog',
    ));

/// Hoja para elegir barras, categoría y hándicap al unirse a un torneo.
/// Devuelve true si se ha unido.
Future<bool> mostrarUnirse(BuildContext context, TorneoPropio t) async {
  final r = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: context.flog.superficie,
    builder: (_) => _HojaUnirse(torneo: t),
  );
  return r ?? false;
}

class _HojaUnirse extends StatefulWidget {
  const _HojaUnirse({required this.torneo});
  final TorneoPropio torneo;

  @override
  State<_HojaUnirse> createState() => _HojaUnirseState();
}

class _HojaUnirseState extends State<_HojaUnirse> {
  late SeleccionJuego _sel = SeleccionJuego.inicial(widget.torneo.campo, context.read<PerfilState>().perfil.handicap);
  bool _enviando = false;

  Future<void> _unirse() async {
    final hi = _sel.handicapIndex;
    if (hi == null) return avisar(context, 'Escribe tu hándicap.');
    setState(() => _enviando = true);
    try {
      await context.read<TorneosPropiosState>().unirse(widget.torneo, barraId: _sel.barraId, categoria: _sel.categoria, handicapIndex: hi);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) mostrarError(context, e);
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.torneo;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.nombre, style: text.titleLarge),
          Text('${Fechas.larga(t.dia)} · ${t.campo.nombre}', style: text.bodyMedium?.copyWith(color: context.flog.textoSuave)),
          const SizedBox(height: 16),
          SelectorJuego(campo: t.campo, porcentaje: t.porcentajeHandicap, valor: _sel, onChanged: (s) => setState(() => _sel = s)),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: _enviando ? null : _unirse,
            child: _enviando ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Unirme'),
          ),
        ],
      ),
    );
  }
}

/// Barras, categoría y hándicap elegidos para jugar.
class SeleccionJuego {
  const SeleccionJuego({required this.barraId, required this.categoria, required this.handicapTexto});

  factory SeleccionJuego.inicial(Campo campo, double? handicap) {
    final barra = campo.barras.firstWhere((b) => b.valida(Categoria.caballeros), orElse: () => campo.barras.first);
    return SeleccionJuego(
      barraId: barra.id,
      categoria: barra.valida(Categoria.caballeros) ? Categoria.caballeros : Categoria.damas,
      handicapTexto: handicap?.toStringAsFixed(1) ?? '',
    );
  }

  final String barraId;
  final Categoria categoria;
  final String handicapTexto;

  double? get handicapIndex => double.tryParse(handicapTexto.trim().replaceAll(',', '.'));

  SeleccionJuego copyWith({String? barraId, Categoria? categoria, String? handicapTexto}) => SeleccionJuego(
        barraId: barraId ?? this.barraId,
        categoria: categoria ?? this.categoria,
        handicapTexto: handicapTexto ?? this.handicapTexto,
      );
}

class SelectorJuego extends StatefulWidget {
  const SelectorJuego({super.key, required this.campo, required this.porcentaje, required this.valor, required this.onChanged});
  final Campo campo;
  final double porcentaje;
  final SeleccionJuego valor;
  final ValueChanged<SeleccionJuego> onChanged;

  @override
  State<SelectorJuego> createState() => _SelectorJuegoState();
}

class _SelectorJuegoState extends State<SelectorJuego> {
  late final _hcp = TextEditingController(text: widget.valor.handicapTexto);

  @override
  void dispose() {
    _hcp.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.valor;
    final text = Theme.of(context).textTheme;
    final barras = widget.campo.barras.where((b) => b.valida(v.categoria)).toList();
    final hi = v.handicapIndex;
    final hj = hi == null
        ? null
        : widget.campo.handicapJuego(handicapIndex: hi, barraId: v.barraId, categoria: v.categoria, porcentaje: widget.porcentaje);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SegmentedButton<Categoria>(
          segments: [for (final c in Categoria.values) ButtonSegment(value: c, label: Text(c.nombre))],
          selected: {v.categoria},
          onSelectionChanged: (s) {
            final c = s.first;
            final valida = widget.campo.barra(v.barraId)?.valida(c) ?? false;
            final otra = widget.campo.barras.where((b) => b.valida(c)).firstOrNull;
            widget.onChanged(v.copyWith(categoria: c, barraId: valida ? v.barraId : otra?.id ?? v.barraId));
          },
        ),
        const SizedBox(height: 12),
        Text('Barras', style: text.labelMedium?.copyWith(color: context.flog.textoSuave)),
        const SizedBox(height: 6),
        if (barras.isEmpty)
          Text('Este campo no tiene barras valoradas para ${v.categoria.nombre.toLowerCase()}.', style: text.bodyMedium)
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final b in barras)
                ChoiceChip(
                  avatar: PuntoBarra(b.color),
                  label: Text(b.nombre),
                  selected: b.id == v.barraId,
                  labelStyle: TextStyle(color: b.id == v.barraId ? Colors.white : null),
                  onSelected: (_) => widget.onChanged(v.copyWith(barraId: b.id)),
                ),
            ],
          ),
        const SizedBox(height: 14),
        Row(
          children: [
            SizedBox(
              width: 140,
              child: TextField(
                controller: _hcp,
                decoration: const InputDecoration(labelText: 'Hándicap'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                onChanged: (s) => widget.onChanged(v.copyWith(handicapTexto: s)),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(hj == null ? '—' : '$hj', style: text.headlineSmall?.copyWith(color: FlogColors.verde700)),
                  Text('hándicap de juego (${widget.porcentaje.round()} %)', style: text.labelSmall?.copyWith(color: context.flog.textoSuave)),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Escucha en directo un torneo y sus jugadores (las suscripciones se crean una vez).
/// Se encarga de la sesión, la carga y el "no existe".
class TorneoEnVivo extends StatelessWidget {
  const TorneoEnVivo({super.key, required this.id, required this.builder});
  final String id;
  final Widget Function(BuildContext context, TorneoPropio torneo, List<JugadorTorneo>? jugadores) builder;

  @override
  Widget build(BuildContext context) {
    final sesion = context.watch<SesionState>();
    if (!sesion.disponible || !sesion.conectado) {
      return Scaffold(appBar: AppBar(), body: const RequiereSesion(child: SizedBox.shrink()));
    }
    return _TorneoEnVivo(key: ValueKey('$id|${sesion.uid}'), id: id, builder: builder);
  }
}

class _TorneoEnVivo extends StatefulWidget {
  const _TorneoEnVivo({super.key, required this.id, required this.builder});
  final String id;
  final Widget Function(BuildContext context, TorneoPropio torneo, List<JugadorTorneo>? jugadores) builder;

  @override
  State<_TorneoEnVivo> createState() => _TorneoEnVivoState();
}

class _TorneoEnVivoState extends State<_TorneoEnVivo> {
  late final TorneosPropiosState _s = context.read<TorneosPropiosState>();
  late final Stream<TorneoPropio?> _torneo = _s.torneo(widget.id);
  late final Stream<List<JugadorTorneo>> _jugadores = _s.jugadores(widget.id);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<TorneoPropio?>(
      stream: _torneo,
      initialData: _s.enCache(widget.id),
      builder: (context, snapT) {
        final t = snapT.data;
        if (t == null) {
          return Scaffold(
            appBar: AppBar(),
            body: snapT.hasError
                ? EstadoVacio(titulo: 'No se ha podido abrir', texto: '${snapT.error}', icono: Icons.cloud_off_outlined)
                : snapT.connectionState == ConnectionState.waiting
                    ? const Center(child: CircularProgressIndicator())
                    : const EstadoVacio(titulo: 'Este torneo ya no existe', icono: Icons.event_busy_outlined),
          );
        }
        return StreamBuilder<List<JugadorTorneo>>(
          stream: _jugadores,
          builder: (context, snapJ) => widget.builder(context, t, snapJ.data),
        );
      },
    );
  }
}
