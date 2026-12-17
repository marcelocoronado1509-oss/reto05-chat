package es.udit.chat;

import static org.junit.jupiter.api.Assertions.assertEquals;

import java.time.Instant;
import java.util.List;
import org.junit.jupiter.api.Test;

/** Reglas del historial: solo una conversación, los últimos N y en orden. */
class MemoriaRepositorioMensajesTest {

    private static Mensaje mensaje(String id, String conversacionId) {
        return new Mensaje(id, conversacionId, "ana", "Hola", "2026-11-30T10:00:00Z");
    }

    @Test
    void devuelveSoloLosUltimosYDelMasAntiguoAlMasReciente() {
        MemoriaRepositorioMensajes repositorio = new MemoriaRepositorioMensajes();
        repositorio.guardar(mensaje("1", "con-general"));
        repositorio.guardar(mensaje("2", "con-general"));
        repositorio.guardar(mensaje("3", "con-general"));

        List<String> ids = repositorio.ultimos("con-general", 2).stream().map(Mensaje::id).toList();

        assertEquals(List.of("2", "3"), ids);
    }

    @Test
    void noMezclaConversaciones() {
        MemoriaRepositorioMensajes repositorio = new MemoriaRepositorioMensajes();
        repositorio.guardar(mensaje("1", "con-general"));
        repositorio.guardar(mensaje("2", "con-otra"));

        assertEquals(1, repositorio.ultimos("con-general", 50).size());
    }

    @Test
    void unaLecturaNuncaRetrocede() {
        MemoriaRepositorioMensajes repositorio = new MemoriaRepositorioMensajes();
        Instant tarde = Instant.parse("2026-11-30T10:00:00Z");
        repositorio.guardarLectura("con-general", "ana", tarde);
        repositorio.guardarLectura("con-general", "ana", tarde.minusSeconds(60));

        assertEquals(tarde, repositorio.lecturas("con-general").get("ana"));
    }
}
