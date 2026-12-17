import 'package:flutter/material.dart';

import '../config.dart';
import '../servicios/chat_servicio.dart';

/// Primera pantalla: el usuario se identifica con un nombre.
class PantallaEntrada extends StatefulWidget {
  const PantallaEntrada({super.key, required this.servicio});

  final ChatServicio servicio;

  @override
  State<PantallaEntrada> createState() => _PantallaEntradaState();
}

class _PantallaEntradaState extends State<PantallaEntrada> {
  final _formulario = GlobalKey<FormState>();
  final _nombre = TextEditingController();

  void _entrar() {
    if (_formulario.currentState!.validate()) {
      widget.servicio.entrar(_nombre.text.trim());
    }
  }

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Form(
                key: _formulario,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: CircleAvatar(
                        radius: 54,
                        backgroundColor: tema.colorScheme.primary,
                        child: Icon(Icons.chat_outlined,
                            size: 52, color: tema.colorScheme.onPrimary),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      'UDIT Chat',
                      textAlign: TextAlign.center,
                      style: tema.textTheme.headlineMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Elige un nombre y empieza a hablar.',
                      textAlign: TextAlign.center,
                      style: tema.textTheme.bodyLarge?.copyWith(
                          color: tema.colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 28),
                    TextFormField(
                      controller: _nombre,
                      maxLength: maxNombre,
                      textInputAction: TextInputAction.go,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Tu nombre',
                        border: OutlineInputBorder(),
                        counterText: '',
                      ),
                      validator: (texto) =>
                          (texto ?? '').trim().isEmpty ? 'Escribe tu nombre' : null,
                      onFieldSubmitted: (_) => _entrar(),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _entrar,
                      style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(52)),
                      child: const Text('Entrar al chat'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
