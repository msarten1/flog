import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/dates.dart';
import '../../core/theme.dart';
import '../../models/campo.dart';
import '../../state/perfil_state.dart';
import '../../state/torneos_propios_state.dart';
import 'comunes_jugar.dart';

class NuevoTorneoPage extends StatefulWidget {
  const NuevoTorneoPage({super.key});

  @override
  State<NuevoTorneoPage> createState() => _NuevoTorneoPageState();
}

class _NuevoTorneoPageState extends State<NuevoTorneoPage> {
  final _nombre = TextEditingController();
  DateTime _fecha = Fechas.hoy();
  Campo? _campo;
  double _porcentaje = 95;
  bool _juego = true;
  SeleccionJuego? _sel;
  bool _creando = false;

  static const _porcentajes = [100.0, 95.0, 90.0, 85.0, 75.0];

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  Future<void> _elegirFecha() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _fecha,
      firstDate: Fechas.hoy().subtract(const Duration(days: 7)),
      lastDate: Fechas.hoy().add(const Duration(days: 365)),
    );
    if (d != null) setState(() => _fecha = d);
  }

  Future<void> _elegirCampo() async {
    final c = await context.push<Campo>('/campo/elegir');
    if (c == null || !mounted) return;
    setState(() {
      _campo = c;
      _sel = SeleccionJuego.inicial(c, context.read<PerfilState>().perfil.handicap);
      if (_nombre.text.trim().isEmpty) _nombre.text = 'Torneo en ${c.nombre}';
    });
  }

  Future<void> _crear() async {
    final campo = _campo;
    if (campo == null) return avisar(context, 'Elige el campo.');
    if (_nombre.text.trim().isEmpty) return avisar(context, 'Ponle un nombre al torneo.');
    final sel = _sel;
    if (_juego && (sel == null || sel.handicapIndex == null)) return avisar(context, 'Escribe tu hándicap.');
    setState(() => _creando = true);
    try {
      final t = await context.read<TorneosPropiosState>().crear(
            nombre: _nombre.text,
            fecha: Fechas.iso(_fecha),
            campo: campo,
            porcentaje: _porcentaje,
            juego: _juego ? (barraId: sel!.barraId, categoria: sel.categoria, handicapIndex: sel.handicapIndex!) : null,
          );
      if (mounted) context.pushReplacement('/partida/${t.id}');
    } catch (e) {
      if (mounted) mostrarError(context, e);
    } finally {
      if (mounted) setState(() => _creando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final tokens = context.flog;
    final campo = _campo;
    return Scaffold(
      appBar: AppBar(title: const Text('Nuevo torneo')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.golf_course, color: FlogColors.verde700),
              title: Text(campo?.nombre ?? 'Elegir campo'),
              subtitle: campo == null ? null : Text('${campo.numHoyos} hoyos · par ${campo.par}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: _elegirCampo,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _nombre,
            decoration: const InputDecoration(labelText: 'Nombre del torneo'),
            textCapitalization: TextCapitalization.sentences,
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.event, color: FlogColors.verde700),
              title: Text(Fechas.larga(_fecha)),
              subtitle: Text(Fechas.relativo(_fecha)),
              trailing: const Icon(Icons.edit_calendar_outlined),
              onTap: _elegirFecha,
            ),
          ),
          const SizedBox(height: 20),
          Text('Stableford neto · hándicap al', style: text.labelMedium?.copyWith(color: tokens.textoSuave)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final p in _porcentajes)
                ChoiceChip(
                  label: Text('${p.round()} %'),
                  selected: p == _porcentaje,
                  labelStyle: TextStyle(color: p == _porcentaje ? Colors.white : null),
                  onSelected: (_) => setState(() => _porcentaje = p),
                ),
            ],
          ),
          const SizedBox(height: 16),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Juego yo también'),
            value: _juego,
            onChanged: (v) => setState(() => _juego = v),
          ),
          if (_juego && campo != null && _sel != null) ...[
            const SizedBox(height: 4),
            SelectorJuego(
              key: ValueKey(campo.id),
              campo: campo,
              porcentaje: _porcentaje,
              valor: _sel!,
              onChanged: (s) => setState(() => _sel = s),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _creando ? null : _crear,
            child: _creando ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Crear torneo'),
          ),
          const SizedBox(height: 10),
          Text(
            'Al crearlo tendrás un código para compartir y podrás invitar a tus amigos.',
            style: text.labelMedium?.copyWith(color: tokens.textoSuave, fontWeight: FontWeight.w500),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
