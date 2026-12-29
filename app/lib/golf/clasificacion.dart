/// Clasificación stableford con desempate por los últimos hoyos. Dart puro.
library;

import 'stableford.dart';

class EntradaClasificacion {
  const EntradaClasificacion({required this.id, required this.nombre, required this.tarjeta});
  final String id;
  final String nombre;
  final TarjetaStableford tarjeta;
}

class FilaClasificacion {
  const FilaClasificacion({required this.posicion, required this.empatado, required this.entrada});

  /// 1, 2, 3… Los empatados (tras aplicar todos los desempates) comparten posición.
  final int posicion;
  final bool empatado;
  final EntradaClasificacion entrada;

  int get puntos => entrada.tarjeta.total;
  int get jugados => entrada.tarjeta.jugados;
}

/// Criterios de desempate tras el total: últimos 9, 6, 3 y 1 hoyos
/// (en 9 hoyos: últimos 6, 3 y 1), como en los torneos de club en España.
List<int> tramosDesempate(int numHoyos) =>
    [if (numHoyos >= 18) numHoyos ~/ 2, 6, 3, 1].where((k) => k < numHoyos).toList();

int _comparar(TarjetaStableford a, TarjetaStableford b) {
  final t = b.total.compareTo(a.total);
  if (t != 0) return t;
  for (final k in tramosDesempate(a.numHoyos)) {
    final c = b.ultimos(k).compareTo(a.ultimos(k));
    if (c != 0) return c;
  }
  return 0;
}

List<FilaClasificacion> clasificar(List<EntradaClasificacion> entradas) {
  final orden = [...entradas]
    ..sort((a, b) {
      final c = _comparar(a.tarjeta, b.tarjeta);
      return c != 0 ? c : a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase());
    });
  final filas = <FilaClasificacion>[];
  for (var i = 0; i < orden.length; i++) {
    final igualAnterior = i > 0 && _comparar(orden[i - 1].tarjeta, orden[i].tarjeta) == 0;
    final igualSiguiente = i < orden.length - 1 && _comparar(orden[i].tarjeta, orden[i + 1].tarjeta) == 0;
    final posicion = igualAnterior ? filas[i - 1].posicion : i + 1;
    filas.add(FilaClasificacion(posicion: posicion, empatado: igualAnterior || igualSiguiente, entrada: orden[i]));
  }
  return filas;
}
