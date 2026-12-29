import '../golf/handicap.dart' as whs;
import '../golf/stableford.dart';

/// Un hoyo del campo: número, par y hándicap de hoyo (1 = el más difícil).
class Hoyo {
  const Hoyo({required this.n, required this.par, required this.si});

  final int n;
  final int par;
  final int si;

  Map<String, dynamic> toJson() => {'n': n, 'par': par, 'si': si};

  factory Hoyo.fromJson(Map<String, dynamic> j) =>
      Hoyo(n: (j['n'] as num).toInt(), par: (j['par'] as num).toInt(), si: (j['si'] as num).toInt());

  Hoyo copyWith({int? par, int? si}) => Hoyo(n: n, par: par ?? this.par, si: si ?? this.si);

  HoyoPuntuable get puntuable => HoyoPuntuable(par: par, si: si);
}

enum Categoria {
  caballeros('cab', 'Caballeros'),
  damas('dam', 'Damas');

  const Categoria(this.clave, this.nombre);
  final String clave;
  final String nombre;

  static Categoria desde(String? clave) => clave == 'dam' ? Categoria.damas : Categoria.caballeros;
}

/// Barras de salida con su valoración (CR y slope por categoría) y los metros de cada hoyo.
class Barra {
  const Barra({
    required this.id,
    required this.nombre,
    required this.color,
    this.crCab,
    this.slopeCab,
    this.crDam,
    this.slopeDam,
    this.metros = const [],
  });

  final String id;
  final String nombre;

  /// Color ARGB (p. ej. 0xFFFFFFFF para blancas).
  final int color;
  final double? crCab;
  final int? slopeCab;
  final double? crDam;
  final int? slopeDam;
  final List<int?> metros;

  /// Colores habituales de barras.
  static const colores = <String, int>{
    'Blancas': 0xFFF5F5F0,
    'Amarillas': 0xFFF2C230,
    'Azules': 0xFF2F6FB0,
    'Rojas': 0xFFD23C32,
    'Negras': 0xFF1A1A1A,
    'Verdes': 0xFF2A7A5C,
  };

  double? cr(Categoria c) => c == Categoria.damas ? crDam : crCab;
  int? slope(Categoria c) => c == Categoria.damas ? slopeDam : slopeCab;

  /// Tiene valoración para la categoría.
  bool valida(Categoria c) => cr(c) != null && slope(c) != null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'nombre': nombre,
        'color': color,
        if (crCab != null) 'crCab': crCab,
        if (slopeCab != null) 'slopeCab': slopeCab,
        if (crDam != null) 'crDam': crDam,
        if (slopeDam != null) 'slopeDam': slopeDam,
        'metros': metros,
      };

  factory Barra.fromJson(Map<String, dynamic> j) => Barra(
        id: j['id'] as String,
        nombre: j['nombre'] as String? ?? '',
        color: (j['color'] as num?)?.toInt() ?? 0xFFF5F5F0,
        crCab: (j['crCab'] as num?)?.toDouble(),
        slopeCab: (j['slopeCab'] as num?)?.toInt(),
        crDam: (j['crDam'] as num?)?.toDouble(),
        slopeDam: (j['slopeDam'] as num?)?.toInt(),
        metros: [for (final m in (j['metros'] as List? ?? const [])) (m as num?)?.toInt()],
      );

  Barra copyWith({String? nombre, int? color, double? crCab, int? slopeCab, double? crDam, int? slopeDam, List<int?>? metros}) => Barra(
        id: id,
        nombre: nombre ?? this.nombre,
        color: color ?? this.color,
        crCab: crCab ?? this.crCab,
        slopeCab: slopeCab ?? this.slopeCab,
        crDam: crDam ?? this.crDam,
        slopeDam: slopeDam ?? this.slopeDam,
        metros: metros ?? this.metros,
      );
}

/// Campo de golf del catálogo compartido.
class Campo {
  const Campo({
    required this.id,
    required this.nombre,
    required this.hoyos,
    required this.barras,
    this.club = '',
    this.provincia = '',
    this.creadoPor = '',
  });

  /// Campo vacío de [numHoyos] hoyos (par 4, hándicap de hoyo correlativo) con barras amarillas.
  factory Campo.nuevo({int numHoyos = 18, String creadoPor = ''}) => Campo(
        id: '',
        nombre: '',
        creadoPor: creadoPor,
        hoyos: [for (var i = 1; i <= numHoyos; i++) Hoyo(n: i, par: 4, si: i)],
        barras: const [Barra(id: 'amarillas', nombre: 'Amarillas', color: 0xFFF2C230)],
      );

