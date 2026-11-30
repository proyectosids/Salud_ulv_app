// SELECTOR DE FONDO DE LA IMAGEN PARA COMPARTIR (archivo nuevo)
//
// Fila de miniaturas: "Mapa" (si hay ruta) y "+" para elegir de la galería,
// siempre a la vista; después, desplazables, la foto propia (si ya se eligió
// una) y los fondos predeterminados. La que está en uso lleva borde.

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/share_backgrounds.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';

class ShareBackgroundPicker extends StatefulWidget {
  const ShareBackgroundPicker({
    super.key,
    required this.selected,
    required this.photo,
    required this.usingPhoto,
    required this.usingMap,
    required this.onBackground,
    required this.onPhoto,
    required this.onPick,
    this.onMap,
  });

  static const double thumbnailWidth = 44;
  static const double thumbnailHeight = 60;

  /// Fondo predeterminado elegido.
  final String selected;

  /// Foto de la galería; null si no se ha elegido ninguna.
  final Uint8List? photo;

  final bool usingPhoto;
  final bool usingMap;

  final ValueChanged<String> onBackground;
  final VoidCallback onPhoto;

  /// Elegir una foto de la galería.
  final VoidCallback onPick;

  /// null = sin miniatura de mapa (no hay ruta que mostrar).
  final VoidCallback? onMap;

  @override
  State<ShareBackgroundPicker> createState() => _ShareBackgroundPickerState();
}

class _ShareBackgroundPickerState extends State<ShareBackgroundPicker> {
  final GlobalKey _selectedKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    // El fondo inicial es al azar: se desplaza la fila para que se vea.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final selected = _selectedKey.currentContext;
      if (selected != null) {
        Scrollable.ensureVisible(selected, alignment: 0.5);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final photo = widget.photo;
    final onMap = widget.onMap;
    final photoInUse = widget.usingPhoto && !widget.usingMap;
    final cacheWidth =
        (ShareBackgroundPicker.thumbnailWidth *
                2 *
                MediaQuery.devicePixelRatioOf(context))
            .round();

    Widget picture(ImageProvider image) => Image(
      image: image,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => ColoredBox(color: colors.surface),
    );

    return SizedBox(
      height: ShareBackgroundPicker.thumbnailHeight,
      child: Row(
        children: [
          if (onMap != null)
            _thumbnail(
              context,
              label: 'Mapa',
              selected: widget.usingMap,
              onTap: onMap,
              child: ColoredBox(
                color: colors.surface,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.map_outlined, color: colors.secondary),
                    Text(
                      'Mapa',
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(fontSize: 11, color: colors.textPrimary),
                    ),
                  ],
                ),
              ),
            ),
          _thumbnail(
            context,
            label: 'Elegir de galería',
            selected: false,
            onTap: widget.onPick,
            child: ColoredBox(
              color: colors.surface,
              child: Icon(
                Icons.add_photo_alternate_outlined,
                color: colors.secondary,
              ),
            ),
          ),
          Expanded(
            // Son pocas: se construyen todas para poder desplazarse a la
            // elegida.
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  if (photo != null)
                    _thumbnail(
                      context,
                      label: 'Tu foto',
                      selected: photoInUse,
                      onTap: widget.onPhoto,
                      child: picture(
                        ResizeImage(MemoryImage(photo), width: cacheWidth),
                      ),
                    ),
                  for (final (index, path) in shareBackgrounds.indexed)
                    _thumbnail(
                      context,
                      label: 'Fondo ${index + 1} de ${shareBackgrounds.length}',
                      selected:
                          !widget.usingMap &&
                          !widget.usingPhoto &&
                          path == widget.selected,
                      scrollTarget: path == widget.selected,
                      onTap: () => widget.onBackground(path),
                      child: picture(
                        ResizeImage(AssetImage(path), width: cacheWidth),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _thumbnail(
    BuildContext context, {
    required String label,
    required bool selected,
    required VoidCallback onTap,
    required Widget child,
    bool scrollTarget = false,
  }) {
    final radius = BorderRadius.circular(context.spacing.sm);

    return Padding(
      key: scrollTarget ? _selectedKey : null,
      padding: EdgeInsets.only(right: context.spacing.sm),
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: ShareBackgroundPicker.thumbnailWidth,
            height: ShareBackgroundPicker.thumbnailHeight,
            foregroundDecoration: BoxDecoration(
              borderRadius: radius,
              border: selected
                  ? Border.all(color: context.colors.secondary, width: 3)
                  : null,
            ),
            child: ClipRRect(borderRadius: radius, child: child),
          ),
        ),
      ),
    );
  }
}
