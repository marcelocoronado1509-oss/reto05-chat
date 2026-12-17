package es.udit.chat;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.util.List;
import java.util.concurrent.CopyOnWriteArrayList;
import org.junit.jupiter.api.Test;

/** Chats privados, usuarios conectados y confirmaciones de lectura. */
class ChatPrivadoTest {

    private final MemoriaRepositorioMensajes repositorio = new MemoriaRepositorioMensajes();
    private final GestorConversaciones gestor = new GestorConversaciones(repositorio);

    /** Un cliente conectado, con lo que ha recibido. */
    private class Cliente {
        final List<String> bandeja = new CopyOnWriteArrayList<>();
        final SesionCliente sesion = new SesionCliente(gestor, bandeja::add);
        final String nombre;

        Cliente(String nombre) {
            this.nombre = nombre;
            sesion.procesar("{\"evento\":\"ENTRAR\",\"usuarioId\":\"" + nombre + "\"}");
        }

        void unirse(String id) {
            sesion.procesar("{\"evento\":\"UNIRSE\",\"conversacionId\":\"" + id
                    + "\",\"usuarioId\":\"" + nombre + "\"}");
        }

        void enviar(String id, String texto) {
            sesion.procesar("{\"evento\":\"ENVIAR\",\"conversacionId\":\"" + id
                    + "\",\"texto\":\"" + texto + "\"}");
        }

        void leer(String id, String hasta) {
            sesion.procesar("{\"evento\":\"LEIDO\",\"conversacionId\":\"" + id
                    + "\",\"hasta\":\"" + hasta + "\"}");
        }

        String ultimo() {
            return bandeja.get(bandeja.size() - 1);
        }
    }

    @Test
    void quienNoParticipaNoPuedeEntrarNiEscribirNiLeer() throws Exception {
        Cliente ana = new Cliente("ana");
        Cliente pedro = new Cliente("pedro");
        String id = gestor.crearPrivada("ana", List.of("luis")).id();
        ana.unirse(id);

        pedro.unirse(id);
        assertTrue(pedro.ultimo().contains("NO_PARTICIPANTE"));
        pedro.enviar(id, "hola");
        assertTrue(pedro.ultimo().contains("NO_PARTICIPANTE"));
        pedro.leer(id, "2026-11-30T10:00:00Z");
        assertTrue(pedro.ultimo().contains("NO_PARTICIPANTE"));

        ana.enviar(id, "secreto");
        assertTrue(ana.ultimo().contains("secreto"));
        assertFalse(String.join("", pedro.bandeja).contains("secreto"));
        // El servidor nunca le ha contado que ese chat existe.
        assertTrue(pedro.bandeja.stream()
                .filter(json -> json.contains("CONVERSACIONES"))
                .noneMatch(json -> json.contains(id)));
    }

    @Test
    void elInvitadoRecibeElChatAlMomentoOCuandoEntra() throws Exception {
        Cliente luis = new Cliente("luis");
        String id = gestor.crearPrivada("ana", List.of("luis", "marta")).id();
        assertTrue(luis.ultimo().contains(id));

        Cliente marta = new Cliente("marta"); // estaba desconectada
        assertTrue(marta.ultimo().contains(id));
    }

    @Test
    void crearDosVecesElMismoChatNoLoDuplica() throws Exception {
        Conversacion primera = gestor.crearPrivada("ana", List.of("luis"));
        Conversacion segunda = gestor.crearPrivada("luis", List.of("ana", "ana"));

        assertEquals(primera.id(), segunda.id());
        assertEquals(Conversacion.PRIVADA, primera.tipo());
    }

    @Test
    void noSePuedeCrearUnChatConUnoMismo() {
        assertThrows(ProtocoloException.class, () -> gestor.crearPrivada("ana", List.of("ana")));
    }

    @Test
    void nadieCambiaDeNombreAMitadDeLaConexion() throws Exception {
        String id = gestor.crearPrivada("ana", List.of("luis")).id();
        Cliente pedro = new Cliente("pedro");

        pedro.sesion.procesar("{\"evento\":\"UNIRSE\",\"conversacionId\":\"" + id
                + "\",\"usuarioId\":\"ana\"}");

        assertTrue(pedro.ultimo().contains("ERROR"));
        assertFalse(gestor.estaUnido(id, pedro.sesion));
    }

    @Test
    void laLecturaLlegaALosDemasYSaleEnElHistorial() {
        Cliente ana = new Cliente("ana");
        Cliente luis = new Cliente("luis");
        ana.unirse("con-general");
        luis.unirse("con-general");

        luis.leer("con-general", "2026-11-30T10:00:00Z");

        assertTrue(ana.ultimo().contains("LEIDO"));
        assertTrue(ana.ultimo().contains("\"usuarioId\":\"luis\""));
        Cliente marta = new Cliente("marta");
        marta.unirse("con-general");
        assertTrue(marta.ultimo().contains("\"lecturas\":{\"luis\":\"2026-11-30T10:00:00Z\"}"));
    }

    @Test
    void unaLecturaDelFuturoSeRecortaYUnaFechaMalaDaError() {
        Cliente ana = new Cliente("ana");
        ana.unirse("con-general");

        ana.leer("con-general", "2999-01-01T00:00:00Z");
        assertFalse(ana.ultimo().contains("2999"));
        ana.leer("con-general", "ayer");
        assertTrue(ana.ultimo().contains("FORMATO_INVALIDO"));
    }

    @Test
    void laListaDeConectadosSeActualizaAlEntrarYAlSalir() {
        Cliente ana = new Cliente("ana");
        Cliente luis = new Cliente("luis");
        assertTrue(ana.ultimo().contains("[\"ana\",\"luis\"]"));

        gestor.salirDeTodas(luis.sesion);
        assertTrue(ana.ultimo().contains("[\"ana\"]"));
    }
}
