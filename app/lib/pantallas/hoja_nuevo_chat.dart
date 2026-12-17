import 'package:flutter/material.dart';

import '../config.dart';
import '../servicios/chat_servicio.dart';
import '../widgets/avatar.dart';

/// Panel inferior para elegir con quién abrir un chat privado.
/// Devuelve los nombres elegidos, o null si se cierra sin crear nada.
class HojaNuevoChat extends StatefulWidget {
  const HojaNuevoChat({super.key, required this.servicio});

  final ChatServicio servicio;

  @override
  State<HojaNuevoChat> createState() => _HojaNuevoChatState();
}

class _HojaNuevoChatState extends State<HojaNuevoChat> {
  final _otro = TextEditingController();
  final _anadidos = <String>{}; // escritos a mano: pueden no estar conectados
  final _elegidos = <String>{};

  void _anadir() {
    final nombre = _otro.text.trim();
    if (nombre.isEmpty || nombre == widget.servicio.yo) return;
    setState(() {
      _anadidos.add(nombre);
      _elegidos.add(nombre);
      _otro.clear();
    });
  }

  @override
  void dispose() {
    _otro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      // viewInsets: lo que ocupa el teclado, para que no tape el panel
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: ListenableBuilder(
        listenable: widget.servicio,
        builder: (context, _) {
          final conectados = widget.servicio.conectados;
          // Alguien elegido que se desconecta sigue en la lista
          final personas = {..._anadidos, ...conectados, ..._elegidos}
            ..remove(widget.servicio.yo);
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Nuevo chat privado', style: tema.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                'Elige con quién quieres hablar. Si marcas a varias personas, '
                'será un grupo.',
                style: TextStyle(color: tema.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 8),
              if (personas.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Text(
                    'No hay nadie más conectado. Añade a alguien por su nombre.',
                    textAlign: TextAlign.center,
                  ),
                ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final nombre in personas)
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        secondary: Avatar(nombre, radio: 20),
                        title: Text(nombre,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(conectados.contains(nombre)
                            ? 'en línea'
                            : 'desconectado'),
                        value: _elegidos.contains(nombre),
                        onChanged: (marcado) => setState(() {
                          if (marcado ?? false) {
                            _elegidos.add(nombre);
                          } else {
                            _elegidos.remove(nombre);
                          }
                        }),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _otro,
                maxLength: maxNombre,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: 'Añadir por su nombre',
                  border: const OutlineInputBorder(),
                  counterText: '',
                  suffixIcon: IconButton(
                    tooltip: 'Añadir',
                    icon: const Icon(Icons.person_add_alt),
                    onPressed: _anadir,
                  ),
                ),
                onSubmitted: (_) => _anadir(),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _elegidos.isEmpty
                    ? null
                    : () => Navigator.of(context).pop({..._elegidos}),
                style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48)),
                child: const Text('Crear chat'),
              ),
            ],
          );
        },
      ),
    );
  }
}
