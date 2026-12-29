/// Cálculo del hándicap de juego según el Sistema de Hándicap Mundial (WHS).
///
/// Dart puro: sin Flutter ni Firebase, para poder probarlo y reutilizarlo.
library;

/// Hándicap de juego redondeado a entero.
///
/// `round((HI × slope / 113 + (CR − par)) × porcentaje / 100)`.
/// En un campo de 9 hoyos (con CR, slope y par de 9 hoyos) se usa la mitad del índice.
int handicapJuego({
  required double handicapIndex,
  required double courseRating,
  required int slope,
  required int par,
  double porcentaje = 95,
  int numHoyos = 18,
}) {
  final hi = numHoyos == 9 ? handicapIndex / 2 : handicapIndex;
  final campo = hi * slope / 113 + (courseRating - par);
  return _redondear(campo * porcentaje / 100);
}

/// Redondeo WHS: x,5 sube (también en negativos, −0,5 → 0).
int _redondear(double x) => (x + 0.5).floor();

/// Golpes que recibe un jugador en un hoyo con hándicap de hoyo [si] (1 = el más difícil).
///
/// Con hándicap de juego negativo devuelve golpes negativos en los hoyos más fáciles
/// (los de hándicap de hoyo más alto).
int golpesRecibidos({required int handicapJuego, required int si, int numHoyos = 18}) {
  if (handicapJuego >= 0) {
    final base = handicapJuego ~/ numHoyos;
    final resto = handicapJuego % numHoyos;
    return base + (si <= resto ? 1 : 0);
  }
  final abs = -handicapJuego;
  final base = abs ~/ numHoyos;
  final resto = abs % numHoyos;
  return -(base + (si > numHoyos - resto ? 1 : 0));
}
