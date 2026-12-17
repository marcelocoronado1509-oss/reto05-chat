import 'dart:async';
import 'dart:convert';

import 'package:udit_chat/servicios/conexion.dart';

/// Una conexión sin red: la prueba hace de servidor.
class ConexionFalsa implements Conexion {
  final _entrada = StreamController<String>(sync: true);
  final enviados = <Map<String, dynamic>>[];

  @override
  Future<void> get lista => Future.value();

  @override
  Stream<String> get entrada => _entrada.stream;

  @override
  void enviar(String texto) =>
      enviados.add(jsonDecode(texto) as Map<String, dynamic>);

  @override
  void cerrar() {}

  /// El "servidor" envía un evento a la app.
  void llega(Map<String, dynamic> evento) => _entrada.add(jsonEncode(evento));

  void llegaMensaje(String sala, String emisor, String texto, String fecha) =>
      llega({
        'evento': 'MENSAJE',
        'mensaje': {
          'id': 'msg-$texto',
          'conversacionId': sala,
          'emisorId': emisor,
          'texto': texto,
          'enviadoEn': fecha,
        },
      });

  Iterable<Map<String, dynamic>> deTipo(String evento) =>
      enviados.where((e) => e['evento'] == evento);
}
