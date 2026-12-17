# UDIT Chat: app móvil en Flutter

Cliente del [servidor de chat](../chat). Permite identificarse, entrar en una
conversación y enviar y recibir mensajes en tiempo real por WebSocket.

- Tres salas abiertas y chats privados, de dos personas o en grupo
- Palomitas grises (enviado) y azules (leído)
- Mensajes sin leer, usuarios en línea y modo oscuro automático
- Reconexión automática si se pierde la conexión
- En pantallas anchas, la lista y el chat se ven a la vez

## Descargar el APK

https://github.com/marcelocoronado1509-oss/reto05-chat/releases/latest/download/udit-chat.apk

Ábrelo en un móvil Android. La primera vez hay que permitir la instalación de
aplicaciones de origen desconocido.

## Ejecutar

```bash
flutter pub get
flutter test
flutter run
```

Por defecto se conecta al servidor de Render. Para usar el servidor de tu
ordenador desde el navegador:

```bash
flutter run -d chrome --dart-define=SERVIDOR=ws://localhost:8080
```

## Generar el APK

```bash
flutter build apk --release
```

También lo genera GitHub Actions en cada `push` que cambia la app
(`.github/workflows/app.yml`): analiza el código, pasa las pruebas y publica el
APK y la versión web.

## Organización del código

| Carpeta | Contenido |
|---|---|
| `lib/modelos` | `Mensaje` y `Sala`: los datos, sin widgets |
| `lib/servicios` | `ChatServicio`: conexión, protocolo y estado. `Conexion`: el WebSocket |
| `lib/pantallas` | Entrada, lista de salas, chat y nuevo chat privado |
| `lib/widgets` | Piezas reutilizables: avatar, burbuja, palomitas y fondo |
| `test` | Pruebas del servicio y de la interfaz, con una conexión falsa |

## Gestión del estado

`ChatServicio` es un `ChangeNotifier`. Cuando llega un evento del servidor,
actualiza los datos y llama a `notifyListeners()`. Las pantallas lo escuchan con
`ListenableBuilder` y se vuelven a dibujar. No usa paquetes externos de estado.

Todas las pantallas comparten el mismo `ChatServicio`, así que la lista de salas
y el chat abierto muestran siempre lo mismo.

## Limitaciones

- No hay contraseñas: quien entre con el nombre de otra persona ve sus chats.
- No hay notificaciones con la app cerrada.
- El servidor gratuito de Render se duerme si nadie lo usa. La primera conexión
  puede tardar cerca de un minuto y la app avisa mientras espera.
