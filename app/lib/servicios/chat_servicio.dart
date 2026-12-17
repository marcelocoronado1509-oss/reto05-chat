import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../config.dart';
import '../modelos/mensaje.dart';
import '../modelos/sala.dart';
import 'conexion.dart';

enum EstadoConexion {
  desconectado(''),
  conectando('Conectando…'),
  despertando('Despertando el servidor…'),
  conectado('En línea'),
  reconectando('Sin conexión. Reintentando…');

  const EstadoConexion(this.texto);
  final String texto;
}

/// El estado del chat y su lógica: conexión, protocolo, salas y lecturas.
///
/// Es un ChangeNotifier: cuando algo cambia llama a notifyListeners() y las
/// pantallas que lo escuchan se vuelven a dibujar. No sabe nada de widgets.
class ChatServicio extends ChangeNotifier {
  ChatServicio({required Conector conectar}) : _conectar = conectar;

  final Conector _conectar;

  String yo = '';
  EstadoConexion estado = EstadoConexion.desconectado;
  List<Sala> salas = [];
  List<String> conectados = [];

  // Avisos puntuales: no son estado, son cosas que pasan una vez.
  final _errores = StreamController<String>.broadcast();
  final _creados = StreamController<Sala>.broadcast();
  Stream<String> get errores => _errores.stream;

  /// Emite el chat privado que acabo de crear, para abrirlo.
  Stream<Sala> get creados => _creados.stream;

  Conexion? _conexion;
  // Cada conexión lleva un número: así se ignora lo que llegue de una antigua.
  int _numero = 0;
  int _intentos = 0;
  Timer? _reintento;

  Sala? _visible;
  bool _alFinal = true;
  bool _enPrimerPlano = true;
  Set<String>? _esperando; // participantes del chat que acabo de pedir

  bool get dentro => estado != EstadoConexion.desconectado;
  bool get enLinea => estado == EstadoConexion.conectado;

  /// Las salas, con la actividad más reciente arriba.
  List<Sala> get salasOrdenadas {
    // Se añade la posición para que las que empatan no cambien de orden.
    final orden = salas.indexed.toList()
      ..sort((a, b) {
        final porFecha = b.$2.actividad.compareTo(a.$2.actividad);
        return porFecha != 0 ? porFecha : a.$1.compareTo(b.$1);
      });
    return [for (final (_, sala) in orden) sala];
  }

  // -------------------------------------------------------------------
  // CONEXIÓN
  // -------------------------------------------------------------------

  void entrar(String nombre) {
    yo = nombre;
    salas = [
      Sala.abierta('con-general', 'General', 268),
      Sala.abierta('con-clase', 'Clase de DAM', 18),
      Sala.abierta('con-descanso', 'Descanso', 165),
    ];
    _intentos = 0;
    _abrirConexion();
  }

  void salir() {
    _numero++; // lo que llegue de la conexión vieja ya no cuenta
    _reintento?.cancel();
    _conexion?.cerrar();
    _conexion = null;
    _visible = null;
    _esperando = null;
    salas = [];
    conectados = [];
    _ponerEstado(EstadoConexion.desconectado);
  }

  Future<void> _abrirConexion() async {
    final numero = ++_numero;
    _reintento?.cancel();
    _ponerEstado(_intentos == 0
        ? EstadoConexion.conectando
        : EstadoConexion.reconectando);

    // Render duerme el servicio gratuito: si tarda, explicamos por qué.
    final lento = Timer(const Duration(seconds: 4), () {
      if (numero == _numero) _ponerEstado(EstadoConexion.despertando);
    });

    final conexion = _conectar(Uri.parse(servidor));
    _conexion = conexion;
    try {
      await conexion.lista;
    } catch (_) {
      lento.cancel();
      _alCaerse(numero);
      return;
    }
    lento.cancel();
    if (numero != _numero) {
      conexion.cerrar(); // el usuario salió mientras esperábamos
      return;
    }

    _intentos = 0;
    conexion.entrada.listen(
      (texto) {
        if (numero == _numero) _recibir(texto);
      },
      onError: (_) {}, // después de un error siempre llega onDone
      onDone: () => _alCaerse(numero),
    );
    _ponerEstado(EstadoConexion.conectado);
    _mandar({'evento': 'ENTRAR', 'usuarioId': yo});
    salas.forEach(_unirse);
  }

  /// Reintenta esperando cada vez un poco más: 1, 2, 4... hasta 15 segundos.
  void _alCaerse(int numero) {
    if (numero != _numero) return;
    final espera = min(15, pow(2, min(_intentos, 4)).toInt());
    _intentos++;
    _ponerEstado(EstadoConexion.reconectando);
    _reintento = Timer(Duration(seconds: espera), _abrirConexion);
  }

