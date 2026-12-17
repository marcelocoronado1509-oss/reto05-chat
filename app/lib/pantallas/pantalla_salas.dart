import 'dart:async';

import 'package:flutter/material.dart';

import '../modelos/sala.dart';
import '../servicios/chat_servicio.dart';
import '../utilidades.dart';
import '../widgets/avatar.dart';
import '../widgets/palomitas.dart';
import '../widgets/titulo_con_estado.dart';
import 'hoja_nuevo_chat.dart';
import 'pantalla_chat.dart';

/// La lista de conversaciones. En un móvil, cada chat se abre en otra
/// pantalla; si hay sitio (tableta o web), se ve al lado de la lista.
class PantallaSalas extends StatefulWidget {
  const PantallaSalas({super.key, required this.servicio});

  final ChatServicio servicio;

  @override
  State<PantallaSalas> createState() => _PantallaSalasState();
}

class _PantallaSalasState extends State<PantallaSalas> {
  static const _anchoDosPaneles = 760.0;

  Sala? _elegida;
  late final StreamSubscription<Sala> _creados;

  ChatServicio get _servicio => widget.servicio;

  @override
  void initState() {
    super.initState();
    _creados = _servicio.creados.listen(_abrir);
  }

  @override
  void dispose() {
    _creados.cancel();
    super.dispose();
  }

  void _abrir(Sala sala) {
    if (!mounted) return;
    if (MediaQuery.sizeOf(context).width >= _anchoDosPaneles) {
      setState(() => _elegida = sala);
      return;
    }
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => PantallaChat(servicio: _servicio, sala: sala),
    ));
  }

  Future<void> _nuevoChat() async {
    final personas = await showModalBottomSheet<Set<String>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => HojaNuevoChat(servicio: _servicio),
    );
    if (personas != null) _servicio.crearPrivado(personas);
  }

  @override
  Widget build(BuildContext context) {
    final ancho = MediaQuery.sizeOf(context).width >= _anchoDosPaneles;
    final elegida = _elegida;
    final lista = _lista(ancho);
    if (!ancho) return lista;
    return Row(
      children: [
        SizedBox(width: 340, child: lista),
        const VerticalDivider(width: 1, thickness: 1),
        Expanded(
          child: elegida == null
              ? const Scaffold(
                  body: Center(child: Text('Elige una conversación')))
              // La clave hace que cada sala tenga su propio estado
              : PantallaChat(
                  key: ValueKey(elegida.id),
                  servicio: _servicio,
                  sala: elegida,
                ),
        ),
      ],
    );
  }

  Widget _lista(bool marcarElegida) {
    return ListenableBuilder(
      listenable: _servicio,
      builder: (context, _) {
        final salas = _servicio.salasOrdenadas;
        return Scaffold(
          appBar: AppBar(
            titleSpacing: 16,
            title: Row(
              children: [
                Avatar(_servicio.yo, radio: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: TituloConEstado(
                    titulo: _servicio.yo,
                    estado: _servicio.estado.texto,
                    activo: _servicio.enLinea,
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Salir',
                icon: const Icon(Icons.logout),
                onPressed: _servicio.salir,
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton(
            tooltip: 'Nuevo chat privado',
            onPressed: _servicio.enLinea ? _nuevoChat : null,
            child: const Icon(Icons.edit_outlined),
          ),
          body: ListView.builder(
            padding: const EdgeInsets.only(top: 6, bottom: 88),
            itemCount: salas.length,
            itemBuilder: (context, i) => _Fila(
              sala: salas[i],
              yo: _servicio.yo,
              elegida: marcarElegida && salas[i] == _elegida,
              alPulsar: () => _abrir(salas[i]),
            ),
          ),
        );
      },
    );
  }
}

/// Una conversación en la lista: último mensaje, hora y mensajes sin leer.
class _Fila extends StatelessWidget {
  const _Fila({
    required this.sala,
    required this.yo,
    required this.elegida,
    required this.alPulsar,
  });

  final Sala sala;
  final String yo;
  final bool elegida;
  final VoidCallback alPulsar;

  String get _resumen {
    final ultimo = sala.ultimo;
    if (ultimo == null) {
      return sala.esPrivada ? 'Chat privado nuevo' : 'Sin mensajes';
    }
    if (ultimo.emisorId == yo) return 'Tú: ${ultimo.texto}';
    // En un chat de dos no hace falta repetir el nombre de la otra persona
    return sala.esDeDos ? ultimo.texto : '${ultimo.emisorId}: ${ultimo.texto}';
  }

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final ultimo = sala.ultimo;
    final sinLeer = sala.sinLeer(yo);
    return ListTile(
      selected: elegida,
      selectedTileColor: esquema.secondaryContainer,
      selectedColor: esquema.onSecondaryContainer,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: Avatar(sala.nombre, tono: sala.tono, radio: 26),
      title: Text(
        sala.nombre,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(_resumen, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: ultimo == null
          ? null
          : Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(hora(ultimo.fecha), style: const TextStyle(fontSize: 12)),
                const SizedBox(height: 6),
                if (sinLeer > 0)
                  Badge(
                    label: Text('$sinLeer'),
                    backgroundColor: esquema.primary,
                    textColor: esquema.onPrimary,
                  )
                else if (ultimo.emisorId == yo)
                  Palomitas(leido: sala.estaLeido(ultimo))
                else
                  const SizedBox(height: 12),
              ],
            ),
      onTap: alPulsar,
    );
  }
}
