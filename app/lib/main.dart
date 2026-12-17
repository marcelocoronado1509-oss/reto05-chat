import 'dart:async';

import 'package:flutter/material.dart';

import 'pantallas/pantalla_entrada.dart';
import 'pantallas/pantalla_salas.dart';
import 'servicios/chat_servicio.dart';
import 'servicios/conexion.dart';
import 'utilidades.dart';

void main() {
  runApp(UditChatApp(servicio: ChatServicio(conectar: ConexionWebSocket.new)));
}

/// La aplicación: define el tema y decide qué pantalla se ve.
class UditChatApp extends StatefulWidget {
  const UditChatApp({super.key, required this.servicio});

  final ChatServicio servicio;

  @override
  State<UditChatApp> createState() => _UditChatAppState();
}

class _UditChatAppState extends State<UditChatApp> {
  final _avisos = GlobalKey<ScaffoldMessengerState>();
  late final AppLifecycleListener _ciclo;
  late final StreamSubscription<String> _errores;

  @override
  void initState() {
    super.initState();
    _ciclo = AppLifecycleListener(
      onShow: () => widget.servicio.cambiarPrimerPlano(true),
      onHide: () => widget.servicio.cambiarPrimerPlano(false),
    );
    _errores = widget.servicio.errores.listen((texto) {
      _avisos.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(texto)));
    });
  }

  @override
  void dispose() {
    _ciclo.dispose();
    _errores.cancel();
    widget.servicio.dispose();
    super.dispose();
  }

  ThemeData _tema(Brightness brillo) => ThemeData(
        colorScheme: ColorScheme.fromSeed(
            seedColor: colorPrincipal, brightness: brillo),
      );

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'UDIT Chat',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: _avisos,
      theme: _tema(Brightness.light),
      darkTheme: _tema(Brightness.dark), // sigue el tema del móvil
      home: ListenableBuilder(
        listenable: widget.servicio,
        builder: (context, _) => widget.servicio.dentro
            ? PantallaSalas(servicio: widget.servicio)
            : PantallaEntrada(servicio: widget.servicio),
      ),
    );
  }
}
