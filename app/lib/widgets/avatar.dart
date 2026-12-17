import 'package:flutter/material.dart';

import '../utilidades.dart';

/// Círculo de color con la inicial de una persona o de una sala.
class Avatar extends StatelessWidget {
  const Avatar(this.nombre, {super.key, this.tono, this.radio = 24});

  final String nombre;
  final double? tono;
  final double radio;

  @override
  Widget build(BuildContext context) {
    final tonoFinal = tono ?? tonoDe(nombre);
    return ExcludeSemantics(
      child: CircleAvatar(
        radius: radio,
        backgroundColor: HSLColor.fromAHSL(1, tonoFinal, 0.5, 0.38).toColor(),
        child: Text(
          String.fromCharCode(nombre.runes.first).toUpperCase(),
          style: TextStyle(
            color: Colors.white,
            fontSize: radio * 0.78,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
