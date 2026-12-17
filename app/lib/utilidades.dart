import 'package:flutter/material.dart';

/// Los colores propios del chat, para el tema claro y el oscuro.
class Colores {
  const Colores._({
    required this.fondoA,
    required this.fondoB,
    required this.dibujo,
    required this.mia,
    required this.otra,
    required this.suave,
    required this.gris,
    required this.azul,
  });

  factory Colores.de(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? _oscuro : _claro;

  final Color fondoA, fondoB; // degradado del fondo
  final Color dibujo; // dibujitos del fondo
  final Color mia, otra; // burbujas
  final Color suave; // hora y textos secundarios
  final Color gris, azul; // palomitas

  static const _claro = Colores._(
    fondoA: Color(0xFFBCD6C4),
    fondoB: Color(0xFFA9CBD8),
    dibujo: Color(0x22335555),
    mia: Color(0xFFE3F9D3),
    otra: Color(0xFFFFFFFF),
    suave: Color(0xFF5A6873),
    gris: Color(0xFF85927C),
    azul: Color(0xFF1183DC),
  );
  static const _oscuro = Colores._(
    fondoA: Color(0xFF0E1820),
    fondoB: Color(0xFF12222C),
    dibujo: Color(0x12AACCDD),
    mia: Color(0xFF2B5278),
    otra: Color(0xFF1D2A36),
    suave: Color(0xFFA3B4C3),
    gris: Color(0xFF9AACBD),
    azul: Color(0xFF5CC4FF),
  );
}

const colorPrincipal = Color(0xFF2479B8);

/// Un tono fijo para cada nombre: la misma persona tiene siempre su color.
double tonoDe(String nombre) =>
    nombre.runes.fold(0, (n, letra) => (n * 31 + letra) % 360).toDouble();

String _dos(int n) => n.toString().padLeft(2, '0');

String hora(DateTime fecha) {
  final local = fecha.toLocal();
  return '${_dos(local.hour)}:${_dos(local.minute)}';
}

const _meses = [
  'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', //
  'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre',
];

String dia(DateTime fecha) {
  final local = fecha.toLocal();
  final ahora = DateTime.now();
  final ayer = DateTime(ahora.year, ahora.month, ahora.day - 1);
  if (DateUtils.isSameDay(local, ahora)) return 'Hoy';
  if (DateUtils.isSameDay(local, ayer)) return 'Ayer';
  return '${local.day} de ${_meses[local.month - 1]} de ${local.year}';
}
