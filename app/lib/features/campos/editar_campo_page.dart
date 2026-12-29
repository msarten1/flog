import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/config.dart';
import '../../core/theme.dart';
import '../../models/campo.dart';
import '../../state/torneos_propios_state.dart';
import '../../widgets/comunes.dart';
import '../jugar/comunes_jugar.dart';

/// Crear o editar un campo del catálogo compartido. Devuelve el [Campo] guardado.
class EditarCampoPage extends StatefulWidget {
  const EditarCampoPage({super.key, this.inicial});
  final Campo? inicial;

  @override
  State<EditarCampoPage> createState() => _EditarCampoPageState();
}

class _EditarCampoPageState extends State<EditarCampoPage> {
  late Campo _c = widget.inicial ?? Campo.nuevo();
  late final _nombre = TextEditingController(text: _c.nombre);
  late final _club = TextEditingController(text: _c.club);
  bool _guardando = false;

  bool get _nuevo => _c.id.isEmpty;

  @override
  void dispose() {
    _nombre.dispose();
    _club.dispose();
    super.dispose();
  }

  void _numHoyos(int n) {
    if (n == _c.numHoyos) return;
    setState(() {
      _c = _c.copyWith(hoyos: [
        for (var i = 0; i < n; i++) Hoyo(n: i + 1, par: i < _c.hoyos.length ? _c.hoyos[i].par : 4, si: i + 1),
      ]);
    });
  }

  void _hoyo(int i, Hoyo h) => setState(() => _c = _c.copyWith(hoyos: [..._c.hoyos]..[i] = h));

  void _barra(int i, Barra b) => setState(() => _c = _c.copyWith(barras: [..._c.barras]..[i] = b));

  void _anadirBarra() {
    final usados = _c.barras.map((b) => b.nombre).toSet();
    final e = Barra.colores.entries.firstWhere((e) => !usados.contains(e.key), orElse: () => Barra.colores.entries.first);
    var id = normalizar(e.key);
    while (_c.barras.any((b) => b.id == id)) {
      id = '${id}_';
    }
    setState(() => _c = _c.copyWith(barras: [..._c.barras, Barra(id: id, nombre: e.key, color: e.value)]));
  }

  Future<void> _guardar() async {
    final c = _c.copyWith(nombre: _nombre.text.trim(), club: _club.text.trim());
    final errores = c.errores();
    if (errores.isNotEmpty) return avisar(context, errores.first);
    setState(() => _guardando = true);
    try {
      final g = await context.read<TorneosPropiosState>().guardarCampo(c);
      if (mounted) context.pop(g);
    } catch (e) {
      if (mounted) mostrarError(context, e);
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final tokens = context.flog;
    return Scaffold(
      appBar: AppBar(
        title: Text(_nuevo ? 'Nuevo campo' : 'Editar campo'),
        actions: [
          TextButton(
            onPressed: _guardando ? null : _guardar,
            child: const Text('Guardar', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
        children: [
          TextField(controller: _nombre, decoration: const InputDecoration(labelText: 'Nombre del campo'), textCapitalization: TextCapitalization.words),
          const SizedBox(height: 10),
          TextField(controller: _club, decoration: const InputDecoration(labelText: 'Club'), textCapitalization: TextCapitalization.words),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final p in FlogConfig.provincias)
                ChoiceChip(
                  label: Text(p),
                  selected: _c.provincia == p,
                  labelStyle: TextStyle(color: _c.provincia == p ? Colors.white : null),
                  onSelected: (sel) => setState(() => _c = _c.copyWith(provincia: sel ? p : '')),
                ),
            ],
          ),
          const SizedBox(height: 16),
          SegmentedButton<int>(
            segments: const [ButtonSegment(value: 9, label: Text('9 hoyos')), ButtonSegment(value: 18, label: Text('18 hoyos'))],
            selected: {_c.numHoyos},
            onSelectionChanged: (s) => _numHoyos(s.first),
          ),

          TituloSeccion('Hoyos', derecha: Text('Par ${_c.par}', style: text.titleMedium?.copyWith(color: tokens.textoSuave))),
          Card(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                  child: Row(
                    children: [
                      SizedBox(width: 40, child: Text('Hoyo', style: text.labelSmall?.copyWith(color: tokens.textoSuave))),
                      Expanded(child: Center(child: Text('Par', style: text.labelSmall?.copyWith(color: tokens.textoSuave)))),
                      SizedBox(width: 92, child: Text('Hándicap', style: text.labelSmall?.copyWith(color: tokens.textoSuave))),
                    ],
                  ),
                ),
                for (var i = 0; i < _c.hoyos.length; i++) _FilaHoyo(hoyo: _c.hoyos[i], numHoyos: _c.numHoyos, onChanged: (h) => _hoyo(i, h)),
                const SizedBox(height: 6),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: Text(
              'El hándicap de hoyo (1 = el más difícil) está en la tarjeta del campo. No puede repetirse.',
              style: text.labelMedium?.copyWith(color: tokens.textoSuave, fontWeight: FontWeight.w500),
            ),
          ),

          TituloSeccion('Barras', derecha: TextButton.icon(onPressed: _anadirBarra, icon: const Icon(Icons.add), label: const Text('Añadir'))),
          for (var i = 0; i < _c.barras.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _EditorBarra(
                key: ValueKey(_c.barras[i].id),
                barra: _c.barras[i],
                onChanged: (b) => _barra(i, b),
                onBorrar: _c.barras.length > 1 ? () => setState(() => _c = _c.copyWith(barras: [..._c.barras]..removeAt(i))) : null,
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 20),
            child: Text(
              'El CR (course rating) y el slope de cada barra vienen en la tarjeta o en la web de la Federación. '
              'Rellena al menos los de una categoría.',
              style: text.labelMedium?.copyWith(color: tokens.textoSuave, fontWeight: FontWeight.w500),
            ),
          ),
          FilledButton(
            onPressed: _guardando ? null : _guardar,
            child: _guardando ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Guardar campo'),
          ),
        ],
      ),
    );
  }
}