  final String id;
  final String nombre;
  final String club;
  final String provincia;
  final List<Hoyo> hoyos;
  final List<Barra> barras;
  final String creadoPor;

  int get numHoyos => hoyos.length;
  int get par => hoyos.fold(0, (s, h) => s + h.par);

  Barra? barra(String id) {
    for (final b in barras) {
      if (b.id == id) return b;
    }
    return null;
  }

  List<HoyoPuntuable> get puntuables => [for (final h in hoyos) h.puntuable];

  /// Hándicap de juego de un jugador en estas barras, o `null` si faltan CR/slope.
  int? handicapJuego({required double handicapIndex, required String barraId, required Categoria categoria, double porcentaje = 95}) {
    final b = barra(barraId);
    final cr = b?.cr(categoria);
    final slope = b?.slope(categoria);
    if (cr == null || slope == null) return null;
    return whs.handicapJuego(handicapIndex: handicapIndex, courseRating: cr, slope: slope, par: par, porcentaje: porcentaje, numHoyos: numHoyos);
  }

  /// Problemas que impiden guardar el campo (vacío = válido).
  List<String> errores() {
    final e = <String>[];
    if (nombre.trim().isEmpty) e.add('Falta el nombre del campo');
    if (numHoyos != 9 && numHoyos != 18) e.add('El campo debe tener 9 o 18 hoyos');
    if (hoyos.any((h) => h.par < 3 || h.par > 6)) e.add('El par de cada hoyo debe estar entre 3 y 6');
    final sis = hoyos.map((h) => h.si).toList()..sort();
    if (sis.join(',') != List.generate(numHoyos, (i) => i + 1).join(',')) {
      e.add('Los hándicaps de hoyo deben ir del 1 al $numHoyos sin repetirse');
    }
    if (barras.isEmpty) e.add('Añade al menos unas barras');
    for (final b in barras) {
      if (!b.valida(Categoria.caballeros) && !b.valida(Categoria.damas)) {
        e.add('Barras ${b.nombre}: falta el CR y el slope');
      }
      for (final s in [b.slopeCab, b.slopeDam]) {
        if (s != null && (s < 55 || s > 155)) e.add('Barras ${b.nombre}: el slope va de 55 a 155');
      }
    }
    return e;
  }

  Map<String, dynamic> toJson() => {
        'nombre': nombre,
        'club': club,
        'provincia': provincia,
        'numHoyos': numHoyos,
        'hoyos': [for (final h in hoyos) h.toJson()],
        'barras': [for (final b in barras) b.toJson()],
        'creadoPor': creadoPor,
      };

  factory Campo.fromJson(String id, Map<String, dynamic> j) => Campo(
        id: id,
        nombre: j['nombre'] as String? ?? '',
        club: j['club'] as String? ?? '',
        provincia: j['provincia'] as String? ?? '',
        creadoPor: j['creadoPor'] as String? ?? '',
        hoyos: [for (final h in (j['hoyos'] as List? ?? const [])) Hoyo.fromJson(Map<String, dynamic>.from(h as Map))],
        barras: [for (final b in (j['barras'] as List? ?? const [])) Barra.fromJson(Map<String, dynamic>.from(b as Map))],
      );

  Campo copyWith({String? id, String? nombre, String? club, String? provincia, List<Hoyo>? hoyos, List<Barra>? barras, String? creadoPor}) => Campo(
        id: id ?? this.id,
        nombre: nombre ?? this.nombre,
        club: club ?? this.club,
        provincia: provincia ?? this.provincia,
        hoyos: hoyos ?? this.hoyos,
        barras: barras ?? this.barras,
        creadoPor: creadoPor ?? this.creadoPor,
      );

  bool coincide(String q) {
    final n = normalizar(q);
    return n.isEmpty || normalizar('$nombre $club $provincia').contains(n);
  }
}

/// Minúsculas y sin acentos (para búsquedas).
String normalizar(String s) {
  const from = 'áéíóúüñàèìòùç';
  const to = 'aeiouunaeiouc';
  final b = StringBuffer();
  for (final r in s.toLowerCase().runes) {
    final c = String.fromCharCode(r);
    final i = from.indexOf(c);
    b.write(i >= 0 ? to[i] : c);
  }
  return b.toString().trim().replaceAll(RegExp(r'\s+'), ' ');
}
