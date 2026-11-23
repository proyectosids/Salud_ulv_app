import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';

// import 'package:salud_ulv_app/src/features/presentation/themes/fonts.dart';
// import 'package:salud_ulv_app/src/features/presentation/themes/dark_theme.dart';
// // import 'package:salud_ulv_app/src/features/presentation/themes/themes.dart';

class SelectFieldButton extends StatelessWidget {
  final List<String> fieldsName;
  final List<String> fields;
  final void Function()? onTap;
  // final Function action;

  const SelectFieldButton({
    super.key,
    required this.fieldsName,
    required this.fields,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // const cornerValue = WidgetCircleRadius.buttonRadius;

    return ListView.builder(
      itemCount: fields.length,
      itemBuilder: (context, index) {
        final fieldName = fieldsName[index];

        return ListTile(title: Text(fieldName), onTap: onTap);
      },
    );
  }
}




class SimpleButton extends StatelessWidget {
  const SimpleButton({
    super.key,
    this.label,
    required this.onPressed,
    this.fontSize,
    this.fontWeight = FontWeight.w500,
    this.color,
    this.borderColor,
    this.textColor,
    this.fullWidth = false,
    this.maxLines = 1,
    this.icon,
    this.showShadow = true,
    this.sameColorAsBorder = false,
  });

  final String? label;
  final VoidCallback onPressed;
  final double? fontSize;
  final FontWeight fontWeight;
  final Color? color;
  final Color? borderColor;
  final Color? textColor;
  final IconData? icon;
  final bool showShadow;

  /// [TOGGLE] Si es true, el relleno y el borde usan el mismo color.
  /// El color que se usa es: `color`, si no `borderColor`, si no el primario.
  final bool sameColorAsBorder;

  /// Si es true, el botón toma todo el ancho disponible.
  /// Si es false, se ajusta al tamaño del texto (hug content).
  final bool fullWidth;

  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    // Con el toggle activo, relleno y borde comparten un solo color.
    final unifiedColor = color ?? borderColor ?? colors.tertiary;
    final backgroundColor = sameColorAsBorder
        ? unifiedColor
        : (color ?? colors.tertiary);
    final outlineColor = sameColorAsBorder
        ? unifiedColor
        : (borderColor ?? colors.border);

    final foregroundColor = textColor ?? colors.textAlt;

    final button = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(context.spacing.radiusMd),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: context.spacing.md,
            vertical: context.spacing.md - 6,
          ),
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(context.spacing.radiusLg),
            border: Border.all(color: outlineColor),
            boxShadow: showShadow ? context.shadows.sm() : null,
          ),
          child: icon != null
              ? Icon(icon, size: context.iconSize.md, color: foregroundColor)
              : Text(
                  label ?? '',
                  textAlign: TextAlign.center,
                  maxLines: maxLines,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: foregroundColor,
                    fontWeight: fontWeight,
                    fontSize: fontSize ?? context.fontsSize.caption,
                  ),
                ),
        ),
      ),
    );

    // fullWidth=true -> ocupa todo el ancho disponible
    // fullWidth=false -> se ajusta al texto, sin importar el padre (Row/Column)
    return fullWidth
        ? SizedBox(width: double.infinity, child: button)
        : IntrinsicWidth(child: button);
  }
}





class IconTextTile extends StatelessWidget {
  const IconTextTile({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
    this.fontSize,
    this.iconSize,
    // this.color
    // this.selected = false,
  });

  final IconData icon;
  final double? fontSize;
  final double? iconSize;
  final String label;
  final VoidCallback? onTap;
  // final Color? color;
  // final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;
    // final fontSize = context.fonts;
    // final iconSize = context.iconSize;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(spacing.radiusMd),

        child: Container(
          width: .maxFinite,
          padding: EdgeInsets.symmetric(
            horizontal: spacing.md,
            vertical: spacing.sm,
          ),

          decoration: BoxDecoration(
            color: colors.background,
            borderRadius: BorderRadius.circular(spacing.radiusMd),
            border: Border.all(color: colors.border),
          ),

          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: iconSize ?? context.iconSize.md,
                color: colors.secondary,
              ),
              SizedBox(width: spacing.sm),
              Text(
                label,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: fontSize ?? context.fontsSize.caption,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}







/// (Replace your previous GlassContainer with this one.)
class GlassContainer extends StatelessWidget {
  final Widget? child;
  final double? width;
  final double? height;
  final double blur;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final List<Color> colors;
 
