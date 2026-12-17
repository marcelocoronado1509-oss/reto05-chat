package es.udit.chat;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.LinkedHashSet;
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

    private final UsuariosConectados conectados = new UsuariosConectados();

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
            canal.enviar(Protocolo.historialJson(
                    conversacionId, historial(conversacionId), lecturas(conversacionId)));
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
        conectados.salir(canal);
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
                    ahora().toString());

            guardar(mensaje);
            repartir(Protocolo.mensajeJson(mensaje), unidos);
            return mensaje;
        }
    }

    // ------------------------------------------------------------------
    // Usuarios conectados y chats privados
    // ------------------------------------------------------------------

    /** Un usuario se conecta: avisamos a todos y le enviamos SUS chats privados. */
    public void entrar(String usuarioId, CanalCliente canal) {
        conectados.entrar(usuarioId, canal);
        List<Conversacion> privadas;
        try {
            privadas = repositorio.conversacionesDe(usuarioId);
        } catch (RuntimeException e) {
            System.err.println("No se pudieron leer los chats privados: " + e.getMessage());
            privadas = List.of();
        }
        canal.enviar(Protocolo.conversacionesJson(privadas));
    }

    /**
     * Crea un chat privado y avisa a los participantes conectados. Los demás lo
     * recibirán cuando entren.
     *
     * synchronized: si dos personas se abren chat a la vez, la segunda encuentra
     * el que acaba de crear la primera y no se duplica.
     */
    public synchronized Conversacion crearPrivada(String creador, List<String> invitados)
            throws ProtocoloException {
        // Un conjunto quita los nombres repetidos, incluido el del creador.
        Set<String> participantes = new LinkedHashSet<>();
        participantes.add(creador);
        participantes.addAll(invitados);
        if (participantes.size() < 2) {
            throw new ProtocoloException(Protocolo.FORMATO_INVALIDO, "Elige al menos a otra persona");
        }
        if (participantes.size() > Protocolo.MAX_PARTICIPANTES) {
            throw new ProtocoloException(Protocolo.FORMATO_INVALIDO,
                    "Un chat admite " + Protocolo.MAX_PARTICIPANTES + " personas como máximo");
        }

        Conversacion conversacion = null;
        for (Conversacion c : repositorio.conversacionesDe(creador)) {
            if (Set.copyOf(c.participantes()).equals(participantes)) {
                conversacion = c; // ya existía un chat con esas mismas personas
            }
        }
        if (conversacion == null) {
            conversacion = new Conversacion(
                    Conversacion.PREFIJO + UUID.randomUUID(),
                    participantes.size() == 2 ? Conversacion.PRIVADA : Conversacion.GRUPO,
                    new ArrayList<>(participantes),
                    ahora().toString());
            repositorio.guardarConversacion(conversacion);
        }
        conectados.enviarA(participantes, Protocolo.conversacionesJson(List.of(conversacion)));
        return conversacion;
    }

    /**
     * En las salas abiertas entra cualquiera. En un chat privado, solo sus
     * participantes. Si la base de datos falla, la excepción impide entrar:
     * ante la duda, un chat privado se queda cerrado.
     */
    public void comprobarAcceso(String conversacionId, String usuarioId) throws ProtocoloException {
        if (!Conversacion.esPrivada(conversacionId)) {
            return;
        }
        Conversacion conversacion = repositorio.buscarConversacion(conversacionId)
                .orElseThrow(() -> new ProtocoloException(
                        Protocolo.CONVERSACION_NO_EXISTE, "Ese chat no existe"));
        if (!conversacion.participantes().contains(usuarioId)) {
            throw new ProtocoloException(Protocolo.NO_PARTICIPANTE, "No perteneces a ese chat");
        }
    }

    // ------------------------------------------------------------------
    // Confirmaciones de lectura
    // ------------------------------------------------------------------

    /** Anota hasta dónde ha leído un usuario y se lo cuenta a los demás. */
    public void marcarLeido(String conversacionId, String usuarioId, Instant hasta) {
        // Nadie puede haber leído mensajes del futuro.
        Instant limite = ahora();
        Instant leido = hasta.isAfter(limite) ? limite : hasta;
        Set<CanalCliente> unidos = unidosA(conversacionId);
        synchronized (unidos) {
            try {
                repositorio.guardarLectura(conversacionId, usuarioId, leido);
            } catch (RuntimeException e) {
                System.err.println("No se pudo guardar la lectura: " + e.getMessage());
            }
            repartir(Protocolo.leidoJson(conversacionId, usuarioId, leido), unidos);
        }
    }

    private Map<String, Instant> lecturas(String conversacionId) {
        try {
            return repositorio.lecturas(conversacionId);
        } catch (RuntimeException e) {
            System.err.println("No se pudieron leer las lecturas: " + e.getMessage());
            return Map.of();
        }
    }

    /**
     * La hora del servidor, en milisegundos: es lo que guarda MongoDB, y así la
     * fecha es la misma en directo y en el historial.
     */
    private static Instant ahora() {
        return Instant.now().truncatedTo(ChronoUnit.MILLIS);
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
