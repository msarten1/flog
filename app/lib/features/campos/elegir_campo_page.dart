import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../models/campo.dart';
import '../../state/torneos_propios_state.dart';
import '../../widgets/comunes.dart';
import '../jugar/comunes_jugar.dart';

/// Buscador del catálogo compartido de campos. Devuelve el [Campo] elegido.
class ElegirCampoPage extends StatefulWidget {
  const ElegirCampoPage({super.key});

  @override
  State<ElegirCampoPage> createState() => _ElegirCampoPageState();
}

class _ElegirCampoPageState extends State<ElegirCampoPage> {
  String _q = '';
  Object? _error;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar({bool forzar = false}) async {
    try {
      await context.read<TorneosPropiosState>().cargarCampos(forzar: forzar);
      if (mounted) setState(() => _error = null);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _editar([Campo? c]) async {
    final guardado = await context.push<Campo>(c == null ? '/campo/nuevo' : '/campo/${c.id}', extra: c);
    // Un campo nuevo se elige directamente.
    if (guardado != null && c == null && mounted) context.pop(guardado);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<TorneosPropiosState>();
    final text = Theme.of(context).textTheme;
    final catalogo = s.catalogo;
    final lista = catalogo?.where((c) => c.coincide(_q)).toList() ?? const <Campo>[];
    return Scaffold(
      appBar: AppBar(title: const Text('Elegir campo')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editar(),
        backgroundColor: FlogColors.lima,
        foregroundColor: FlogColors.verde900,
        icon: const Icon(Icons.add),
        label: const Text('Nuevo campo'),
      ),
      body: RefreshIndicator(
        onRefresh: () => _cargar(forzar: true),
        child: ListView(
          padding: const EdgeInsets.only(bottom: 96),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: TextField(
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Buscar por nombre, club o provincia'),
                onChanged: (v) => setState(() => _q = v),
              ),
            ),
            if (_error != null && catalogo == null)
              EstadoVacio(
                titulo: 'No se ha podido cargar',
                icono: Icons.cloud_off_outlined,
                accion: OutlinedButton(onPressed: () => _cargar(forzar: true), child: const Text('Reintentar')),
              )
            else if (catalogo == null)
              const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator()))
            else if (lista.isEmpty)
              EstadoVacio(
                titulo: _q.isEmpty ? 'Aún no hay campos' : 'Ningún campo coincide',
                texto: 'Añade el campo con su par y hándicap de cada hoyo. Servirá también para los demás.',
              )
            else
              Card(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    for (var i = 0; i < lista.length; i++) ...[
                      ListTile(
                        title: Text(lista[i].nombre, style: text.titleMedium),
                        subtitle: Text(
                          [
                            if (lista[i].club.isNotEmpty) lista[i].club,
                            if (lista[i].provincia.isNotEmpty) lista[i].provincia,
                            '${lista[i].numHoyos} hoyos · par ${lista[i].par}',
                          ].join(' · '),
                        ),
                        leading: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [for (final b in lista[i].barras.take(4)) Padding(padding: const EdgeInsets.only(right: 3), child: PuntoBarra(b.color, tamano: 10))],
                        ),
                        trailing: lista[i].creadoPor == s.uid
                            ? IconButton(tooltip: 'Editar', icon: const Icon(Icons.edit_outlined), onPressed: () => _editar(lista[i]))
                            : null,
                        onTap: () => context.pop(lista[i]),
                      ),
                      if (i < lista.length - 1) const Divider(indent: 16),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