  const GlassContainer({
    super.key,
    this.child,
    this.width,
    this.height,
    this.blur = 20,
    this.borderRadius = 24,
    this.padding = const EdgeInsets.all(20),
    this.colors = const [Color(0x4DFFFFFF), Color(0x1AFFFFFF)],
  });
 
  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: colors,
            ),
            border: Border.all(
              color: context.colors.border.withAlpha(70),
              width: 1.2,
            ),
          ),
          child: Stack(
            children: [
              // Diagonal sheen
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        stops: const [0.0, 0.45, 0.46, 1.0],
                        colors: [
    
                          context.colors.primary.withAlpha(50),
                          context.colors.primary.withAlpha(100),
                          context.colors.primary.withAlpha(150),
                          context.colors.primary.withAlpha(200),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(padding: padding, child: child),
            ],
          ),
        ),
      ),
    );
  }
}
 





 class GridActionTile extends StatelessWidget {
  const GridActionTile({
    super.key,
    required this.label,
    this.labelPrefix,
    this.icon,
    this.image,
    this.onTap,

    // --- Texto ---
    this.titleFontSize,
    this.labelFontSize,
    this.textColor,
    this.titleFontWeight = FontWeight.bold,
    this.labelFontWeight = FontWeight.w500,

    // --- Estilo ---
    this.glass = false,
    this.useGradient = false,
    this.gradientColors,
    this.stops,
    this.begin = Alignment.topCenter,
    this.end = Alignment.bottomCenter,
    this.color,
    this.foregroundColor,

    // --- Tamaño ---
    this.height,
    this.width,
    this.imageHeight,

    // --- Imagen ---
    this.imageAsBackground = true,
  });

  /// Título (labelPrefix). Si es null, [label] se usa como título.
  final String? labelPrefix;

  /// Descripción del tile.
  final String label;

  /// Icono grande y difuminado de fondo.
  final FaIconData? icon;

  /// Imagen del tile.
  final Widget? image;

  final VoidCallback? onTap;

  // --- Texto ---
  final double? titleFontSize;
  final double? labelFontSize;
  final Color? textColor;
  final FontWeight titleFontWeight;
  final FontWeight labelFontWeight;

  // --- Estilo ---
  final bool glass;
  final bool useGradient;
  final List<Color>? gradientColors;
  final List<double>? stops;
  final AlignmentGeometry begin;
  final AlignmentGeometry end;
  final Color? color;
  final Color? foregroundColor;

  // --- Tamaño ---
  /// Alto fijo. Si es null, se adapta al espacio disponible; si el padre
  /// no da alto acotado, el tile se vuelve cuadrado según su ancho.
  final double? height;

  /// Ancho fijo. Si es null, toma el ancho que da el padre.
  final double? width;

  /// Alto máximo de la imagen en modo ilustración
  /// (solo se usa cuando [imageAsBackground] es false).
  final double? imageHeight;

  // --- Imagen ---
  /// true  → la imagen cubre TODO el tile como fondo (fotos).
  /// false → la imagen se centra con [imageHeight] (ilustraciones).
  final bool imageAsBackground;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;
    final radius = BorderRadius.circular(spacing.radiusLg);

    final hasImage = image != null;
    final isPhotoBackground = hasImage && imageAsBackground;

    final foreground =
        foregroundColor ?? (glass ? colors.secondary : colors.onSecondary);

    final baseColors = gradientColors ??
        [
          colors.primary,
          colors.primary.withValues(alpha: 0.6),
        ];

    // Sobre una foto el texto va en blanco; en los demás casos usa el
    // color normal.
    final resolvedTextColor = textColor ??
        (isPhotoBackground ? Colors.white : colors.textPrimary);

    final hasPrefix = labelPrefix != null && labelPrefix!.trim().isNotEmpty;

    final content = Stack(
      fit: StackFit.expand,
      children: [
        // ---------- Fondo: imagen ----------
        if (hasImage)
          Positioned.fill(
            child: imageAsBackground
                // Cubre todo el tile (cover), sin deformarse y sin
                // depender del tamaño original de la imagen.
                ? SizedBox.expand(
                    child: FittedBox(
                      fit: BoxFit.cover,
                      alignment: Alignment.center,
                      clipBehavior: Clip.hardEdge,
                      child: image!,
                    ),
                  )
                // Modo ilustración: centrada con alto máximo.
                : Align(
                    alignment: Alignment.center,
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: spacing.md),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: imageHeight ?? double.infinity,
                        ),
                        child: image!,
                      ),
                    ),
                  ),
          ),

        // ---------- Fondo: icono grande ----------
        if (icon != null)
          Positioned(
            right: -30,
            top: -30,
            child: FaIcon(
              icon!,
              size: context.iconSize.mega,
              color: foreground.withValues(
                alpha: glass ? 0.15 : 0.2,
              ),
            ),
          ),

        // ---------- Degradado oscuro para legibilidad sobre foto ----------
        if (isPhotoBackground)
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.65),
                    ],
                    stops: const [0.4, 1.0],
                  ),
                ),
              ),
            ),
          ),

        // ---------- Título y descripción (esquina inferior izquierda) ----------
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: IgnorePointer(
            child: Padding(
              padding: EdgeInsets.all(spacing.md),
              child: Align(
                alignment: Alignment.bottomLeft,
                child: CustomTextWidget(
                  // Si no hay título, la descripción pasa a ser el título.
                  label: hasPrefix ? label : '',
                  labelPrefix: hasPrefix ? labelPrefix : label,
                  vertical: true,
                  fontSize: labelFontSize ?? context.fonts.details,
                  prefixFontSize: titleFontSize ?? context.fonts.body,
                  fontWeight: labelFontWeight,
                  prefixFontWeight: titleFontWeight,
                  color: resolvedTextColor,
                ),
              ),
            ),
          ),
        ),

        // ---------- Capa de toque (encima de todo para ver el splash) ----------
        Positioned.fill(
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: radius,
            ),
          ),
        ),
      ],
    );

    final Widget tile;

    if (glass) {
      tile = GlassContainer(
        borderRadius: spacing.radiusLg,
        padding: EdgeInsets.zero,
        colors: useGradient
            ? baseColors.map((c) => c.withValues(alpha: 0.35)).toList()
            : [
                (color ?? colors.primary).withValues(alpha: 0.45),
                (color ?? colors.primary).withValues(alpha: 0.2),
              ],
        child: content,
      );
    } else {
      tile = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          color: useGradient ? null : (color ?? colors.onPrimary),
          gradient: useGradient
              ? LinearGradient(
                  begin: begin,
                  end: end,
                  colors: baseColors,
                  stops: stops,
                )
              : null,
        ),
        child: content,
      );
    }

    // LayoutBuilder evita los errores "has no size" / "unbounded":
    // - Sin alto acotado y sin [height]: el tile es cuadrado según su ancho.
    // - Sin ancho acotado y sin [width]: usa un ancho de respaldo.
    return LayoutBuilder(
      builder: (context, constraints) {
        final double? resolvedWidth = width ??
            (constraints.hasBoundedWidth ? null : 160.0);

        final double effectiveWidth = resolvedWidth ??
            (constraints.hasBoundedWidth ? constraints.maxWidth : 160.0);

        double? resolvedHeight = height;
        if (resolvedHeight == null && !constraints.hasBoundedHeight) {
          resolvedHeight = effectiveWidth;
        }

        return SizedBox(
          height: resolvedHeight,
          width: resolvedWidth,
          child: ClipRRect(
            borderRadius: radius,
            child: tile,
          ),
        );
      },
    );
  }
}
// ---------------------------------------------------------------------
// Ejemplo de uso
// ---------------------------------------------------------------------
//
// GridActionTile(
//   label: 'Ciclismo',
//   icon: FontAwesomeIcons.personBiking,
//   image: Image.asset('assets/images/bike-ride-transparent.png'),
//   height: 220,
//   useGradient: true,
//   gradientColors: const [
//     Color(0xFFDFF8E3),
//     Color(0xFFF2A965),
//   ],
//   onTap: () {},
// )
//
// Con cristal y sin gradiente:
// GridActionTile(
//   label: 'Correr',
//   image: Image.asset('assets/images/jogging-transparent.png'),
//   height: 220,
//   glass: true,
// )
//
// Solo icono (sin imagen):
// GridActionTile(
//   label: 'Pesas',
//   icon: FontAwesomeIcons.dumbbell,
//   height: 120,
// )








