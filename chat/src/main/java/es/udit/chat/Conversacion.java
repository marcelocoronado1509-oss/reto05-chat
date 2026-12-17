package es.udit.chat;

import java.util.List;

/**
 * Un chat privado (ver docs/diseno-chat.md, apartado 3.2). El servidor asigna
 * id y creadaEn. Solo los participantes pueden leerlo y escribir en él.
 * Las salas abiertas ("con-general"...) no necesitan guardarse: entra cualquiera.
 */
public record Conversacion(
        String id,
        String tipo,
        List<String> participantes,
        String creadaEn) {

    /** Chat entre dos personas. */
    public static final String PRIVADA = "PRIVADA";
    /** Chat privado entre tres o más personas. */
    public static final String GRUPO = "GRUPO";

    /** Por este prefijo se distingue un chat privado de una sala abierta. */
    public static final String PREFIJO = "priv-";

    public static boolean esPrivada(String conversacionId) {
        return conversacionId.startsWith(PREFIJO);
    }
}
