import 'mensaje.dart';

/// Una conversación: una sala abierta (entra cualquiera) o un chat privado.
class Sala {
  Sala._({
    required this.id,
    required this.nombre,
    this.tono,
    this.otros,
    this.creadaEn,
  });

  factory Sala.abierta(String id, String nombre, double tono) =>
      Sala._(id: id, nombre: nombre, tono: tono);

  /// Un chat privado llega del servidor. Su nombre son los demás participantes.
  factory Sala.privada(Map<String, dynamic> json, String yo) {
    final participantes = (json['participantes'] as List).cast<String>();
    final otros = participantes.where((p) => p != yo).toList();
    return Sala._(
      id: json['id'] as String,
      nombre: otros.join(', '),
      otros: otros,
      creadaEn: DateTime.parse(json['creadaEn'] as String),
    );
  }

  final String id;
  final String nombre;

  /// Color del avatar (0 a 360). Si es null, se calcula a partir del nombre.
  final double? tono;

  /// Los demás participantes, o null si es una sala abierta.
  final List<String>? otros;
  final DateTime? creadaEn;

  List<Mensaje> mensajes = [];

  /// usuario -> hasta cuándo ha leído esta conversación.
  Map<String, DateTime> lecturas = {};

  bool get esPrivada => otros != null;
  bool get esDeDos => otros?.length == 1;
  Mensaje? get ultimo => mensajes.lastOrNull;

  /// Momento de la última actividad: sirve para ordenar la lista.
  DateTime get actividad =>
      ultimo?.fecha ?? creadaEn ?? DateTime.fromMillisecondsSinceEpoch(0);

  /// Mensajes de otras personas que [yo] todavía no he leído.
  int sinLeer(String yo) {
    final leido = lecturas[yo];
    return mensajes
        .where((m) => m.emisorId != yo)
        .where((m) => leido == null || m.fecha.isAfter(leido))
        .length;
  }

  /// ¿Alguien que no sea quien lo escribió ha leído este mensaje?
  bool estaLeido(Mensaje mensaje) => lecturas.entries.any(
        (l) => l.key != mensaje.emisorId && !l.value.isBefore(mensaje.fecha),
      );
}
