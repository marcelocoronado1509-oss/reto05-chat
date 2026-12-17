package es.udit.chat;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.net.URI;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.BlockingQueue;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.LinkedBlockingQueue;
import java.util.concurrent.TimeUnit;
import org.java_websocket.client.WebSocketClient;
import org.java_websocket.handshake.ServerHandshake;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

/**
 * Prueba de integración: arranca el servidor DE VERDAD y conecta varios
 * clientes por la red. Guarda en memoria, así no necesita MongoDB.
 */
class ServidorWebSocketTest {

    private static final long ESPERA_SEGUNDOS = 5;

    private ServidorWebSocket servidor;
    private final List<ClientePrueba> clientes = new ArrayList<>();

    /** Cliente WebSocket que guarda en una cola lo que recibe. */
    private static class ClientePrueba extends WebSocketClient {
        private final BlockingQueue<String> recibidos = new LinkedBlockingQueue<>();

        ClientePrueba(int puerto) {
            super(URI.create("ws://localhost:" + puerto));
        }

        @Override
        public void onOpen(ServerHandshake handshake) { }

        @Override
        public void onMessage(String json) {
            recibidos.add(json);
        }

        @Override
        public void onClose(int codigo, String motivo, boolean remoto) { }

        @Override
        public void onError(Exception e) { }

        /** Espera el siguiente mensaje; si no llega a tiempo, la prueba falla. */
        String siguiente() throws InterruptedException {
            String json = recibidos.poll(ESPERA_SEGUNDOS, TimeUnit.SECONDS);
            assertNotNull(json, "El servidor no ha respondido a tiempo");
            return json;
        }

        void decir(String texto) {
            send("{\"evento\":\"ENVIAR\",\"conversacionId\":\"con-general\",\"texto\":\"" + texto + "\"}");
        }
    }

    @BeforeEach
    void arrancar() throws InterruptedException {
        CountDownLatch listo = new CountDownLatch(1);
        // Puerto 0 = "el que esté libre": no choca con un servidor ya abierto.
        servidor = new ServidorWebSocket(0, new MemoriaRepositorioMensajes()) {
            @Override
            public void onStart() {
                listo.countDown();
            }
        };
        servidor.start();
        assertTrue(listo.await(ESPERA_SEGUNDOS, TimeUnit.SECONDS), "El servidor no arranca");
    }

    @AfterEach
    void parar() throws InterruptedException {
        for (ClientePrueba cliente : clientes) {
            cliente.closeBlocking();
        }
        servidor.stop(1000);
    }

    private ClientePrueba conectar() throws InterruptedException {
        ClientePrueba cliente = new ClientePrueba(servidor.getPort());
        assertTrue(cliente.connectBlocking(ESPERA_SEGUNDOS, TimeUnit.SECONDS));
        clientes.add(cliente);
        return cliente;
    }

    /** Conecta, se une y devuelve el cliente con el HISTORIAL aún sin leer. */
    private ClientePrueba entrar(String nombre) throws InterruptedException {
        ClientePrueba cliente = conectar();
        cliente.send("{\"evento\":\"UNIRSE\",\"conversacionId\":\"con-general\",\"usuarioId\":\"" + nombre + "\"}");
        return cliente;
    }

    @Test
    void elMensajeDeUnClienteLlegaATodosLosConectados() throws Exception {
        List<ClientePrueba> todos = List.of(entrar("ana"), entrar("luis"), entrar("marta"));
        for (ClientePrueba cliente : todos) {
            assertEquals("HISTORIAL", Protocolo.leerEvento(cliente.siguiente()));
        }

        todos.get(0).decir("Hola a todos");

        for (ClientePrueba cliente : todos) {
            String json = cliente.siguiente();
            assertEquals("MENSAJE", Protocolo.leerEvento(json));
            assertTrue(json.contains("\"emisorId\":\"ana\""));
            assertTrue(json.contains("Hola a todos"));
        }
    }

    @Test
    void quienEntraDespuesRecibeElHistorial() throws Exception {
        ClientePrueba ana = entrar("ana");
        ana.siguiente(); // su historial, vacío
        ana.decir("Mensaje anterior");
        ana.siguiente(); // ya está guardado y repartido

        String historial = entrar("luis").siguiente();

        assertEquals("HISTORIAL", Protocolo.leerEvento(historial));
        assertTrue(historial.contains("Mensaje anterior"));
    }

    @Test
    void siUnClienteSeVaLosDemasSiguenChateando() throws Exception {
        ClientePrueba ana = entrar("ana");
        ClientePrueba luis = entrar("luis");
        ana.siguiente();
        luis.siguiente();

        luis.closeBlocking();
        ana.decir("Sigo aquí");

        assertTrue(ana.siguiente().contains("Sigo aquí"));
    }

    @Test
    void unMensajeInvalidoDaErrorYNoCortaLaConexion() throws Exception {
        ClientePrueba ana = conectar();

        ana.send("esto no es json {");
        assertTrue(ana.siguiente().contains("FORMATO_INVALIDO"));

        ana.decir("sin unirme");
        assertTrue(ana.siguiente().contains("NO_PARTICIPANTE"));
    }
}
