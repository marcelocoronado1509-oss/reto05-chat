package es.udit.chat;

import java.util.function.Consumer;

/**
 * Representa a UN cliente conectado, sea cual sea el transporte (TCP o
 * WebSocket). Contiene la lógica del chat: qué hacer con cada evento.
 * NO sabe nada de sockets: para hablar con el cliente usa una función
 * "envio" que le da quien la crea.
 *
 * Implementa CanalCliente porque es lo que el gestor guarda en la lista
 * de unidos a cada conversación.
 */
public class SesionCliente implements CanalCliente {

    private final GestorConversaciones gestor;
    private final Consumer<String> envio; // "cómo escribirle a este cliente"

    // volatile: varios hilos pueden leer este valor, y así todos ven el último.
    // null hasta que el cliente dice quién es (con ENTRAR o con UNIRSE).
    private volatile String usuarioId;

    public SesionCliente(GestorConversaciones gestor, Consumer<String> envio) {
        this.gestor = gestor;
        this.envio = envio;
    }

    /** Procesa una línea que llegó del cliente. Es lo que antes hacía ManejadorConexion. */
    public void procesar(String linea) {
        try {
            String evento = Protocolo.leerEvento(linea);
            switch (evento) {
                case Protocolo.UNIRSE -> manejarUnirse(linea);
                case Protocolo.ENVIAR -> manejarEnviar(linea);
                case Protocolo.ENTRAR -> manejarEntrar(linea);
                case Protocolo.CREAR -> manejarCrear(linea);
                case Protocolo.LEIDO -> manejarLeido(linea);
                default -> throw new ProtocoloException(
                        Protocolo.FORMATO_INVALIDO, "Evento desconocido: " + evento);
            }
        } catch (ProtocoloException e) {
            // Si el mensaje es inválido, se lo decimos SOLO a quien lo envió.
            enviar(Protocolo.errorJson(e.getCodigo(), e.getMessage()));
        } catch (RuntimeException e) {
            // Fallo inesperado: el detalle se queda en el log del servidor. Al
            // cliente solo le decimos que algo falló, sin datos internos.
            System.err.println("Error interno: " + e);
            enviar(Protocolo.errorJson(Protocolo.ERROR_INTERNO, "Error interno del servidor"));
        }
    }

    private void manejarUnirse(String linea) throws ProtocoloException {
        Protocolo.Unirse unirse = Protocolo.leerUnirse(linea);
        identificar(unirse.usuarioId());
        gestor.comprobarAcceso(unirse.conversacionId(), usuarioId);
        // Al entrar, el cliente recibe los últimos mensajes de la conversación.
        gestor.unirConHistorial(unirse.conversacionId(), this);
        System.out.println(usuarioId + " se unió a " + unirse.conversacionId());
    }

    private void manejarEnviar(String linea) throws ProtocoloException {
        Protocolo.Enviar enviar = Protocolo.leerEnviar(linea);
        if (!gestor.estaUnido(enviar.conversacionId(), this)) {
            throw new ProtocoloException(Protocolo.NO_PARTICIPANTE,
                    "No perteneces a la conversación " + enviar.conversacionId());
        }
        // El emisor lo pone el SERVIDOR (quien se unió), no el cliente.
        gestor.publicar(enviar.conversacionId(), usuarioId, enviar.texto());
    }

    private void manejarEntrar(String linea) throws ProtocoloException {
        identificar(Protocolo.leerEntrar(linea).usuarioId());
        gestor.entrar(usuarioId, this);
    }

    private void manejarCrear(String linea) throws ProtocoloException {
        Protocolo.Crear crear = Protocolo.leerCrear(linea);
        if (usuarioId == null) {
            throw new ProtocoloException(Protocolo.FORMATO_INVALIDO, "Primero di quién eres con ENTRAR");
        }
        gestor.crearPrivada(usuarioId, crear.participantes());
    }

    private void manejarLeido(String linea) throws ProtocoloException {
        Protocolo.Leido leido = Protocolo.leerLeido(linea);
        if (!gestor.estaUnido(leido.conversacionId(), this)) {
            throw new ProtocoloException(Protocolo.NO_PARTICIPANTE,
                    "No perteneces a la conversación " + leido.conversacionId());
        }
        gestor.marcarLeido(leido.conversacionId(), usuarioId, leido.fecha());
    }

    /** El nombre se elige una vez por conexión: después no se puede cambiar. */
    private void identificar(String nombre) throws ProtocoloException {
        if (usuarioId != null && !usuarioId.equals(nombre)) {
            throw new ProtocoloException(Protocolo.FORMATO_INVALIDO, "Ya has entrado como " + usuarioId);
        }
        usuarioId = nombre;
    }

    /**
     * Envía un mensaje a este cliente. "synchronized" porque varios hilos
     * pueden llamarlo a la vez al repartir mensajes, y no queremos que dos
     * escrituras se mezclen en la misma conexión.
     */
    @Override
    public synchronized void enviar(String json) {
        envio.accept(json);
    }
}
