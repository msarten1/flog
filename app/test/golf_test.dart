import 'package:flog/golf/clasificacion.dart';
import 'package:flog/golf/handicap.dart';
import 'package:flog/golf/stableford.dart';
import 'package:flutter_test/flutter_test.dart';

/// Campo de 18 hoyos, par 72, con hándicaps de hoyo 1..18 en orden.
final hoyos18 = [for (var i = 0; i < 18; i++) HoyoPuntuable(par: 4, si: i + 1)];

void main() {
  group('hándicap de juego', () {
    test('ejemplo WHS calculado a mano', () {
      // 18,4 × 128/113 = 20,842 ; + (71,2 − 72) = 20,042
      expect(handicapJuego(handicapIndex: 18.4, courseRating: 71.2, slope: 128, par: 72, porcentaje: 100), 20);
      // × 95 % = 19,04
      expect(handicapJuego(handicapIndex: 18.4, courseRating: 71.2, slope: 128, par: 72), 19);
    });

    test('9 hoyos usa la mitad del índice', () {
      // 9,2 × 113/113 + (35,5 − 36) = 8,7
      expect(handicapJuego(handicapIndex: 18.4, courseRating: 35.5, slope: 113, par: 36, porcentaje: 100, numHoyos: 9), 9);
    });

    test('redondeo: x,5 sube, también en negativo', () {
      expect(handicapJuego(handicapIndex: 0, courseRating: 72.5, slope: 113, par: 72, porcentaje: 100), 1);
      expect(handicapJuego(handicapIndex: 0, courseRating: 71.5, slope: 113, par: 72, porcentaje: 100), 0);
      expect(handicapJuego(handicapIndex: -2, courseRating: 72, slope: 113, par: 72, porcentaje: 100), -2);
    });
  });

  group('golpes recibidos', () {
    test('reparto por hándicap de hoyo', () {
      expect(golpesRecibidos(handicapJuego: 20, si: 1), 2);
      expect(golpesRecibidos(handicapJuego: 20, si: 2), 2);
      expect(golpesRecibidos(handicapJuego: 20, si: 3), 1);
      expect(golpesRecibidos(handicapJuego: 20, si: 18), 1);
      expect(golpesRecibidos(handicapJuego: 40, si: 4), 3);
      expect(golpesRecibidos(handicapJuego: 40, si: 5), 2);
      expect(golpesRecibidos(handicapJuego: 0, si: 1), 0);
    });

    test('la suma coincide con el hándicap de juego', () {
      for (final hj in [-3, 0, 7, 18, 27, 54]) {
        final suma = [for (var si = 1; si <= 18; si++) golpesRecibidos(handicapJuego: hj, si: si)].reduce((a, b) => a + b);
        expect(suma, hj, reason: 'hj $hj');
      }
      final suma9 = [for (var si = 1; si <= 9; si++) golpesRecibidos(handicapJuego: 11, si: si, numHoyos: 9)].reduce((a, b) => a + b);
      expect(suma9, 11);
    });

    test('hándicap negativo devuelve golpes en los hoyos más fáciles', () {
      expect(golpesRecibidos(handicapJuego: -2, si: 18), -1);
      expect(golpesRecibidos(handicapJuego: -2, si: 17), -1);
      expect(golpesRecibidos(handicapJuego: -2, si: 16), 0);
      expect(golpesRecibidos(handicapJuego: -2, si: 1), 0);
    });
  });

  group('stableford', () {
    test('puntos de un hoyo', () {
      expect(puntosHoyo(par: 4, recibidos: 1, golpes: 5), 2);
      expect(puntosHoyo(par: 4, recibidos: 1, golpes: 3), 4);
      expect(puntosHoyo(par: 4, recibidos: 1, golpes: 7), 0);
      expect(puntosHoyo(par: 4, recibidos: 1, golpes: 9), 0);
      expect(puntosHoyo(par: 3, recibidos: -1, golpes: 3), 1);
      expect(puntosHoyo(par: 4, recibidos: 1, golpes: bolaLevantada), 0);
      expect(puntosHoyo(par: 4, recibidos: 1, golpes: null), isNull);
    });

    test('tarjeta: total, jugados e ida/vuelta', () {
      final golpes = <int?>[for (var i = 0; i < 18; i++) i < 10 ? 5 : null];
      final t = TarjetaStableford.calcular(hoyos: hoyos18, handicapJuego: 18, golpes: golpes);
      expect(t.jugados, 10);
      expect(t.completa, isFalse);
      expect(t.total, 20);
      expect(t.ida, 18);
      expect(t.vuelta, 2);
      expect(golpesParaCeroPuntos(par: 4, recibidos: 1), 7);
    });

    test('una tarjeta corta se rellena con hoyos sin apuntar', () {
      final t = TarjetaStableford.calcular(hoyos: hoyos18, handicapJuego: 0, golpes: [4, 4]);
      expect(t.puntos.length, 18);
      expect(t.total, 4);
    });
  });

  group('clasificación', () {
    EntradaClasificacion e(String id, List<int?> golpes, {int hj = 0}) => EntradaClasificacion(
          id: id,
          nombre: id,
          tarjeta: TarjetaStableford.calcular(hoyos: hoyos18, handicapJuego: hj, golpes: golpes),
        );

    test('ordena por puntos y desempata por la segunda vuelta', () {
      // Ambos 36 puntos; B hace más puntos en la vuelta.
      final a = e('A', [3, 3, 3, 3, 3, 3, 3, 3, 3, 5, 5, 5, 5, 5, 5, 5, 5, 5]); // ida 27, vuelta 9
      final b = e('B', [5, 5, 5, 5, 5, 5, 5, 5, 5, 3, 3, 3, 3, 3, 3, 3, 3, 3]); // ida 9, vuelta 27
      final c = e('C', List<int?>.filled(18, 4)); // 36, vuelta 18
      final d = e('D', List<int?>.filled(18, 5)); // 18
      final filas = clasificar([a, c, d, b]);
      expect(filas.map((f) => f.entrada.id), ['B', 'C', 'A', 'D']);
      expect(filas.map((f) => f.posicion), [1, 2, 3, 4]);
      expect(filas.every((f) => !f.empatado), isTrue);
    });

    test('empate total comparte posición', () {
      final filas = clasificar([
        e('Zoe', List<int?>.filled(18, 4)),
        e('Ana', List<int?>.filled(18, 4)),
        e('Luis', List<int?>.filled(18, 5)),
      ]);
      expect(filas.map((f) => f.entrada.id), ['Ana', 'Zoe', 'Luis']);
      expect(filas.map((f) => f.posicion), [1, 1, 3]);
      expect(filas[0].empatado && filas[1].empatado, isTrue);
      expect(filas[2].empatado, isFalse);
    });

    test('tramos de desempate', () {
      expect(tramosDesempate(18), [9, 6, 3, 1]);
      expect(tramosDesempate(9), [6, 3, 1]);
    });
  });
}