  /// La app pasa a primer plano o a segundo plano.
  void cambiarPrimerPlano(bool enPrimerPlano) {
    _enPrimerPlano = enPrimerPlano;
    if (!enPrimerPlano || !dentro) return;
    if (_reintento?.isActive ?? false) {
      _abrirConexion(); // al volver no hacemos esperar al usuario
    } else if (_marcarLeido()) {
      notifyListeners();
    }
  }

  void _ponerEstado(EstadoConexion nuevo) {
    estado = nuevo;
    notifyListeners();
  }

  // -------------------------------------------------------------------
  // LO QUE ENVIAMOS
  // -------------------------------------------------------------------

  void _mandar(Map<String, dynamic> evento) =>
      _conexion?.enviar(jsonEncode(evento));

  void _unirse(Sala sala) => _mandar(
      {'evento': 'UNIRSE', 'conversacionId': sala.id, 'usuarioId': yo});

  /// Devuelve false si no se ha podido enviar, para no borrar lo escrito.
  bool enviar(Sala sala, String texto) {
    final limpio = texto.trim();
    if (!enLinea || limpio.isEmpty || limpio.length > maxTexto) return false;
    _mandar({'evento': 'ENVIAR', 'conversacionId': sala.id, 'texto': limpio});
    return true;
  }

  void crearPrivado(Iterable<String> personas) {
    if (!enLinea || personas.isEmpty) return;
    _esperando = personas.toSet();
    _mandar({'evento': 'CREAR', 'participantes': personas.toList()});
  }

  // -------------------------------------------------------------------
  // LO QUE RECIBIMOS
  // -------------------------------------------------------------------

  Sala? _buscar(Object? id) => salas.where((s) => s.id == id).firstOrNull;

  void _recibir(String texto) {
    final datos = jsonDecode(texto) as Map<String, dynamic>;
    switch (datos['evento']) {
      case 'HISTORIAL':
        final sala = _buscar(datos['conversacionId']);
        if (sala == null) return;
        sala.mensajes = [
          for (final m in datos['mensajes'] as List)
            Mensaje.desdeJson(m as Map<String, dynamic>),
        ];
        final lecturas = datos['lecturas'] as Map<String, dynamic>? ?? {};
        sala.lecturas = {
          for (final l in lecturas.entries)
            l.key: DateTime.parse(l.value as String),
        };
      case 'MENSAJE':
        final mensaje = datos['mensaje'] as Map<String, dynamic>;
        final sala = _buscar(mensaje['conversacionId']);
        sala?.mensajes.add(Mensaje.desdeJson(mensaje));
      case 'LEIDO': // alguien ha leído: sus palomitas pasan a azul
        final sala = _buscar(datos['conversacionId']);
        sala?.lecturas[datos['usuarioId'] as String] =
            DateTime.parse(datos['hasta'] as String);
      case 'USUARIOS':
        conectados = (datos['usuarios'] as List).cast<String>();
      case 'CONVERSACIONES':
        for (final c in datos['conversaciones'] as List) {
          _anadirPrivado(c as Map<String, dynamic>);
        }
      case 'ERROR':
        _errores.add(datos['mensaje'] as String);
    }
    _marcarLeido();
    notifyListeners();
  }

  void _anadirPrivado(Map<String, dynamic> json) {
    var sala = _buscar(json['id']);
    if (sala == null) {
      sala = Sala.privada(json, yo);
      salas.add(sala);
      _unirse(sala);
    }
    if (_esperando != null && setEquals(_esperando, sala.otros!.toSet())) {
      _esperando = null;
      _creados.add(sala);
    }
  }

  // -------------------------------------------------------------------
  // LECTURAS: dos palomitas grises = enviado, azules = leído
  // -------------------------------------------------------------------

  /// La pantalla del chat avisa de qué sala se ve y si se ve el último mensaje.
  void mostrar(Sala sala, {required bool alFinal}) {
    _visible = sala;
    _alFinal = alFinal;
    if (_marcarLeido()) notifyListeners();
  }

  void ocultar(Sala sala) {
    if (_visible == sala) _visible = null;
  }

  /// Avisa al servidor solo si el usuario está viendo el mensaje de verdad.
  bool _marcarLeido() {
    final sala = _visible;
    if (sala == null || !_alFinal || !_enPrimerPlano || !enLinea) return false;
    if (sala.sinLeer(yo) == 0) return false;
    final ultimo = sala.mensajes.last;
    sala.lecturas[yo] = ultimo.fecha;
    _mandar({
      'evento': 'LEIDO',
      'conversacionId': sala.id,
      'hasta': ultimo.enviadoEn,
    });
    return true;
  }

  @override
  void dispose() {
    _numero++;
    _reintento?.cancel();
    _conexion?.cerrar();
    _errores.close();
    _creados.close();
    super.dispose();
  }
}
