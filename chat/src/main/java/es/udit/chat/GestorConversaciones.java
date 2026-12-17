package es.udit.chat;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;

/**
 * Guarda quién está en cada conversación y reparte los mensajes.
 *
 * ES UN OBJETO COMPARTIDO: lo usan a la vez todos los hilos del servidor
 * (uno por cliente). Por eso usa estructuras seguras para varios hilos.
 */
public class GestorConversaciones {

    /** Cuántos mensajes recibe un cliente al entrar en una conversación. */
    private static final int HISTORIAL_MAXIMO = 50;

    // conversacionId -> conjunto de clientes unidos a ella.
    // ConcurrentHashMap permite que varios hilos lean y modifiquen el mapa
    // a la vez sin corromperlo (con un HashMap normal NO sería seguro).
    private final Map<String, Set<CanalCliente>> conversaciones = new ConcurrentHashMap<>();

    // Dónde se guardan los mensajes (memoria o MongoDB): el gestor no lo sabe.
    private final RepositorioMensajes repositorio;

    /** Sin argumentos: guarda en memoria. Lo usan las pruebas y el servidor TCP. */
    public GestorConversaciones() {
        this(new MemoriaRepositorioMensajes());
    }

    public GestorConversaciones(RepositorioMensajes repositorio) {
        this.repositorio = repositorio;
    }

    /** Añade un cliente a una conversación (la crea si no existía). */
    public void unir(String conversacionId, CanalCliente canal) {
        unidosA(conversacionId).add(canal);
    }

    /**
     * Une al cliente y le envía los últimos mensajes, solo a ÉL.
     *
     * Las dos cosas van dentro del mismo bloqueo que usa publicar(): así nadie
     * publica "en medio" y el cliente no recibe un mensaje dos veces (una en el
     * historial y otra en directo) ni se pierde ninguno.
     */
    public void unirConHistorial(String conversacionId, CanalCliente canal) {
        Set<CanalCliente> unidos = unidosA(conversacionId);
        synchronized (unidos) {
            canal.enviar(Protocolo.historialJson(conversacionId, historial(conversacionId)));
            unidos.add(canal);
        }
    }

    /** Saca a un cliente de una conversación. */
    public void salir(String conversacionId, CanalCliente canal) {
        Set<CanalCliente> unidos = conversaciones.get(conversacionId);
        if (unidos != null) {
            unidos.remove(canal);
        }
    }

    /** Saca a un cliente de TODAS las conversaciones (cuando se desconecta). */
    public void salirDeTodas(CanalCliente canal) {
        for (Set<CanalCliente> unidos : conversaciones.values()) {
            unidos.remove(canal);
        }
    }

    /** ¿Está este cliente en la conversación? Sirve para el error NO_PARTICIPANTE. */
    public boolean estaUnido(String conversacionId, CanalCliente canal) {
        Set<CanalCliente> unidos = conversaciones.get(conversacionId);
        return unidos != null && unidos.contains(canal);
    }

    /**
     * Crea el mensaje, lo guarda y lo reparte a todos los unidos.
     * El SERVIDOR pone el id y la fecha, no el cliente.
     *
     * ID CON UUID: un contador volvería a 1 al reiniciar el servidor y
     * repetiría ids que ya están en la base de datos. Un UUID es único sin
     * necesidad de coordinar nada.
     *
     * ORDEN: el bloqueo "synchronized" hace que los mensajes de una misma
     * conversación se publiquen de uno en uno, y por eso todos los clientes los
     * reciben en el mismo orden. El bloqueo es POR CONVERSACIÓN: dos
     * conversaciones distintas no se esperan entre sí.
     *
     * LIMITACIÓN CONOCIDA: guardar en MongoDB se hace dentro del bloqueo, así
     * que una base de datos lenta retrasa a esa conversación.
     */
    public Mensaje publicar(String conversacionId, String emisorId, String texto) {
        Set<CanalCliente> unidos = unidosA(conversacionId);
        synchronized (unidos) {
            Mensaje mensaje = new Mensaje(
                    "msg-" + UUID.randomUUID(),
                    conversacionId,
                    emisorId,
                    texto,
                    // MongoDB guarda milisegundos: recortamos para que la fecha sea
                    // la misma en directo y en el historial.
                    Instant.now().truncatedTo(ChronoUnit.MILLIS).toString());

            guardar(mensaje);
            repartir(Protocolo.mensajeJson(mensaje), unidos);
            return mensaje;
        }
    }

    /** Si la base de datos falla, lo anotamos pero el chat sigue en tiempo real. */
    private void guardar(Mensaje mensaje) {
        try {
            repositorio.guardar(mensaje);
        } catch (RuntimeException e) {
            System.err.println("No se pudo guardar el mensaje: " + e.getMessage());
        }
    }

    /** Envía el mismo JSON a todos. Si un cliente falla, los demás lo reciben igual. */
    private void repartir(String json, Set<CanalCliente> unidos) {
        for (CanalCliente canal : unidos) {
            try {
                canal.enviar(json);
            } catch (RuntimeException e) {
                System.err.println("No se pudo enviar a un cliente: " + e.getMessage());
            }
        }
    }

    /** Los últimos mensajes de una conversación (vacío si la base de datos falla). */
    public List<Mensaje> historial(String conversacionId) {
        try {
            return repositorio.ultimos(conversacionId, HISTORIAL_MAXIMO);
        } catch (RuntimeException e) {
            System.err.println("No se pudo leer el historial: " + e.getMessage());
            return List.of();
        }
    }

    /**
     * Los clientes unidos a una conversación. Si no existe, la crea.
     * computeIfAbsent es atómico: aunque dos hilos la pidan a la vez, solo se
     * crea UN conjunto, que además sirve de "llave" para synchronized.
     */
    private Set<CanalCliente> unidosA(String conversacionId) {
        return conversaciones.computeIfAbsent(conversacionId, id -> ConcurrentHashMap.newKeySet());
    }
}
