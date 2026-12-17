import 'package:flutter/material.dart';

/// Título de la barra con una segunda línea de estado.
class TituloConEstado extends StatelessWidget {
  const TituloConEstado({
    super.key,
    required this.titulo,
    required this.estado,
    required this.activo,
  });

  final String titulo;
  final String estado;
  final bool activo;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          titulo,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        Text(
          estado,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13,
            color: activo ? esquema.primary : esquema.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