class CustomIconButton extends StatelessWidget {
  const CustomIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.color,
    this.iconSize = 24,
    this.fontSize = 10,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Color? color;
  final double iconSize;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final base = color ?? context.colors.textPrimary;
    final fg = onPressed == null ? base.withValues(alpha: 0.4) : base;

    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: fg, size: iconSize),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: fontSize, color: fg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// class SelectProgressTypeButton extends StatelessWidget {
//   final String title;
//   final Color bgColor;
//   final Widget page;

//   const SelectProgressTypeButton({super.key, required this.title, required this.bgColor, required this.page});

//   @override
//   Widget build(BuildContext context) {
//     final edgeValue = WidgetCircleRadius.bigButtonRadius;
//     final double screenWidth = MediaQuery.of(context).size.width;

//     return GestureDetector(
//       onTap: () {
//         Navigator.push(context, MaterialPageRoute(builder: (context) => page));
//       },
//       child: Container(
//         height: 150,
//         width: screenWidth,
//         decoration: BoxDecoration(
//           shape: .rectangle,
//           borderRadius: BorderRadius.circular(edgeValue),
//           color: bgColor,
//         ),

//         child: Padding(
//           padding: EdgeInsets.all(2),
//           child: Column(
//             mainAxisAlignment: .center,
//             children: [
//               Text(title, style: SizedFonts.largeFont,)
//             ],
//           ),
//         ),
//       ));
//   }
// }

