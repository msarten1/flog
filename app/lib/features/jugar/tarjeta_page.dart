import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../golf/stableford.dart';
import '../../models/torneo_propio.dart';
import '../../state/torneos_propios_state.dart';
import '../../widgets/comunes.dart';
import 'comunes_jugar.dart';

/// Tarjeta de un jugador, un hoyo por pantalla. Editable por el propio
/// jugador y por el organizador mientras el torneo no esté cerrado.
class TarjetaPage extends StatelessWidget {
  const TarjetaPage({super.key, required this.id, this.jugadorUid});
  final String id;
  final String? jugadorUid;

  @override
  Widget build(BuildContext context) {
    return TorneoEnVivo(
      id: id,
      builder: (context, t, jugadores) {
        final uid = jugadorUid ?? context.read<TorneosPropiosState>().uid;
        final j = jugadores?.where((j) => j.uid == uid).firstOrNull;
        if (j == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Tarjeta')),
            body: jugadores == null
                ? const Center(child: CircularProgressIndicator())
                : const EstadoVacio(titulo: 'Este jugador no está en el torneo', icono: Icons.person_off_outlined),
          );
        }
        return _Tarjeta(torneo: t, jugador: j);
      },
    );
  }
}

class _Tarjeta extends StatefulWidget {
  const _Tarjeta({required this.torneo, required this.jugador});
  final TorneoPropio torneo;
  final JugadorTorneo jugador;

  @override
  State<_Tarjeta> createState() => _TarjetaState();
}

class _TarjetaState extends State<_Tarjeta> {
  late final PageController _pagina;
  late int _hoyo;

  @override
  void initState() {
    super.initState();
    final n = widget.torneo.campo.numHoyos;
    final primero = List.generate(n, widget.jugador.golpesEn).indexWhere((g) => g == null);
    _hoyo = primero < 0 ? 0 : primero;
    _pagina = PageController(initialPage: _hoyo);
  }

  @override
  void dispose() {
    _pagina.dispose();
    super.dispose();
  }

  void _ir(int i) => _pagina.animateToPage(i, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);

  Future<void> _apuntar(int i, int? golpes) async {
    final anterior = widget.jugador.golpesEn(i);
    HapticFeedback.selectionClick();
    try {
      await context.read<TorneosPropiosState>().apuntar(widget.torneo, widget.jugador, i, golpes);
    } catch (e) {
      if (mounted) mostrarError(context, e);
      return;
    }
    // Al apuntar un hoyo nuevo se pasa al siguiente; al corregir, no.
    if (anterior == null && golpes != null && i < widget.torneo.campo.numHoyos - 1) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (mounted && _hoyo == i) _ir(i + 1);
    }
  }

  Future<void> _editarJugador() async {
    final t = widget.torneo;
    final j = widget.jugador;
    var sel = SeleccionJuego(barraId: j.barraId, categoria: j.categoria, handicapTexto: j.handicapIndex.toStringAsFixed(1));
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: context.flog.superficie,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(c).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(j.nombre, style: Theme.of(c).textTheme.titleLarge),
              const SizedBox(height: 14),
              SelectorJuego(campo: t.campo, porcentaje: t.porcentajeHandicap, valor: sel, onChanged: (s) => set(() => sel = s)),
              const SizedBox(height: 18),
              FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Guardar')),
            ],
          ),
        ),
      ),
    );
    final hi = sel.handicapIndex;
    if (ok != true || hi == null || !mounted) return;
    try {
      await context.read<TorneosPropiosState>().actualizarJugador(
            t,
            j.copyWith(barraId: sel.barraId, categoria: sel.categoria, handicapIndex: hi),
          );
    } catch (e) {
      if (mounted) mostrarError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.torneo;
    final j = widget.jugador;
    final s = context.watch<TorneosPropiosState>();
    final editable = !t.cerrado && (j.uid == s.uid || t.esOrganizador(s.uid));
    final tarjeta = t.tarjeta(j);
    final barra = t.campo.barra(j.barraId);

    return Scaffold(
      appBar: AppBar(
        title: Text(j.uid == s.uid ? 'Mi tarjeta' : j.nombre, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          if (editable) IconButton(tooltip: 'Hándicap y barras', icon: const Icon(Icons.tune), onPressed: _editarJugador),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: FlogColors.verde900,
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            child: Row(
              children: [
                Cifra(valor: '${tarjeta.total}', titulo: 'puntos'),
                const SizedBox(width: 10),
                Cifra(valor: '${tarjeta.jugados}/${tarjeta.numHoyos}', titulo: 'hoyos'),
                const SizedBox(width: 10),
                Cifra(valor: '${j.handicapJuego}', titulo: barra == null ? 'hcp juego' : 'hcp · ${barra.nombre.toLowerCase()}'),
              ],
            ),
          ),
          if (t.cerrado) const Franja(texto: 'Torneo cerrado · la tarjeta ya no se puede cambiar', icono: Icons.lock_outline),
          Expanded(
            child: PageView.builder(
              controller: _pagina,
              itemCount: t.campo.numHoyos,
              onPageChanged: (i) => setState(() => _hoyo = i),
              itemBuilder: (_, i) => _Hoyo(
                indice: i,
                torneo: t,
                jugador: j,
                tarjeta: tarjeta,
                editable: editable,
                onApuntar: (g) => _apuntar(i, g),
              ),
            ),
          ),
          _TiraHoyos(tarjeta: tarjeta, actual: _hoyo, onTap: _ir),
          SizedBox(height: MediaQuery.paddingOf(context).bottom + 8),
        ],
      ),
    );
  }
}

