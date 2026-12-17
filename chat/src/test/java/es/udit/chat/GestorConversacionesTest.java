package es.udit.chat;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.util.ArrayList;
import java.util.List;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.CopyOnWriteArrayList;
import java.util.concurrent.ThreadLocalRandom;
import org.junit.jupiter.api.Test;

class GestorConversacionesTest {

    /** Cliente falso: en vez de un socket, guarda en una lista lo que recibe. */
    private static class CanalFalso implements CanalCliente {
        final List<String> recibidos = new CopyOnWriteArrayList<>();

        @Override
        public void enviar(String json) {
            recibidos.add(json);
        }
    }

    /**
     * Cliente falso con una red irregular: tarda entre 0 y 2 ms en recibir. Sin
     * el synchronized de publicar(), los mensajes se adelantarían unos a otros.
     */
    private static class CanalLento extends CanalFalso {
        @Override
        public void enviar(String json) {
            try {
                Thread.sleep(ThreadLocalRandom.current().nextInt(3));
            } catch (InterruptedException e) {
                Thread.currentThread().interrupt();
            }
            super.enviar(json);
        }
    }

    @Test
    void elMensajeSoloLlegaAQuienEstaUnidoALaConversacion() {
        GestorConversaciones gestor = new GestorConversaciones();
        CanalFalso ana = new CanalFalso();
        CanalFalso luis = new CanalFalso();
        CanalFalso pedro = new CanalFalso();
        gestor.unir("con-general", ana);
        gestor.unir("con-general", luis);
        gestor.unir("con-otra", pedro); // pedro está en OTRA conversación

        gestor.publicar("con-general", "ana", "Hola");

        assertEquals(1, ana.recibidos.size());
        assertEquals(1, luis.recibidos.size());
        assertEquals(0, pedro.recibidos.size());
    }

    @Test
    void quienSaleYaNoRecibeMensajes() {
        GestorConversaciones gestor = new GestorConversaciones();
        CanalFalso ana = new CanalFalso();
        gestor.unir("con-general", ana);
        gestor.salir("con-general", ana);

        gestor.publicar("con-general", "luis", "Hola");

        assertEquals(0, ana.recibidos.size());
    }

    @Test
    void sabeSiUnClienteEstaUnido() {
        GestorConversaciones gestor = new GestorConversaciones();
        CanalFalso ana = new CanalFalso();

        assertFalse(gestor.estaUnido("con-general", ana));
        gestor.unir("con-general", ana);
        assertTrue(gestor.estaUnido("con-general", ana));
    }

    @Test
    void unClienteQueFallaNoImpideEntregarALosDemas() {
        GestorConversaciones gestor = new GestorConversaciones();
        CanalCliente roto = json -> {
            throw new RuntimeException("conexión caída");
        };
        CanalFalso luis = new CanalFalso();
        gestor.unir("con-general", roto);
        gestor.unir("con-general", luis);

        gestor.publicar("con-general", "ana", "Hola");

        assertEquals(1, luis.recibidos.size());
    }

    @Test
    void conMuchosHilosLosIdNuncaSeRepiten() throws InterruptedException {
        GestorConversaciones gestor = new GestorConversaciones();
        int hilos = 10;
        int mensajesPorHilo = 100;
        Set<String> ids = ConcurrentHashMap.newKeySet(); // un conjunto no admite repetidos

        List<Thread> lista = new ArrayList<>();
        for (int i = 0; i < hilos; i++) {
            Thread hilo = new Thread(() -> {
                for (int j = 0; j < mensajesPorHilo; j++) {
                    ids.add(gestor.publicar("con-general", "ana", "hola").id());
                }
            });
            lista.add(hilo);
            hilo.start(); // los 10 hilos publican AL MISMO TIEMPO
        }
        for (Thread hilo : lista) {
            hilo.join(); // esperamos a que todos terminen
        }

        // Si algún id se hubiera repetido, el conjunto tendría menos de 1000.
        assertEquals(hilos * mensajesPorHilo, ids.size());
    }

    @Test
    void conMuchosHilosTodosRecibenLosMensajesEnElMismoOrden() throws InterruptedException {
        GestorConversaciones gestor = new GestorConversaciones();
        CanalFalso ana = new CanalLento();
        CanalFalso luis = new CanalLento();
        gestor.unir("con-general", ana);
        gestor.unir("con-general", luis);

        List<Thread> lista = new ArrayList<>();
        for (int i = 0; i < 10; i++) {
            Thread hilo = new Thread(() -> {
                for (int j = 0; j < 10; j++) {
                    gestor.publicar("con-general", "pedro", "hola");
                }
            });
            lista.add(hilo);
            hilo.start();
        }
        for (Thread hilo : lista) {
            hilo.join();
        }

        assertEquals(100, ana.recibidos.size());
        assertEquals(ana.recibidos, luis.recibidos); // mismos mensajes Y mismo orden
    }

    @Test
    void siLaBaseDeDatosFallaElChatSigueFuncionando() {
        RepositorioMensajes caido = new MemoriaRepositorioMensajes() {
            @Override
            public void guardar(Mensaje mensaje) {
                throw new RuntimeException("base de datos caída");
            }

            @Override
            public List<Mensaje> ultimos(String conversacionId, int limite) {
                throw new RuntimeException("base de datos caída");
            }
        };
        GestorConversaciones gestor = new GestorConversaciones(caido);
        CanalFalso ana = new CanalFalso();

        gestor.unirConHistorial("con-general", ana); // historial vacío, sin excepción
        gestor.publicar("con-general", "luis", "Hola");

        assertEquals(2, ana.recibidos.size());
        assertTrue(ana.recibidos.get(1).contains("Hola"));
    }
}
