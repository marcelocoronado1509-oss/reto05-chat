import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config.dart';
import '../modelos/sala.dart';
import '../servicios/chat_servicio.dart';
import '../utilidades.dart';
import '../widgets/avatar.dart';
import '../widgets/burbuja.dart';
import '../widgets/fondo_chat.dart';
import '../widgets/titulo_con_estado.dart';

/// Una conversación: los mensajes y el campo para escribir.
class PantallaChat extends StatefulWidget {
  const PantallaChat({super.key, required this.servicio, required this.sala});

  final ChatServicio servicio;
  final Sala sala;

  @override
  State<PantallaChat> createState() => _PantallaChatState();
}

class _PantallaChatState extends State<PantallaChat> {
  final _texto = TextEditingController();
  final _scroll = ScrollController();
  late final FocusNode _foco;
  bool _alFinal = true;

  ChatServicio get _servicio => widget.servicio;
  Sala get _sala => widget.sala;

  @override
  void initState() {
    super.initState();
    _foco = FocusNode(onKeyEvent: _alPulsarTecla);
    _scroll.addListener(_alMoverse);
    // Después del primer dibujo: no se puede avisar de cambios mientras se
    // está construyendo la pantalla.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _servicio.mostrar(_sala, alFinal: true);
    });
  }

  @override
  void dispose() {
    _servicio.ocultar(_sala);
    _texto.dispose();
    _scroll.dispose();
    _foco.dispose();
    super.dispose();
  }

  void _alMoverse() {
    // La lista está al revés (reverse: true): 0 es el último mensaje
    final alFinal = _scroll.offset < 80;
    if (alFinal == _alFinal) return;
    setState(() => _alFinal = alFinal);
    _servicio.mostrar(_sala, alFinal: alFinal);
  }

  /// Con teclado físico, Intro envía y Mayús + Intro salta de línea.
  KeyEventResult _alPulsarTecla(FocusNode nodo, KeyEvent evento) {
    final intro = evento.logicalKey == LogicalKeyboardKey.enter;
    if (!intro || HardwareKeyboard.instance.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    if (evento is KeyDownEvent) _enviar();
    return KeyEventResult.handled;
  }

  void _enviar() {
    if (!_servicio.enviar(_sala, _texto.text)) return;
    _texto.clear();
    _bajar();
  }

  void _bajar() {
    if (!_scroll.hasClients) return;
    _scroll.animateTo(0,
        duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  }

  String get _informacion {
    if (_sala.esDeDos) {
      return _servicio.conectados.contains(_sala.otros!.first)
          ? 'en línea'
          : 'desconectado';
    }
    if (_sala.esPrivada) {
      return 'Grupo privado, ${_sala.otros!.length + 1} personas';
    }
    return 'Sala abierta, ${_servicio.conectados.length} en línea';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _servicio,
      builder: (context, _) {
        final informacion =
            _servicio.enLinea ? _informacion : _servicio.estado.texto;
        return Scaffold(
          appBar: AppBar(
            titleSpacing: Navigator.of(context).canPop() ? 0 : 16,
            title: Row(
              children: [
                Avatar(_sala.nombre, tono: _sala.tono, radio: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: TituloConEstado(
                    titulo: _sala.nombre,
                    estado: informacion,
                    activo: informacion == 'en línea',
                  ),
                ),
              ],
            ),
          ),
          body: Column(
            children: [
              Expanded(child: FondoChat(child: _mensajes())),
              _redactar(),
            ],
          ),
        );
      },
    );
  }

  Widget _mensajes() {
    final mensajes = _sala.mensajes;
    if (mensajes.isEmpty) {
      return Center(
        child: _Aviso(_sala.esPrivada
            ? 'Chat privado. Solo lo ven sus participantes.'
            : 'Aún no hay mensajes. Escribe el primero.'),
      );
    }
    final sinLeer = _sala.sinLeer(_servicio.yo);
    return Stack(
      children: [
        ListView.builder(
          controller: _scroll,
          reverse: true, // anclada abajo: siempre se ve lo más reciente
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
          itemCount: mensajes.length,
          itemBuilder: (context, i) => _mensaje(mensajes.length - 1 - i),
        ),
        if (!_alFinal)
          Positioned(
            right: 14,
            bottom: 14,
            child: Badge(
              isLabelVisible: sinLeer > 0,
              label: Text('$sinLeer'),
              child: FloatingActionButton.small(
                heroTag: null,
                tooltip: 'Ir al último mensaje',
                onPressed: _bajar,
                child: const Icon(Icons.keyboard_arrow_down),
              ),
            ),
          ),
      ],
    );
  }

  Widget _mensaje(int i) {
    final mensajes = _sala.mensajes;
    final mensaje = mensajes[i];
    final anterior = i > 0 ? mensajes[i - 1] : null;
    final siguiente = i + 1 < mensajes.length ? mensajes[i + 1] : null;
    final cambiaDia =
        anterior == null || dia(anterior.fecha) != dia(mensaje.fecha);
    final burbuja = Burbuja(
      key: ValueKey(mensaje.id),
      mensaje: mensaje,
      mio: mensaje.emisorId == _servicio.yo,
      leido: _sala.estaLeido(mensaje),
      primero: cambiaDia || anterior.emisorId != mensaje.emisorId,
      ultimo: siguiente == null ||
          siguiente.emisorId != mensaje.emisorId ||
          dia(siguiente.fecha) != dia(mensaje.fecha),
      conNombre: !_sala.esDeDos,
    );
    if (!cambiaDia) return burbuja;
    return Column(
      children: [Center(child: _Aviso(dia(mensaje.fecha))), burbuja],
    );
  }

  Widget _redactar() {
    final esquema = Theme.of(context).colorScheme;
    return Material(
      color: esquema.surface,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: _texto,
                  focusNode: _foco,
                  minLines: 1,
                  maxLines: 5,
                  maxLength: maxTexto,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: 'Escribe un mensaje',
                    counterText: '',
                    filled: true,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 13),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              // Solo el botón se redibuja con cada letra, no toda la pantalla
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _texto,
                builder: (context, valor, _) => IconButton.filled(
                  tooltip: 'Enviar',
                  iconSize: 24,
                  onPressed: _servicio.enLinea && valor.text.trim().isNotEmpty
                      ? _enviar
                      : null,
                  icon: const Icon(Icons.arrow_upward),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Etiqueta centrada: el día o un aviso.
class _Aviso extends StatelessWidget {
  const _Aviso(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 24),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0x99283C46),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        texto,
        textAlign: TextAlign.center,
        style: const TextStyle(
            color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500),
      ),
    );
  }
}
