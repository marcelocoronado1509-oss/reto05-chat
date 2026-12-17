/// Un mensaje del chat. El id, el emisor y la fecha los pone el servidor.
class Mensaje {
  const Mensaje({
    required this.id,
    required this.emisorId,
    required this.texto,
    required this.enviadoEn,
  });

  factory Mensaje.desdeJson(Map<String, dynamic> json) => Mensaje(
        id: json['id'] as String,
        emisorId: json['emisorId'] as String,
        texto: json['texto'] as String,
        enviadoEn: json['enviadoEn'] as String,
      );

  final String id;
  final String emisorId;
  final String texto;

  /// Fecha en formato ISO 8601 (UTC), tal y como la envía el servidor.
  final String enviadoEn;

  DateTime get fecha => DateTime.parse(enviadoEn);
}