class CustomSelectableCard<T> extends StatelessWidget {
  const CustomSelectableCard({
    super.key,
    required this.value,
    required this.groupValue,
    required this.onChanged,
    required this.title,
    this.titleSize,
    this.info,
    this.infoSize,
    this.icon,
    this.selectedColor,
    this.unselectedColor,
    this.backgroundColor,
    this.selectedBackgroundColor,
    this.pWidth,
  });

  final T value;
  final T? groupValue;
  final ValueChanged<T> onChanged;

  final String title;
  final double? titleSize;
  final String? info;
  final double? infoSize;
  final IconData? icon;

  final Color? selectedColor;
  final Color? unselectedColor;
  final Color? backgroundColor;
  final Color? selectedBackgroundColor;
  final double? pWidth;

  bool get _isSelected => value == groupValue;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;

    final selected = _isSelected;
    final indicatorColor = selected
        ? (selectedColor ?? colors.primary)
        : (unselectedColor ?? colors.border);

    return GestureDetector(
      onTap: () => onChanged(value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: pWidth ?? double.infinity,
        padding: EdgeInsets.all(spacing.md),
        decoration: BoxDecoration(
          color: selected
              ? (selectedBackgroundColor ??
                    colors.primary.withValues(alpha: 0.08))
              : (backgroundColor ?? colors.surface),
          borderRadius: BorderRadius.circular(spacing.radiusMd),
          border: Border.all(
            color: selected ? (selectedColor ?? colors.primary) : colors.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // selection circle, top-left
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: indicatorColor, width: 2),
                    color: selected ? indicatorColor : Colors.transparent,
                  ),
                  child: selected
                      ? Icon(
                          Icons.check,
                          size: context.iconSize.sm,
                          color: colors.onPrimary,
                        )
                      : null,
                ),
                SizedBox(width: spacing.sm),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (icon != null) ...[
                            Icon(
                              icon,
                              size: context.iconSize.sm,
                              color: colors.textPrimary,
                            ),
                            SizedBox(width: spacing.xs),
                          ],
                          Expanded(
                            child: CustomTextWidget(
                              label: title,
                              fontSize: titleSize ?? context.fontsSize.caption,
                              textAlign: TextAlign.left,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      if (info != null) ...[
                        SizedBox(height: spacing.xxs),
                        CustomTextWidget(
                          label: info!,
                          fontSize: infoSize ?? context.fontsSize.caption,
                          textAlign: TextAlign.left,
                          color: colors.textSecondary,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
