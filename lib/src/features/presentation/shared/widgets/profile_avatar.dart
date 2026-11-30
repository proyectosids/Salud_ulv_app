// AVATAR CON FOTO (archivo nuevo): la foto de perfil en un círculo; si no hay
// foto, o no se puede leer, muestra [fallback] (las iniciales). Lo usan la
// tarjeta del Perfil y el encabezado de Inicio.

import 'dart:io';

import 'package:flutter/material.dart';

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.path,
    required this.size,
    required this.fallback,
    this.ringColor,
  });

  final String? path;
  final double size;
  final Widget fallback;

  /// Aro alrededor de la foto, como el de las iniciales.
  final Color? ringColor;

  @override
  Widget build(BuildContext context) {
    final file = path;
    if (file == null) return fallback;

    final ring = ringColor;

    return Image.file(
      File(file),
      width: size,
      height: size,
      fit: BoxFit.cover,
      semanticLabel: 'Foto de perfil',
      errorBuilder: (_, _, _) => fallback,
      frameBuilder: (_, image, _, _) => Container(
        width: size,
        height: size,
        // El aro va por encima para no recortar la foto.
        foregroundDecoration: ring == null
            ? null
            : BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: ring, width: 2),
              ),
        child: ClipOval(child: image),
      ),
    );
  }
}
