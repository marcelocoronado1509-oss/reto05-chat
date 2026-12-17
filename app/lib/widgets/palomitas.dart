import 'package:flutter/material.dart';

import '../utilidades.dart';

/// Las dos palomitas: grises si está enviado, azules si alguien lo ha leído.
class Palomitas extends StatelessWidget {
  const Palomitas({super.key, required this.leido});

  final bool leido;

  @override
  Widget build(BuildContext context) {
    final colores = Colores.de(context);
    return Semantics(
      label: leido ? 'Leído' : 'Enviado',
      child: CustomPaint(
        size: const Size(19, 12),
        painter: _Trazo(leido ? colores.azul : colores.gris),
      ),
    );
  }
}

class _Trazo extends CustomPainter {
  const _Trazo(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final pincel = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final trazo = Path()
      ..moveTo(1.5, 6.5)
      ..lineTo(5, 10.5)
      ..lineTo(12, 1.5)
      ..moveTo(8.5, 9.5)
      ..lineTo(9.5, 10.5)
      ..lineTo(17.5, 1.5);
    canvas.drawPath(trazo, pincel);
  }

  @override
  bool shouldRepaint(_Trazo anterior) => anterior.color != color;
}
