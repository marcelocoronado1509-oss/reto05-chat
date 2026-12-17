package es.udit.chat;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.CopyOnWriteArrayList;

/**
 * Guarda los datos del chat en listas y mapas, en la memoria del programa. Se pierden
 * al apagar el servidor. Sirve para las pruebas y para arrancar sin MongoDB.
 */
public class MemoriaRepositorioMensajes implements RepositorioMensajes {

    // Lista segura para varios hilos (los mensajes llegan desde hilos distintos).
    private final List<Mensaje> mensajes = new CopyOnWriteArrayList<>();
    // conversacionId -> (usuarioId -> hasta cuándo ha leído)
    private final Map<String, Map<String, Instant>> lecturas = new ConcurrentHashMap<>();
    private final Map<String, Conversacion> conversaciones = new ConcurrentHashMap<>();

    @Override
    public void guardar(Mensaje mensaje) {
        mensajes.add(mensaje);
    }

    @Override
    public List<Mensaje> ultimos(String conversacionId, int limite) {
        List<Mensaje> deLaConversacion = new ArrayList<>();
        for (Mensaje m : mensajes) {
            if (m.conversacionId().equals(conversacionId)) {
                deLaConversacion.add(m);
            }
        }
        // Nos quedamos solo con los últimos "limite" mensajes.
        int desde = Math.max(0, deLaConversacion.size() - limite);
        return new ArrayList<>(deLaConversacion.subList(desde, deLaConversacion.size()));
    }

    @Override
    public void guardarLectura(String conversacionId, String usuarioId, Instant hasta) {
        lecturas.computeIfAbsent(conversacionId, id -> new ConcurrentHashMap<>())
                // merge es atómico: si ya había una fecha, se queda la más reciente.
                .merge(usuarioId, hasta, (antes, ahora) -> ahora.isAfter(antes) ? ahora : antes);
    }

    @Override
    public Map<String, Instant> lecturas(String conversacionId) {
        return Map.copyOf(lecturas.getOrDefault(conversacionId, Map.of()));
    }

    @Override
    public void guardarConversacion(Conversacion conversacion) {
        conversaciones.put(conversacion.id(), conversacion);
    }

    @Override
    public Optional<Conversacion> buscarConversacion(String id) {
        return Optional.ofNullable(conversaciones.get(id));
    }

    @Override
    public List<Conversacion> conversacionesDe(String usuarioId) {
        return conversaciones.values().stream()
                .filter(c -> c.participantes().contains(usuarioId))
                .toList();
    }
}
