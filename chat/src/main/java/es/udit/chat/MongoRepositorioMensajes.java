package es.udit.chat;

import com.mongodb.ConnectionString;
import com.mongodb.MongoClientSettings;
import com.mongodb.client.MongoClient;
import com.mongodb.client.MongoClients;
import com.mongodb.client.MongoCollection;
import com.mongodb.client.MongoDatabase;
import com.mongodb.client.model.Filters;
import com.mongodb.client.model.Indexes;
import com.mongodb.client.model.Sorts;
import com.mongodb.client.model.UpdateOptions;
import com.mongodb.client.model.Updates;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Date;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.concurrent.TimeUnit;
import org.bson.Document;

/**
 * Guarda los datos en MongoDB (Atlas), en tres colecciones: "mensajes",
 * "lecturas" y "conversaciones". Es la única clase que conoce MongoDB.
 */
public class MongoRepositorioMensajes implements RepositorioMensajes, AutoCloseable {

    private final MongoClient cliente;
    private final MongoCollection<Document> coleccion;
    private final MongoCollection<Document> lecturas;
    private final MongoCollection<Document> conversaciones;

    public MongoRepositorioMensajes(String uri, String nombreBaseDatos) {
        MongoClientSettings ajustes = MongoClientSettings.builder()
                .applyConnectionString(new ConnectionString(uri))
                // En Render (plan gratuito) la CPU es muy pequeña y la primera
                // conexión puede tardar bastante: damos 30 s antes de rendirnos.
                .applyToClusterSettings(b -> b.serverSelectionTimeout(30, TimeUnit.SECONDS))
                .build();
        cliente = MongoClients.create(ajustes);
        MongoDatabase baseDatos = cliente.getDatabase(nombreBaseDatos);
        coleccion = baseDatos.getCollection("mensajes");
        lecturas = baseDatos.getCollection("lecturas");
        conversaciones = baseDatos.getCollection("conversaciones");

        // Un ÍNDICE hace rápida la búsqueda "mensajes de una conversación por fecha".
        // Además, esta orden obliga a conectar YA: si algo está mal (clave, IP
        // no permitida...) el servidor falla al arrancar y no cuando llega el primer mensaje.
        coleccion.createIndex(Indexes.ascending("conversacionId", "enviadoEn"));
        lecturas.createIndex(Indexes.ascending("conversacionId"));
        conversaciones.createIndex(Indexes.ascending("participantes"));
    }

    @Override
    public void guardar(Mensaje m) {
        Document documento = new Document("_id", m.id()) // el id del mensaje es la clave
                .append("conversacionId", m.conversacionId())
                .append("emisorId", m.emisorId())
                .append("texto", m.texto())
                // La fecha se guarda como fecha de verdad (tipo Date de Mongo),
                // no como texto: así se puede ordenar correctamente.
                .append("enviadoEn", Date.from(Instant.parse(m.enviadoEn())));
        coleccion.insertOne(documento);
    }

    @Override
    public List<Mensaje> ultimos(String conversacionId, int limite) {
        List<Mensaje> resultado = new ArrayList<>();
        // Pedimos los MÁS RECIENTES primero y solo "limite" de ellos...
        for (Document d : coleccion.find(Filters.eq("conversacionId", conversacionId))
                .sort(Sorts.descending("enviadoEn"))
                .limit(limite)) {
            resultado.add(new Mensaje(
                    d.getString("_id"),
                    d.getString("conversacionId"),
                    d.getString("emisorId"),
                    d.getString("texto"),
                    d.getDate("enviadoEn").toInstant().toString()));
        }
        // ...y les damos la vuelta para entregarlos del más antiguo al más reciente.
        Collections.reverse(resultado);
        return resultado;
    }

    @Override
    public void guardarLectura(String conversacionId, String usuarioId, Instant hasta) {
        // Un documento por usuario y conversación. "upsert" = si no existe, lo crea.
        // "max" solo cambia la fecha si la nueva es posterior: nunca retrocede.
        lecturas.updateOne(
                Filters.eq("_id", conversacionId + "|" + usuarioId),
                Updates.combine(
                        Updates.set("conversacionId", conversacionId),
                        Updates.set("usuarioId", usuarioId),
                        Updates.max("hasta", Date.from(hasta))),
                new UpdateOptions().upsert(true));
    }

    @Override
    public Map<String, Instant> lecturas(String conversacionId) {
        Map<String, Instant> resultado = new HashMap<>();
        for (Document d : lecturas.find(Filters.eq("conversacionId", conversacionId))) {
            resultado.put(d.getString("usuarioId"), d.getDate("hasta").toInstant());
        }
        return resultado;
    }

    @Override
    public void guardarConversacion(Conversacion c) {
        conversaciones.insertOne(new Document("_id", c.id())
                .append("tipo", c.tipo())
                .append("participantes", c.participantes())
                .append("creadaEn", Date.from(Instant.parse(c.creadaEn()))));
    }

    @Override
    public Optional<Conversacion> buscarConversacion(String id) {
        Document d = conversaciones.find(Filters.eq("_id", id)).first();
        return d == null ? Optional.empty() : Optional.of(aConversacion(d));
    }

    @Override
    public List<Conversacion> conversacionesDe(String usuarioId) {
        List<Conversacion> resultado = new ArrayList<>();
        // "participantes" es una lista: eq busca los documentos que la CONTIENEN.
        for (Document d : conversaciones.find(Filters.eq("participantes", usuarioId))) {
            resultado.add(aConversacion(d));
        }
        return resultado;
    }

    private static Conversacion aConversacion(Document d) {
        return new Conversacion(
                d.getString("_id"),
                d.getString("tipo"),
                d.getList("participantes", String.class),
                d.getDate("creadaEn").toInstant().toString());
    }

    @Override
    public void close() {
        cliente.close();
    }
}
