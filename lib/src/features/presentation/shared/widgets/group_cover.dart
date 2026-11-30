import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:salud_ulv_app/src/core/models/group.dart';
import 'package:salud_ulv_app/src/core/repositories/services/group_image_repo.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';

// UC-402 / UC-403 · PORTADA DEL GRUPO (archivo nuevo)
// Imagen del grupo con su nombre encima. Sin imagen (o si no carga) queda un
// fondo de color de la paleta.
// CAMBIO: se quitó la fila de iniciales bajo la portada (repetía al podio).

/// "Ana Prueba" → "AP".
String initialsOf(GroupParticipant member) {
  String first(String? value) {
    final text = (value ?? '').trim();
    return text.isEmpty ? '' : text.substring(0, 1).toUpperCase();
  }

  final initials = '${first(member.firstname)}${first(member.surname)}';
  return initials.isEmpty ? '?' : initials;
}

/// Círculo con las iniciales de un integrante (no hay foto de perfil).
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar({super.key, required this.text, this.size = 40, this.borderColor, this.fill});

  final String text;
  final double size;
  final Color? borderColor;
  final Color? fill;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final background = fill ?? colors.softFill;

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: background,
        border: borderColor == null ? null : Border.all(color: borderColor!, width: 3),
      ),
      child: Text(
        text,
        // Dentro de un círculo fijo: la letra grande del sistema lo desbordaría.
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          fontSize: size * 0.34,
          fontWeight: FontWeight.w700,
          color: colors.readableOn(background, preferred: colors.onSoftFill),
        ),
      ),
    );
  }
}

/// Portada 16:9 del grupo.
class GroupCover extends StatefulWidget {
  const GroupCover({
    super.key,
    required this.title,
    required this.memberCount,
    this.subtitle = '',
    this.image,
    this.images,
  });

  final String title;
  final String subtitle;
  final int memberCount;
  final GroupImageRef? image;
  final IGroupImageRepo? images;

  @override
  State<GroupCover> createState() => _GroupCoverState();
}

class _GroupCoverState extends State<GroupCover> {
  Uint8List? _bytes;
  bool _loading = false;
  GroupImageRef? _loaded;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(GroupCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Cambió la imagen, o la anterior falló y se acaba de recargar la pantalla.
    if (widget.image != _loaded || (_bytes == null && !_loading)) _load();
  }

  Future<void> _load() async {
    final image = widget.image;
    final images = widget.images;
    if (image != _loaded) _bytes = null;
    _loaded = image;
    if (image == null || images == null) {
      _bytes = null;
      return;
    }
    _loading = true;
    final bytes = await images.load(image);
    // Llegó tarde: ya se pide otra.
    if (!mounted || image != _loaded) return;
    setState(() {
      _bytes = bytes;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;
    final bytes = _bytes;
    final fill = colors.tertiary;
    // Sobre una foto el texto va blanco con sombra oscura detrás.
    final onFill = colors.readableOn(fill, preferred: colors.textAlt);
    final textColor = bytes == null ? onFill : Colors.white;
    final count = widget.memberCount;

    return ClipRRect(
      borderRadius: BorderRadius.circular(spacing.radiusLg + 4),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: fill),
            if (bytes == null)
              Align(
                alignment: const Alignment(0.8, -0.5),
                child: FaIcon(
                  FontAwesomeIcons.peopleGroup,
                  size: spacing.xxl,
                  color: onFill.withValues(alpha: 0.25),
                ),
              )
            else ...[
              Image.memory(
                bytes,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                semanticLabel: 'Imagen de ${widget.title}',
                errorBuilder: (context, error, stack) => ColoredBox(color: fill),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.black87],
                    stops: [0.3, 1],
                  ),
                ),
              ),
            ],
            Padding(
              padding: EdgeInsets.all(spacing.md),
              // Con letra muy grande se encoge en vez de salirse de la portada.
              child: Align(
                alignment: Alignment.bottomLeft,
                child: LayoutBuilder(
                  builder: (context, constraints) => FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.bottomLeft,
                    child: SizedBox(
                      width: constraints.maxWidth,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.title,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: textColor,
                              fontSize: context.fontsSize.title,
                              fontWeight: FontWeight.w800,
                              height: 1.2,
                            ),
                          ),
                          if (widget.subtitle.isNotEmpty)
                            Text(
                              widget.subtitle,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: textColor, fontSize: context.fontsSize.details),
                            ),
                          Text(
                            count == 1 ? '1 integrante' : '$count integrantes',
                            style: TextStyle(
                              color: textColor,
                              fontSize: context.fontsSize.details,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
