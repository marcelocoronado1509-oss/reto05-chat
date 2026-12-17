import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:udit_chat/main.dart';
import 'package:udit_chat/servicios/chat_servicio.dart';
import 'package:udit_chat/widgets/palomitas.dart';

import 'conexion_falsa.dart';

void main() {
  late ConexionFalsa conexion;

  Future<void> entrar(WidgetTester tester) async {
    conexion = ConexionFalsa();
    await tester.pumpWidget(
        UditChatApp(servicio: ChatServicio(conectar: (_) => conexion)));
    await tester.enterText(find.byType(TextFormField), 'Ana');
    await tester.tap(find.text('Entrar al chat'));
    await tester.pumpAndSettle();
  }

  /// Un móvil: los chats se abren en otra pantalla.
  void usarMovil(WidgetTester tester) {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('sin nombre no se puede entrar', (tester) async {
    conexion = ConexionFalsa();
    await tester.pumpWidget(
        UditChatApp(servicio: ChatServicio(conectar: (_) => conexion)));
    await tester.tap(find.text('Entrar al chat'));
    await tester.pump();

    expect(find.text('Escribe tu nombre'), findsOneWidget);
    expect(conexion.enviados, isEmpty);
  });

  testWidgets('entrar, abrir una sala, enviar y ver el mensaje leído',
      (tester) async {
    usarMovil(tester);
    await entrar(tester);
    expect(find.text('En línea'), findsOneWidget);

    await tester.tap(find.text('General'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Hola a todos');
    await tester.pump();
    await tester.tap(find.byTooltip('Enviar'));
    expect(conexion.deTipo('ENVIAR').single['texto'], 'Hola a todos');

    conexion.llegaMensaje(
        'con-general', 'Ana', 'Hola a todos', '2026-12-17T18:00:00Z');
    await tester.pumpAndSettle();
    expect(find.text('Hola a todos'), findsOneWidget);
    expect(tester.widget<Palomitas>(find.byType(Palomitas)).leido, isFalse);

    conexion.llega({
      'evento': 'LEIDO',
      'conversacionId': 'con-general',
      'usuarioId': 'Luis',
      'hasta': '2026-12-17T18:00:00Z',
    });
    await tester.pumpAndSettle();
    expect(tester.widget<Palomitas>(find.byType(Palomitas)).leido, isTrue);
  });

  testWidgets('se elige a un usuario conectado para un chat privado',
      (tester) async {
    usarMovil(tester);
    await entrar(tester);
    conexion.llega({
      'evento': 'USUARIOS',
      'usuarios': ['Ana', 'Luis'],
    });
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Nuevo chat privado'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Luis'));
    await tester.pump();
    await tester.tap(find.text('Crear chat'));
    await tester.pumpAndSettle();

    expect(conexion.deTipo('CREAR').single['participantes'], ['Luis']);
  });
}
