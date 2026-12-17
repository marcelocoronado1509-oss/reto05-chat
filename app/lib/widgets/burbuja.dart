import 'package:flutter/material.dart';

import '../modelos/mensaje.dart';
import '../utilidades.dart';
import 'avatar.dart';
import 'palomitas.dart';

/// Un mensaje. Los seguidos de la misma persona forman un grupo: el nombre
/// solo sale en el primero y el avatar solo en el último.
class Burbuja extends StatelessWidget {
  const Burbuja({
    super.key,
    required this.mensaje,
    required this.mio,
    required this.leido,
    required this.primero,
    required this.ultimo,
    required this.conNombre,
  });

  final Mensaje mensaje;
  final bool mio;
  final bool leido;
  final bool primero;
  final bool ultimo;
  final bool conNombre;

  @override
  Widget build(BuildContext context) {
    final colores = Colores.de(context);
    final oscuro = Theme.of(context).brightness == Brightness.dark;
    const redondo = Radius.circular(16);
    const pico = Radius.circular(4);

    final burbuja = Container(
      constraints: const BoxConstraints(maxWidth: 480),
      padding: const EdgeInsets.fromLTRB(11, 7, 10, 7),
      decoration: BoxDecoration(
        color: mio ? colores.mia : colores.otra,
        borderRadius: BorderRadius.only(
          topLeft: redondo,
          topRight: redondo,
          bottomLeft: !mio && ultimo ? pico : redondo,
          bottomRight: mio && ultimo ? pico : redondo,
        ),
        boxShadow: const [
          BoxShadow(color: Color(0x22000000), offset: Offset(0, 1), blurRadius: 1),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (conNombre && primero && !mio)
            Text(
              mensaje.emisorId,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: HSLColor.fromAHSL(
                        1, tonoDe(mensaje.emisorId), 0.6, oscuro ? 0.7 : 0.36)
                    .toColor(),
              ),
            ),
          // Wrap: si la hora no cabe al lado del texto, baja a otra línea
          Wrap(
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 8,
            children: [
              Text(mensaje.texto, style: const TextStyle(fontSize: 16, height: 1.3)),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    hora(mensaje.fecha),
                    style: TextStyle(fontSize: 12, color: colores.suave),
                  ),
                  if (mio) ...[
                    const SizedBox(width: 4),
                    Palomitas(leido: leido),
                  ],
                ],
              ),
            ],
          ),
        ],
      ),
    );

    return Padding(
      padding: EdgeInsets.only(
        top: primero ? 8 : 3,
        left: mio ? 44 : 0,
        right: mio ? 0 : 28,
      ),
      child: Row(
        mainAxisAlignment:
            mio ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!mio) ...[
            SizedBox(
              width: 34,
              child: ultimo ? Avatar(mensaje.emisorId, radio: 17) : null,
            ),
            const SizedBox(width: 8),
          ],
          Flexible(child: burbuja),
        ],
      ),
    );
  }
}
