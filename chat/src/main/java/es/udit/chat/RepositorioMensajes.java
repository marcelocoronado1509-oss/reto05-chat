package es.udit.chat;

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.Optional;

/**
 * Dónde se guardan los mensajes, las lecturas y los chats privados. Es una interfaz: el gestor sabe QUÉ se
 * puede hacer (guardar y consultar), pero no DÓNDE se guarda (memoria,
 * MongoDB, MySQL...). Cambiar de base de datos no obliga a tocar el resto.
 */
public interface RepositorioMensajes {

    /** Guarda un mensaje. */
    void guardar(Mensaje mensaje);

    /** Los últimos mensajes de una conversación, del más antiguo al más reciente. */
    List<Mensaje> ultimos(String conversacionId, int limite);

    /** Anota que un usuario ha leído hasta ese momento. Nunca retrocede. */
    void guardarLectura(String conversacionId, String usuarioId, Instant hasta);

    /** Hasta cuándo ha leído cada usuario en una conversación (usuario -> fecha). */
    Map<String, Instant> lecturas(String conversacionId);

    /** Guarda un chat privado. */
    void guardarConversacion(Conversacion conversacion);

    /** Busca un chat privado por su id. */
    Optional<Conversacion> buscarConversacion(String id);

    /** Los chats privados en los que participa un usuario. */
    List<Conversacion> conversacionesDe(String usuarioId);
}