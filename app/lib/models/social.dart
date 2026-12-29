import 'campo.dart' show normalizar;

/// Perfil público de un usuario (lo que ven sus amigos y compañeros de torneo).
/// La licencia y el email no salen del móvil.
class UsuarioPublico {
  const UsuarioPublico({required this.uid, required this.nombre, this.club = '', this.handicap, this.buscable = true});

  final String uid;
  final String nombre;
  final String club;
  final double? handicap;

  /// Aparece en el buscador de amigos.
  final bool buscable;

  String get iniciales {
    final partes = nombre.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (partes.isEmpty) return '?';
    if (partes.length == 1) return partes.first.substring(0, 1).toUpperCase();
    return (partes.first.substring(0, 1) + partes.last.substring(0, 1)).toUpperCase();
  }

  Map<String, dynamic> toJson() => {
        'nombre': nombre,
        'nombreBusqueda': normalizar(nombre),
        'club': club,
        'handicap': handicap,
        'buscable': buscable,
      };

  factory UsuarioPublico.fromJson(String uid, Map<String, dynamic> j) => UsuarioPublico(
        uid: uid,
        nombre: j['nombre'] as String? ?? '',
        club: j['club'] as String? ?? '',
        handicap: (j['handicap'] as num?)?.toDouble(),
        buscable: j['buscable'] as bool? ?? true,
      );
}

/// Relación de amistad entre dos usuarios. El id es `uidMenor_uidMayor`.
class Amistad {
  const Amistad({required this.miembros, required this.solicitante, required this.aceptada});

  /// Dos uid ordenados.
  final List<String> miembros;
  final String solicitante;
  final bool aceptada;

  String get id => idPara(miembros[0], miembros[1]);

  String otro(String yo) => miembros[0] == yo ? miembros[1] : miembros[0];

  /// Solicitud que me han enviado y aún no he aceptado.
  bool recibidaPor(String yo) => !aceptada && solicitante != yo;

  static List<String> ordenar(String a, String b) => a.compareTo(b) < 0 ? [a, b] : [b, a];
  static String idPara(String a, String b) => ordenar(a, b).join('_');

  Map<String, dynamic> toJson() => {
        'miembros': miembros,
        'solicitante': solicitante,
        'estado': aceptada ? 'aceptada' : 'pendiente',
      };

  factory Amistad.fromJson(Map<String, dynamic> j) => Amistad(
        miembros: [for (final m in j['miembros'] as List) m as String],
        solicitante: j['solicitante'] as String,
        aceptada: j['estado'] == 'aceptada',
      );
}

/// Invitación a un torneo propio enviada por un amigo.
class Invitacion {
  const Invitacion({
    required this.id,
    required this.torneoId,
    required this.nombreTorneo,
    required this.fecha,
    required this.de,
    required this.deNombre,
    required this.para,
    this.estado = 'pendiente',
  });

  final String id;
  final String torneoId;
  final String nombreTorneo;
  final String fecha;
  final String de;
  final String deNombre;
  final String para;

  /// pendiente · aceptada · rechazada
  final String estado;

  bool get pendiente => estado == 'pendiente';

  Map<String, dynamic> toJson() => {
        'torneoId': torneoId,
        'nombreTorneo': nombreTorneo,
        'fecha': fecha,
        'de': de,
        'deNombre': deNombre,
        'para': para,
        'estado': estado,
      };

  factory Invitacion.fromJson(String id, Map<String, dynamic> j) => Invitacion(
        id: id,
        torneoId: j['torneoId'] as String,
        nombreTorneo: j['nombreTorneo'] as String? ?? '',
        fecha: j['fecha'] as String? ?? '',
        de: j['de'] as String,
        deNombre: j['deNombre'] as String? ?? '',
        para: j['para'] as String,
        estado: j['estado'] as String? ?? 'pendiente',
      );
}
