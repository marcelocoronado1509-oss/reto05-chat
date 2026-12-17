# Servidor de chat en tiempo real

Servidor Java para el Reto 05 de PSP (2.º DAM). Varios clientes se unen a una
conversación y se envían mensajes de texto al momento. Los mensajes se guardan
en MongoDB y quien entra recibe los últimos 50.

## Requisitos

- Java 17 o superior
- Maven 3.9
- Opcional: un clúster de MongoDB Atlas. Sin él, el servidor funciona igual,
  pero los mensajes solo se guardan en memoria y se pierden al pararlo.

## Configuración

Copia `.env.example` como `.env` y pon tus datos:

| Variable | Para qué sirve | Si no está |
|---|---|---|
| `MONGODB_URI` | Cadena de conexión de MongoDB | Guarda en memoria |
| `PORT` | Puerto del servidor | 8080 |

`.env` está en `.gitignore`: **nunca se sube a Git ni se incluye en el ZIP**.

## Ejecutar

Desde la carpeta `chat/`:

```bash
mvn compile dependency:copy-dependencies -DincludeScope=runtime

# Windows
java -cp "target/classes;target/dependency/*" es.udit.chat.ServidorWebSocket

# Linux y macOS
java -cp "target/classes:target/dependency/*" es.udit.chat.ServidorWebSocket
```

Con Docker:

```bash
docker build -t udit-chat .
docker run --env-file .env -p 8080:8080 udit-chat
```

## Probar

```bash
mvn test
```

Para probarlo a mano, abre `prueba-websocket.html` en dos pestañas. Escribe un
nombre distinto en cada una, elige el servidor (Render o tu ordenador) y entra.
El botón `< >` muestra el JSON que se envía y se recibe.

## Protocolo

Cada mensaje es un objeto JSON con un campo `evento`.

| Evento | Sentido | Campos |
|---|---|---|
| `UNIRSE` | cliente → servidor | `conversacionId`, `usuarioId` |
| `ENVIAR` | cliente → servidor | `conversacionId`, `texto` (1 a 1000 caracteres) |
| `ENTRAR` | cliente → servidor | `usuarioId` |
| `CREAR` | cliente → servidor | `participantes` (chat privado con esas personas) |
| `LEIDO` | los dos | `conversacionId`, `hasta`; el servidor añade `usuarioId` |
| `HISTORIAL` | servidor → cliente | `conversacionId`, `mensajes`, `lecturas` |
| `USUARIOS` | servidor → cliente | `usuarios` conectados |
| `CONVERSACIONES` | servidor → cliente | `conversaciones` privadas del usuario |
| `MENSAJE` | servidor → cliente | `mensaje`: `id`, `conversacionId`, `emisorId`, `texto`, `enviadoEn` |
| `ERROR` | servidor → cliente | `codigo`, `mensaje` |

Códigos de error: `FORMATO_INVALIDO`, `MENSAJE_INVALIDO`, `NO_PARTICIPANTE`,
`CONVERSACION_NO_EXISTE` y `ERROR_INTERNO`.

El servidor pone `id`, `emisorId` y `enviadoEn`. El cliente no los envía.

### Palomitas de lectura

Dos palomitas grises significan que el servidor ha recibido el mensaje. Pasan a
azul cuando lo lee al menos otra persona. El cliente envía `LEIDO` solo si la
conversación está abierta y a la vista. Se guarda una fecha por usuario y
conversación, no una marca por mensaje, y esa fecha nunca retrocede.

### Chats privados

El id empieza por `priv-` y lo asigna el servidor. Solo los participantes pueden
unirse: los demás reciben `NO_PARTICIPANTE`. Si ya existe un chat con las mismas
personas, se reutiliza. Quien estaba desconectado lo recibe al entrar.

## Organización del código

| Clase | Responsabilidad |
|---|---|
| `ServidorWebSocket` | Transporte WebSocket y arranque del servidor |
| `ServidorChat`, `ManejadorConexion` | Transporte TCP, con un hilo por cliente (primera versión) |
| `ClienteConsola` | Cliente de terminal para probar la versión TCP |
| `SesionCliente` | Qué hacer con cada evento de un cliente, sin saber de red |
| `GestorConversaciones` | Quién está en cada conversación y reparto de mensajes |
| `UsuariosConectados` | Quién está en línea |
| `Conversacion`, `Mensaje` | Los datos de un chat privado y de un mensaje |
| `Protocolo`, `ProtocoloException` | Leer, validar y escribir el JSON |
| `RepositorioMensajes` | Interfaz de guardado, con versión en MongoDB y en memoria |

## Concurrencia

Varios hilos usan a la vez el mismo `GestorConversaciones`.

| Riesgo | Solución |
|---|---|
| Dos hilos cambian la lista de conectados | `ConcurrentHashMap` y conjuntos concurrentes |
| Dos clientes reciben los mensajes en distinto orden | `synchronized` por conversación al publicar |
| Un mensaje se repite o se pierde al entrar | Unirse y leer el historial, en ese mismo bloqueo |
| Dos hilos escriben a la vez al mismo cliente | `SesionCliente.enviar` es `synchronized` |
| Dos personas se abren chat a la vez y se duplica | `crearPrivada` es `synchronized` |
| Dos mensajes con el mismo id | UUID |

## Limitaciones

- No hay autenticación: cada uno entra con el nombre que escribe. Quien entre con
  el nombre de otra persona verá sus chats privados.
- `UNIDO` y `CONFIRMACION`, propuestos en el documento de diseño, no están
  implementados.
- Se guarda en MongoDB dentro del bloqueo de la conversación, así que una base
  de datos lenta retrasa los mensajes de esa conversación.
