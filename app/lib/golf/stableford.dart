/// Puntuación stableford. Dart puro.
library;

import 'handicap.dart';

/// Golpes apuntados en un hoyo: `null` = sin apuntar, `0` = bola levantada.
const int bolaLevantada = 0;

/// Puntos stableford de un hoyo, o `null` si aún no se ha apuntado.
int? puntosHoyo({required int par, required int recibidos, required int? golpes}) {
  if (golpes == null) return null;
  if (golpes == bolaLevantada) return 0;
  final p = 2 + par + recibidos - golpes;
  return p < 0 ? 0 : p;
}

/// Golpes máximos que cuentan en un hoyo (doble bogey neto): a partir de ahí da 0 puntos.
int golpesParaCeroPuntos({required int par, required int recibidos}) => par + recibidos + 2;

/// Datos mínimos de un hoyo para puntuar.
class HoyoPuntuable {
  const HoyoPuntuable({required this.par, required this.si});
  final int par;
  final int si;
}

/// Tarjeta stableford ya calculada de un jugador.
class TarjetaStableford {
  TarjetaStableford._(this.recibidos, this.puntos, this.golpes);

  factory TarjetaStableford.calcular({
    required List<HoyoPuntuable> hoyos,
    required int handicapJuego,
    required List<int?> golpes,
  }) {
    final n = hoyos.length;
    final recibidos = [
      for (final h in hoyos) golpesRecibidos(handicapJuego: handicapJuego, si: h.si, numHoyos: n),
    ];
    final g = List<int?>.generate(n, (i) => i < golpes.length ? golpes[i] : null);
    final puntos = [
      for (var i = 0; i < n; i++) puntosHoyo(par: hoyos[i].par, recibidos: recibidos[i], golpes: g[i]),
    ];
    return TarjetaStableford._(recibidos, puntos, g);
  }

  /// Golpes recibidos en cada hoyo.
  final List<int> recibidos;

  /// Puntos de cada hoyo (`null` = sin apuntar).
  final List<int?> puntos;

  final List<int?> golpes;

  int get numHoyos => puntos.length;

  int get total => puntos.fold(0, (s, p) => s + (p ?? 0));

  /// Hoyos apuntados.
  int get jugados => puntos.where((p) => p != null).length;

  bool get completa => jugados == numHoyos;

  /// Puntos de los últimos [k] hoyos (para desempates).
  int ultimos(int k) => puntos.skip(numHoyos - k).fold(0, (s, p) => s + (p ?? 0));

  int get ida => puntos.take(numHoyos ~/ 2).fold(0, (s, p) => s + (p ?? 0));
  int get vuelta => ultimos(numHoyos - numHoyos ~/ 2);
}
