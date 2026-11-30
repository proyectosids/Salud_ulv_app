import 'package:flutter/material.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';


// CAMBIO (diálogos que se desbordaban): el título y los botones quedan fijos y
// el contenido se desplaza (teclado abierto, letra grande o textos largos). Por
// eso [child] no debe traer Flexible, Expanded ni su propio desplazamiento.
// Nuevo parámetro [okColor] para acciones que borran.
//
// CAMBIO (texto de los diálogos): el textTheme de la app trae el texto en negro
// incluso en modo oscuro. Dentro del diálogo todo texto sin color propio usa
// `textPrimary`, y el botón de aceptar escribe en blanco.
class CustomDialog extends StatelessWidget {
  const CustomDialog({
    super.key,
    required this.child,
    this.title,
    this.pWidth,
    this.backgroundColor,
    this.internalPadding,
    this.showCloseButton = true,
    this.showActions = false,
    this.okLabel = 'Aceptar',
    this.onOkPressed,
    this.okColor,
    this.cancelLabel = 'Cancelar',
    this.onCancelPressed,
    this.icon,
    this.iconColor,
    this.iconSize,
    this.image,
    this.imageSize = 80,
  });

  final Widget child;
  final String? title;
  final double? pWidth;
  final Color? backgroundColor;
  final double? internalPadding;
  final bool showCloseButton;

  /// Muestra los botones de cancelar y aceptar.
  final bool showActions;

  /// Label del botón de aceptar.
  final String okLabel;

  /// Acción al presionar aceptar.
  final VoidCallback? onOkPressed;

  /// Fondo del botón de aceptar. Por defecto, el color secundario.
  final Color? okColor;

  /// Label del botón de cancelar.
  final String cancelLabel;

  /// Acción al presionar cancelar.
  final VoidCallback? onCancelPressed;

  /// [CENTER] Ícono centrado, dentro de un círculo suave, arriba del contenido.
  final IconData? icon;
  final Color? iconColor;

  /// Tamaño del ícono. Si es null usa el tamaño grande del tema.
  final double? iconSize;

  /// [CENTER] Imagen centrada arriba del contenido.
  /// Si se pasan [image] e [icon] a la vez, se muestra la imagen.
  final ImageProvider? image;

  /// Ancho y alto de la imagen.
  final double imageSize;

  static Future<T?> show<T>(
    BuildContext context, {
    required Widget child,
    String? title,
    double? pWidth,
    Color? backgroundColor,
    double? internalPadding,
    bool showCloseButton = true,
    bool showActions = false,
    String okLabel = 'Aceptar',
    VoidCallback? onOkPressed,
    Color? okColor,
    String cancelLabel = 'Cancelar',
    VoidCallback? onCancelPressed,
    IconData? icon,
    Color? iconColor,
    double? iconSize,
    ImageProvider? image,
    double imageSize = 80,
    bool barrierDismissible = true,
  }) {
    return showDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      builder: (context) => CustomDialog(
        title: title,
        pWidth: pWidth,
        backgroundColor: backgroundColor,
        internalPadding: internalPadding,
        showCloseButton: showCloseButton,
        showActions: showActions,
        okLabel: okLabel,
        onOkPressed: onOkPressed,
        okColor: okColor,
        cancelLabel: cancelLabel,
        onCancelPressed: onCancelPressed,
        icon: icon,
        iconColor: iconColor,
        iconSize: iconSize,
        image: image,
        imageSize: imageSize,
        child: child,
      ),
    );
  }

  // [CENTER] Imagen o ícono centrado.
  Widget? _buildCenterVisual(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;

    final imageProvider = image;

    if (imageProvider != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(spacing.radiusMd),
        child: Image(
          image: imageProvider,
          width: imageSize,
          height: imageSize,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) =>
              const SizedBox.shrink(),
        ),
      );
    }

    final iconData = icon;

    if (iconData != null) {
      final color = iconColor ?? colors.secondary;

      return Container(
        padding: EdgeInsets.all(spacing.md),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          shape: BoxShape.circle,
        ),
        child: Icon(
          iconData,
          color: color,
          size: iconSize ?? context.iconSize.lg,
        ),
      );
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;
    final centerVisual = _buildCenterVisual(context);

    void onTapedOK() {
      onOkPressed?.call();
      Navigator.pop(context);
    }

    void onTapedCancel() {
      onCancelPressed?.call();
      Navigator.pop(context);
    }

    final theme = Theme.of(context);
    // Blanco del tema sobre el botón verde: en claro es `textAlt` y en oscuro
    // `textPrimary` (los dos colores se invierten entre temas).
    // CAMBIO (paletas de color): en las paletas pastel oscuras el botón es
    // claro, así que se comprueba que el texto se lea.
    final okFill = okColor ?? colors.secondary;
    final onButton = colors.readableOn(
      okFill,
      preferred: theme.brightness == Brightness.dark
          ? colors.textPrimary
          : colors.textAlt,
    );

    final dialog = Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(horizontal: spacing.lg),
      child: Container(
        width: pWidth ?? double.infinity,
        padding: EdgeInsets.all(internalPadding ?? spacing.lg),
        decoration: BoxDecoration(
          color: backgroundColor ?? colors.surface,
          borderRadius: BorderRadius.circular(spacing.radiusLg),
          border: Border.all(color: colors.border),
          boxShadow: context.shadows.md(),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null || showCloseButton)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (title != null)
                    Expanded(
                      child: CustomTextWidget(
                        label: title!,
                        fontSize: context.fontsSize.body,
                        textAlign: TextAlign.left,
                        fontWeight: FontWeight.w600,
                      ),
                    )
                  else
                    const Spacer(),

                  if (showCloseButton)
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Icon(
                        Icons.close,
                        color: colors.danger.withAlpha(150),
                        size: context.iconSize.md,
                      ),
                    ),
                ],
              ),

            if (title != null || showCloseButton)
              SizedBox(height: spacing.md),

            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Imagen o ícono centrado.
                    if (centerVisual != null) ...[
                      Center(child: centerVisual),
                      SizedBox(height: spacing.md),
                    ],
                    child,
                  ],
                ),
              ),
            ),

            // Botones de cancelar y aceptar.
            if (showActions) ...[
              SizedBox(height: spacing.lg),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: onTapedCancel,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colors.textPrimary,
                        side: BorderSide(color: colors.border),
                        padding: EdgeInsets.symmetric(
                          vertical: spacing.sm,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            spacing.radiusMd,
                          ),
                        ),
                      ),
                      child: Text(cancelLabel),
                    ),
                  ),

                  SizedBox(width: spacing.sm),

                  Expanded(
                    child: ElevatedButton(
                      onPressed: onTapedOK,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: okFill,
                        foregroundColor: onButton,
                        padding: EdgeInsets.symmetric(
                          vertical: spacing.sm,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            spacing.radiusMd,
                          ),
                        ),
                      ),
                      child: Text(okLabel),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );

    return Theme(
      data: theme.copyWith(
        textTheme: theme.textTheme.apply(
          bodyColor: colors.textPrimary,
          displayColor: colors.textPrimary,
        ),
      ),
      child: dialog,
    );
  }
}