class _FilaHoyo extends StatelessWidget {
  const _FilaHoyo({required this.hoyo, required this.numHoyos, required this.onChanged});
  final Hoyo hoyo;
  final int numHoyos;
  final ValueChanged<Hoyo> onChanged;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      child: Row(
        children: [
          SizedBox(width: 40, child: Text('${hoyo.n}', style: text.titleMedium)),
          Expanded(
            child: Center(
              child: SegmentedButton<int>(
                showSelectedIcon: false,
                style: const ButtonStyle(visualDensity: VisualDensity.compact, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                segments: const [ButtonSegment(value: 3, label: Text('3')), ButtonSegment(value: 4, label: Text('4')), ButtonSegment(value: 5, label: Text('5'))],
                selected: {hoyo.par.clamp(3, 5)},
                onSelectionChanged: (s) => onChanged(hoyo.copyWith(par: s.first)),
              ),
            ),
          ),
          SizedBox(
            width: 92,
            child: DropdownButton<int>(
              value: hoyo.si.clamp(1, numHoyos),
              isExpanded: true,
              underline: const SizedBox.shrink(),
              items: [for (var i = 1; i <= numHoyos; i++) DropdownMenuItem(value: i, child: Text('$i'))],
              onChanged: (v) => v == null ? null : onChanged(hoyo.copyWith(si: v)),
            ),
          ),
        ],
      ),
    );
  }
}

class _EditorBarra extends StatelessWidget {
  const _EditorBarra({super.key, required this.barra, required this.onChanged, this.onBorrar});
  final Barra barra;
  final ValueChanged<Barra> onChanged;
  final VoidCallback? onBorrar;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final b = barra;
    Widget numero(String etiqueta, num? valor, void Function(String) f, {bool decimal = false}) => Expanded(
          child: TextFormField(
            initialValue: valor == null ? '' : (decimal ? valor.toStringAsFixed(1) : '$valor'),
            decoration: InputDecoration(labelText: etiqueta, isDense: true),
            keyboardType: TextInputType.numberWithOptions(decimal: decimal),
            onChanged: f,
          ),
        );
    double? dec(String s) => double.tryParse(s.trim().replaceAll(',', '.'));
    int? ent(String s) => int.tryParse(s.trim());
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                PuntoBarra(b.color, tamano: 16),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButton<String>(
                    value: Barra.colores.containsKey(b.nombre) ? b.nombre : null,
                    hint: Text(b.nombre),
                    isExpanded: true,
                    underline: const SizedBox.shrink(),
                    style: text.titleMedium,
                    items: [for (final n in Barra.colores.keys) DropdownMenuItem(value: n, child: Text(n))],
                    onChanged: (n) => n == null ? null : onChanged(b.copyWith(nombre: n, color: Barra.colores[n])),
                  ),
                ),
                if (onBorrar != null) IconButton(tooltip: 'Quitar', icon: const Icon(Icons.delete_outline), onPressed: onBorrar),
              ],
            ),
            const SizedBox(height: 6),
            Text('Caballeros', style: text.labelMedium?.copyWith(color: context.flog.textoSuave)),
            const SizedBox(height: 6),
            Row(children: [
              numero('CR', b.crCab, (s) => onChanged(Barra(id: b.id, nombre: b.nombre, color: b.color, crCab: dec(s), slopeCab: b.slopeCab, crDam: b.crDam, slopeDam: b.slopeDam, metros: b.metros)), decimal: true),
              const SizedBox(width: 10),
              numero('Slope', b.slopeCab, (s) => onChanged(Barra(id: b.id, nombre: b.nombre, color: b.color, crCab: b.crCab, slopeCab: ent(s), crDam: b.crDam, slopeDam: b.slopeDam, metros: b.metros))),
              const SizedBox(width: 6),
            ]),
            const SizedBox(height: 10),
            Text('Damas', style: text.labelMedium?.copyWith(color: context.flog.textoSuave)),
            const SizedBox(height: 6),
            Row(children: [
              numero('CR', b.crDam, (s) => onChanged(Barra(id: b.id, nombre: b.nombre, color: b.color, crCab: b.crCab, slopeCab: b.slopeCab, crDam: dec(s), slopeDam: b.slopeDam, metros: b.metros)), decimal: true),
              const SizedBox(width: 10),
              numero('Slope', b.slopeDam, (s) => onChanged(Barra(id: b.id, nombre: b.nombre, color: b.color, crCab: b.crCab, slopeCab: b.slopeCab, crDam: b.crDam, slopeDam: ent(s), metros: b.metros))),
              const SizedBox(width: 6),
            ]),
          ],
        ),
      ),
    );
  }
}
