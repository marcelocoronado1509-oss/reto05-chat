import 'package:flutter/material.dart';

import '../utilidades.dart';

/// Fondo del chat: un degradado con dibujitos que se repiten.
class FondoChat extends StatelessWidget {
  const FondoChat({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // RepaintBoundary: el fondo no se vuelve a pintar al mover la lista.
        RepaintBoundary(
          child: CustomPaint(painter: _Dibujos(Colores.de(context))),
        ),
        child,
      ],
    );
  }
}

class _Dibujos extends CustomPainter {
  const _Dibujos(this.colores);

  final Colores colores;

  static const _iconos = [
    Icons.chat_bubble_outline,
    Icons.code,
    Icons.coffee_outlined,
    Icons.star_border,
    Icons.sentiment_satisfied_alt,
    Icons.add,
  ];
  static const _separacion = 84.0;

  @override
  void paint(Canvas canvas, Size size) {
    final zona = Offset.zero & size;
    canvas.drawRect(
      zona,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [colores.fondoA, colores.fondoB],
        ).createShader(zona),
    );
    final dibujos = [
      for (final icono in _iconos)
        TextPainter(
          text: TextSpan(
            text: String.fromCharCode(icono.codePoint),
            style: TextStyle(
              fontFamily: icono.fontFamily,
              fontSize: 36,
              color: colores.dibujo,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout(),
    ];
    var fila = 0;
    for (var y = 16.0; y < size.height; y += _separacion, fila++) {
      // Las filas impares se desplazan media casilla, para que no sea una rejilla
      var columna = 0;
      final inicio = fila.isOdd ? 16 + _separacion / 2 : 16.0;
      for (var x = inicio; x < size.width; x += _separacion, columna++) {
        dibujos[(columna + fila * 2) % dibujos.length]
            .paint(canvas, Offset(x, y));
      }
    }
    for (final dibujo in dibujos) {
      dibujo.dispose();
    }
  }

  @override
  bool shouldRepaint(_Dibujos anterior) => anterior.colores != colores;
}