class _Hoyo extends StatelessWidget {
  const _Hoyo({required this.indice, required this.torneo, required this.jugador, required this.tarjeta, required this.editable, required this.onApuntar});
  final int indice;
  final TorneoPropio torneo;
  final JugadorTorneo jugador;
  final TarjetaStableford tarjeta;
  final bool editable;
  final ValueChanged<int?> onApuntar;

  static const _nombres = {-3: 'Albatros', -2: 'Eagle', -1: 'Birdie', 0: 'Par', 1: 'Bogey', 2: 'Doble', 3: 'Triple'};

  @override
  Widget build(BuildContext context) {
    final h = torneo.campo.hoyos[indice];
    final text = Theme.of(context).textTheme;
    final tokens = context.flog;
    final recibidos = tarjeta.recibidos[indice];
    final golpes = jugador.golpesEn(indice);
    final puntos = tarjeta.puntos[indice];
    final metros = torneo.campo.barra(jugador.barraId)?.metros;
    final m = metros != null && indice < metros.length ? metros[indice] : null;
    final recibe = switch (recibidos) {
      0 => 'Sin golpes',
      1 => 'Recibes 1 golpe',
      -1 => 'Das 1 golpe',
      > 1 => 'Recibes $recibidos golpes',
      _ => 'Das ${-recibidos} golpes',
    };
    final rapidos = [for (var d = -1; d <= 3; d++) h.par + d].where((v) => v >= 1).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text('Hoyo ${h.n}', style: text.displayMedium),
            const Spacer(),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('Par ${h.par}', style: text.titleLarge),
                Text(['Hcp ${h.si}', if (m != null) '$m m'].join(' · '), style: text.bodyMedium?.copyWith(color: tokens.textoSuave)),
              ],
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (var k = 0; k < recibidos.abs(); k++)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Icon(Icons.circle, size: 10, color: recibidos > 0 ? FlogColors.limaOscuro : FlogColors.aviso),
              ),
            if (recibidos != 0) const SizedBox(width: 4),
            Text(recibe, style: text.labelMedium?.copyWith(color: tokens.textoSuave)),
          ],
        ),
        const SizedBox(height: 22),
        Center(
          child: Column(
            children: [
              Text(
                golpes == null ? '–' : (golpes == bolaLevantada ? 'X' : '$golpes'),
                style: text.displayLarge?.copyWith(fontSize: 84, color: golpes == null ? tokens.linea : null),
              ),
              Text(
                puntos == null ? 'Sin apuntar' : (puntos == 1 ? '1 punto' : '$puntos puntos'),
                style: text.titleMedium?.copyWith(color: puntos == null ? tokens.textoSuave : FlogColors.verde700),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        if (editable) ...[
          Row(
            children: [
              for (final v in rapidos)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: _BotonGolpes(
                      valor: v,
                      etiqueta: _nombres[v - h.par] ?? '',
                      seleccionado: golpes == v,
                      onTap: () => onApuntar(v),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => onApuntar(((golpes == null || golpes == bolaLevantada ? h.par : golpes) - 1).clamp(1, 20)),
                  child: const Icon(Icons.remove),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => onApuntar(((golpes == null || golpes == bolaLevantada ? h.par : golpes) + 1).clamp(1, 20)),
                  child: const Icon(Icons.add),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: OutlinedButton(
                  onPressed: () => onApuntar(golpes == bolaLevantada ? null : bolaLevantada),
                  child: Text(golpes == bolaLevantada ? 'Quitar X' : 'Levantada'),
                ),
              ),
            ],
          ),
          if (golpes != null)
            Center(
              child: TextButton.icon(onPressed: () => onApuntar(null), icon: const Icon(Icons.backspace_outlined, size: 18), label: const Text('Borrar')),
            ),
          const SizedBox(height: 6),
          Text(
            'Desde ${golpesParaCeroPuntos(par: h.par, recibidos: recibidos)} golpes no sumas puntos: puedes levantar la bola.',
            style: text.labelMedium?.copyWith(color: tokens.textoSuave, fontWeight: FontWeight.w500),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }
}

class _BotonGolpes extends StatelessWidget {
  const _BotonGolpes({required this.valor, required this.etiqueta, required this.seleccionado, required this.onTap});
  final int valor;
  final String etiqueta;
  final bool seleccionado;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final fg = seleccionado ? FlogColors.verde900 : context.flog.texto;
    return Material(
      color: seleccionado ? FlogColors.lima : context.flog.superficie,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: seleccionado ? FlogColors.limaOscuro : context.flog.linea),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            children: [
              Text('$valor', style: text.headlineSmall?.copyWith(color: fg)),
              Text(etiqueta, style: text.labelSmall?.copyWith(color: fg.withValues(alpha: 0.75)), maxLines: 1, overflow: TextOverflow.fade, softWrap: false),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tira inferior con todos los hoyos y sus puntos.
class _TiraHoyos extends StatefulWidget {
  const _TiraHoyos({required this.tarjeta, required this.actual, required this.onTap});
  final TarjetaStableford tarjeta;
  final int actual;
  final ValueChanged<int> onTap;

  @override
  State<_TiraHoyos> createState() => _TiraHoyosState();
}

class _TiraHoyosState extends State<_TiraHoyos> {
  final _scroll = ScrollController();
  static const _ancho = 46.0;

  @override
  void didUpdateWidget(_TiraHoyos old) {
    super.didUpdateWidget(old);
    if (old.actual != widget.actual && _scroll.hasClients) {
      final destino = (widget.actual * _ancho - _scroll.position.viewportDimension / 2 + _ancho / 2)
          .clamp(0.0, _scroll.position.maxScrollExtent);
      _scroll.animateTo(destino, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Color _color(int? p) => switch (p) {
        null => Colors.transparent,
        0 => FlogColors.aviso.withValues(alpha: 0.18),
        1 => FlogColors.lima.withValues(alpha: 0.35),
        2 => FlogColors.lima,
        _ => FlogColors.dorado,
      };

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final tokens = context.flog;
    return SizedBox(
      height: 64,
      child: ListView.builder(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: widget.tarjeta.numHoyos,
        itemExtent: _ancho,
        itemBuilder: (_, i) {
          final p = widget.tarjeta.puntos[i];
          final actual = i == widget.actual;
          return GestureDetector(
            onTap: () => widget.onTap(i),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
              decoration: BoxDecoration(
                color: _color(p),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: actual ? FlogColors.verde700 : tokens.linea, width: actual ? 2 : 1),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('${i + 1}', style: text.labelSmall?.copyWith(color: tokens.textoSuave)),
                  Text(p == null ? '·' : '$p', style: text.titleMedium?.copyWith(color: p != null && p >= 2 ? FlogColors.verde900 : null)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
