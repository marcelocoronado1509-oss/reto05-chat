/// Dirección del servidor de chat.
///
/// Se puede cambiar AL COMPILAR sin tocar el código:
///   flutter run --dart-define=SERVIDOR=ws://10.0.2.2:8080
/// (10.0.2.2 es como el emulador de Android llama a tu ordenador).
const String servidor = String.fromEnvironment(
  'SERVIDOR',
  defaultValue: 'wss://reto05-chat.onrender.com',
);

/// Los mismos límites que comprueba el servidor (clase Protocolo).
const int maxTexto = 1000;
const int maxNombre = 20;
