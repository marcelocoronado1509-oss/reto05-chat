import 'package:flutter_test/flutter_test.dart';
import 'package:udit_chat/modelos/sala.dart';
import 'package:udit_chat/servicios/chat_servicio.dart';

import 'conexion_falsa.dart';

void main() {
  late ConexionFalsa conexion;
  late ChatServicio servicio;

  setUp(() async {
    conexion = ConexionFalsa();
    servicio = ChatServicio(conectar: (_) => conexion);
    servicio.entrar('Ana');
    await pumpEventQueue(); // deja que termine de conectarse
  });

  tearDown(() => servicio.dispose());

  Sala general() => servicio.salas.first;

  test('al conectarse se identifica y se une a las salas', () {
    expect(servicio.estado, EstadoConexion.conectado);
    expect(conexion.enviados.first, {'evento': 'ENTRAR', 'usuarioId': 'Ana'});
    expect(conexion.deTipo('UNIRSE').length, 3);
  });

  test('un mensaje recibido se añade a su sala y cuenta como no leído', () {
    conexion.llegaMensaje('con-clase', 'Luis', 'hola', '2026-12-17T18:00:00Z');

    final clase = servicio.salas[1];
    expect(clase.mensajes.single.texto, 'hola');
    expect(clase.sinLeer('Ana'), 1);
    expect(general().mensajes, isEmpty);
    expect(servicio.salasOrdenadas.first, clase);
  });

  test('no envía textos vacíos ni demasiado largos', () {
    expect(servicio.enviar(general(), '   '), isFalse);
    expect(servicio.enviar(general(), 'a' * 1001), isFalse);
    expect(servicio.enviar(general(), ' hola '), isTrue);
    expect(conexion.deTipo('ENVIAR').single['texto'], 'hola');
  });

  test('solo avisa de que ha leído si la sala está a la vista', () {
    conexion.llegaMensaje('con-general', 'Luis', 'a', '2026-12-17T18:00:00Z');
    expect(conexion.deTipo('LEIDO'), isEmpty);

    servicio.mostrar(general(), alFinal: true);

    expect(conexion.deTipo('LEIDO').single['hasta'], '2026-12-17T18:00:00Z');
    expect(general().sinLeer('Ana'), 0);
  });

  test('en segundo plano no marca como leído', () {
    servicio.mostrar(general(), alFinal: true);
    servicio.cambiarPrimerPlano(false);
    conexion.llegaMensaje('con-general', 'Luis', 'a', '2026-12-17T18:00:00Z');
    expect(conexion.deTipo('LEIDO'), isEmpty);

    servicio.cambiarPrimerPlano(true);
    expect(conexion.deTipo('LEIDO').length, 1);
  });

  test('las palomitas pasan a azul cuando lo lee otra persona', () {
    conexion.llegaMensaje('con-general', 'Ana', 'a', '2026-12-17T18:00:00Z');
    final mensaje = general().mensajes.single;

    void lee(String usuario, String hasta) => conexion.llega({
          'evento': 'LEIDO',
          'conversacionId': 'con-general',
          'usuarioId': usuario,
          'hasta': hasta,
        });

    lee('Ana', '2026-12-17T18:00:00Z'); // leerlo yo no cuenta
    expect(general().estaLeido(mensaje), isFalse);
    lee('Luis', '2026-12-17T17:59:59Z'); // leyó antes de este mensaje
    expect(general().estaLeido(mensaje), isFalse);
    lee('Luis', '2026-12-17T18:00:00Z');
    expect(general().estaLeido(mensaje), isTrue);
  });

  test('al crear un chat privado se une a él y pide abrirlo', () async {
    final abierto = servicio.creados.first;
    servicio.crearPrivado(['Luis']);
    conexion.llega({
      'evento': 'CONVERSACIONES',
      'conversaciones': [
        {
          'id': 'priv-1',
          'tipo': 'PRIVADA',
          'participantes': ['Ana', 'Luis'],
          'creadaEn': '2026-12-17T18:00:00Z',
        },
      ],
    });

    final sala = await abierto;
    expect(sala.nombre, 'Luis');
    expect(sala.esDeDos, isTrue);
    expect(conexion.deTipo('UNIRSE').last['conversacionId'], 'priv-1');
  });

  test('al salir se borra todo', () {
    servicio.salir();
    expect(servicio.dentro, isFalse);
    expect(servicio.salas, isEmpty);
  });
}
