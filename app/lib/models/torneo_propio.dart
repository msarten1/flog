import '../core/dates.dart';
import '../golf/clasificacion.dart';
import '../golf/stableford.dart';
import 'campo.dart';

enum EstadoTorneo {
  abierto('abierto', 'Inscripción abierta'),
  enJuego('en_juego', 'En juego'),
  cerrado('cerrado', 'Cerrado');

  const EstadoTorneo(this.clave, this.nombre);
  final String clave;
  final String nombre;

  static EstadoTorneo desde(String? c) =>
      EstadoTorneo.values.firstWhere((e) => e.clave == c, orElse: () => EstadoTorneo.abierto);
}

/// Torneo creado por un usuario. Guarda una copia del campo para que editar
/// el catálogo no cambie resultados ya jugados.
class TorneoPropio {
  const TorneoPropio({
    required this.id,
    required this.nombre,
    required this.fecha,
    required this.organizador,
    required this.campo,
    this.codigo = '',
    this.estado = EstadoTorneo.abierto,
    this.modalidad = 'stableford_neto',
    this.porcentajeHandicap = 95,
    this.miembros = const [],
  });

  final String id;
  final String nombre;

  /// AAAA-MM-DD, como los torneos del calendario.
  final String fecha;
  final String organizador;
  final Campo campo;
  final String codigo;
  final EstadoTorneo estado;
  final String modalidad;
  final double porcentajeHandicap;

  /// uid de quienes lo ven en "Mis torneos": organizador y jugadores.
  final List<String> miembros;

  DateTime get dia => Fechas.parse(fecha);
  bool get cerrado => estado == EstadoTorneo.cerrado;
  bool esOrganizador(String? uid) => uid != null && uid == organizador;

  /// Se juega hoy (y no está cerrado).
  bool get deHoy => !cerrado && Fechas.mismoDia(dia, Fechas.hoy());

  Map<String, dynamic> toJson() => {
        'nombre': nombre,
        'fecha': fecha,
        'organizador': organizador,
        'campoId': campo.id,
        'campo': campo.toJson(),
        'codigo': codigo,
        'estado': estado.clave,
        'modalidad': modalidad,
        'porcentajeHandicap': porcentajeHandicap,
        'miembros': miembros,
      };

  factory TorneoPropio.fromJson(String id, Map<String, dynamic> j) => TorneoPropio(
        id: id,
        nombre: j['nombre'] as String? ?? '',
        fecha: j['fecha'] as String,
        organizador: j['organizador'] as String,
        campo: Campo.fromJson(j['campoId'] as String? ?? '', Map<String, dynamic>.from(j['campo'] as Map)),
        codigo: j['codigo'] as String? ?? '',
        estado: EstadoTorneo.desde(j['estado'] as String?),
        modalidad: j['modalidad'] as String? ?? 'stableford_neto',
        porcentajeHandicap: (j['porcentajeHandicap'] as num?)?.toDouble() ?? 95,
        miembros: [for (final m in (j['miembros'] as List? ?? const [])) m as String],
      );

  TorneoPropio copyWith({String? id, String? codigo, EstadoTorneo? estado, List<String>? miembros}) => TorneoPropio(
        id: id ?? this.id,
        nombre: nombre,
        fecha: fecha,
        organizador: organizador,
        campo: campo,
        codigo: codigo ?? this.codigo,
        estado: estado ?? this.estado,
        modalidad: modalidad,
        porcentajeHandicap: porcentajeHandicap,
        miembros: miembros ?? this.miembros,
      );

  /// Tarjeta stableford de un jugador en este torneo.
  TarjetaStableford tarjeta(JugadorTorneo j) =>
      TarjetaStableford.calcular(hoyos: campo.puntuables, handicapJuego: j.handicapJuego, golpes: j.golpes);

  List<FilaClasificacion> clasificacion(List<JugadorTorneo> jugadores) => clasificar([
        for (final j in jugadores) EntradaClasificacion(id: j.uid, nombre: j.nombre, tarjeta: tarjeta(j)),
      ]);
}

/// Un jugador inscrito en un torneo propio, con su tarjeta.
class JugadorTorneo {
  const JugadorTorneo({
    required this.uid,
    required this.nombre,
    required this.handicapIndex,
    required this.barraId,
    required this.categoria,
    required this.handicapJuego,
    this.golpes = const [],
  });

  final String uid;
  final String nombre;
  final double handicapIndex;
  final String barraId;
  final Categoria categoria;
  final int handicapJuego;

  /// Golpes por hoyo: `null` sin apuntar, `0` bola levantada.
  final List<int?> golpes;

  int? golpesEn(int i) => i < golpes.length ? golpes[i] : null;

  /// Copia con los golpes del hoyo [i] cambiados (rellena hasta [numHoyos]).
  JugadorTorneo conGolpe(int i, int? valor, int numHoyos) {
    final g = List<int?>.generate(numHoyos, golpesEn);
    g[i] = valor;
    return copyWith(golpes: g);
  }

  Map<String, dynamic> toJson() => {
        'nombre': nombre,
        'handicapIndex': handicapIndex,
        'barraId': barraId,
        'categoria': categoria.clave,
        'handicapJuego': handicapJuego,
        'golpes': golpes,
      };

  factory JugadorTorneo.fromJson(String uid, Map<String, dynamic> j) => JugadorTorneo(
        uid: uid,
        nombre: j['nombre'] as String? ?? '',
        handicapIndex: (j['handicapIndex'] as num?)?.toDouble() ?? 0,
        barraId: j['barraId'] as String? ?? '',
        categoria: Categoria.desde(j['categoria'] as String?),
        handicapJuego: (j['handicapJuego'] as num?)?.toInt() ?? 0,
        golpes: [for (final g in (j['golpes'] as List? ?? const [])) (g as num?)?.toInt()],
      );

  JugadorTorneo copyWith({String? nombre, double? handicapIndex, String? barraId, Categoria? categoria, int? handicapJuego, List<int?>? golpes}) =>
      JugadorTorneo(
        uid: uid,
        nombre: nombre ?? this.nombre,
        handicapIndex: handicapIndex ?? this.handicapIndex,
        barraId: barraId ?? this.barraId,
        categoria: categoria ?? this.categoria,
        handicapJuego: handicapJuego ?? this.handicapJuego,
        golpes: golpes ?? this.golpes,
      );
}
