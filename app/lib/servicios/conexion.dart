import 'package:web_socket_channel/web_socket_channel.dart';

/// Lo mínimo que el chat necesita de una conexión: recibir y enviar texto.
///
/// Es una interfaz para poder probar [ChatServicio] con una conexión falsa,
/// sin red. Es la misma idea que CanalCliente en el servidor Java.
abstract interface class Conexion {
  /// Termina cuando la conexión está abierta, o falla si no se puede abrir.
  Future<void> get lista;
  Stream<String> get entrada;
  void enviar(String texto);
  void cerrar();
}

typedef Conector = Conexion Function(Uri direccion);

/// La conexión de verdad, con WebSocket.
class ConexionWebSocket implements Conexion {
  ConexionWebSocket(Uri direccion)
      : _canal = WebSocketChannel.connect(direccion);

  final WebSocketChannel _canal;

  @override
  Future<void> get lista => _canal.ready;

  @override
  Stream<String> get entrada => _canal.stream.map((dato) => dato as String);

  @override
  void enviar(String texto) => _canal.sink.add(texto);

  @override
  void cerrar() => _canal.sink.close();
}
