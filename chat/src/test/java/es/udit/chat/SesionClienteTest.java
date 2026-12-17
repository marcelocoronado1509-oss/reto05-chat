package es.udit.chat;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.util.ArrayList;
import java.util.List;
import org.junit.jupiter.api.Test;

/** Como SesionCliente no usa red, se prueba con una simple lista como "cliente". */
class SesionClienteTest {

    private static final String UNIRSE =
            "{\"evento\":\"UNIRSE\",\"conversacionId\":\"con-general\",\"usuarioId\":\"ana\"}";
    private static final String ENVIAR =
            "{\"evento\":\"ENVIAR\",\"conversacionId\":\"con-general\",\"texto\":\"Hola\"}";

    @Test
    void quienSeUneYEnviaRecibeSuMensajeConEmisorPuestoPorElServidor() {
        List<String> bandeja = new ArrayList<>();
        SesionCliente ana = new SesionCliente(new GestorConversaciones(), bandeja::add);

        ana.procesar(UNIRSE);
        ana.procesar(ENVIAR);

        assertEquals(2, bandeja.size());
        assertTrue(bandeja.get(0).contains("HISTORIAL"));
        assertTrue(bandeja.get(1).contains("\"emisorId\":\"ana\""));
    }

    @Test
    void enviarSinHaberseUnidoDaNoParticipante() {
        List<String> bandeja = new ArrayList<>();
        SesionCliente ana = new SesionCliente(new GestorConversaciones(), bandeja::add);

        ana.procesar(ENVIAR);

        assertEquals(1, bandeja.size());
        assertTrue(bandeja.get(0).contains("NO_PARTICIPANTE"));
    }

    @Test
    void unEventoDesconocidoDaFormatoInvalido() {
        List<String> bandeja = new ArrayList<>();
        SesionCliente ana = new SesionCliente(new GestorConversaciones(), bandeja::add);

        ana.procesar("{\"evento\":\"VOLAR\"}");

        assertTrue(bandeja.get(0).contains("FORMATO_INVALIDO"));
    }

    @Test
    void unFalloInesperadoDaErrorInternoSinContarDetalles() {
        List<String> bandeja = new ArrayList<>();
        // Un gestor "estropeado" que falla siempre que alguien publica.
        GestorConversaciones roto = new GestorConversaciones() {
            @Override
            public Mensaje publicar(String conversacionId, String emisorId, String texto) {
                throw new IllegalStateException("detalle secreto");
            }
        };
        SesionCliente ana = new SesionCliente(roto, bandeja::add);

        ana.procesar(UNIRSE);
        ana.procesar(ENVIAR);

        String error = bandeja.get(1);
        assertTrue(error.contains("ERROR_INTERNO"));
        assertFalse(error.contains("detalle secreto"));
    }
}
