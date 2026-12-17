package es.udit.chat;

import java.util.Collection;
import java.util.HashSet;
import java.util.Map;
import java.util.Set;
import java.util.TreeMap;

/**
 * Sabe qué usuarios están conectados ahora mismo y avisa a todos cuando cambia.
 * Un usuario puede tener varias conexiones (dos pestañas, móvil y ordenador).
 *
 * Los métodos son synchronized: así todos reciben las listas en el mismo orden
 * y nadie se queda con una lista antigua.
 */
public class UsuariosConectados {

    // nombre -> sus conexiones. TreeMap los mantiene en orden alfabético.
    private final Map<String, Set<CanalCliente>> conexiones = new TreeMap<>();

    public synchronized void entrar(String usuario, CanalCliente canal) {
        conexiones.computeIfAbsent(usuario, u -> new HashSet<>()).add(canal);
        avisarATodos();
    }

    public synchronized void salir(CanalCliente canal) {
        boolean estaba = false;
        for (Set<CanalCliente> canales : conexiones.values()) {
            estaba |= canales.remove(canal);
        }
        // Quien ya no tiene ninguna conexión abierta deja de estar en la lista.
        conexiones.values().removeIf(Set::isEmpty);
        if (estaba) {
            avisarATodos();
        }
    }

    /** Envía un JSON a estos usuarios. Los que no están conectados se ignoran. */
    public synchronized void enviarA(Collection<String> usuarios, String json) {
        for (String usuario : usuarios) {
            for (CanalCliente canal : conexiones.getOrDefault(usuario, Set.of())) {
                try {
                    canal.enviar(json);
                } catch (RuntimeException e) {
                    // Si un cliente falla, los demás deben recibirlo igual.
                    System.err.println("No se pudo enviar a un cliente: " + e.getMessage());
                }
            }
        }
    }

    private void avisarATodos() {
        enviarA(conexiones.keySet(), Protocolo.usuariosJson(conexiones.keySet()));
    }
}
