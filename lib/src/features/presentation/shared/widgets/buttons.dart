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
            // CAMBIO (toques suaves): fondo pastel en lugar del gris.
            color: colors.softFill,
            borderRadius: BorderRadius.circular(spacing.radiusMd),
            border: Border.all(color: colors.softBorder),
          ),

          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: iconSize ?? context.iconSize.md,
                color: colors.onSoftFill,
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
 





/// Tarjeta de acción con imagen / icono, título y descripción.
///
/// CAMBIOS (rediseño responsivo):
/// - [widthOption] ([GridTileWidth]) REEMPLAZA a `isSquare` y
///   `rectangularAspectRatio`: define la forma de TODO el tile como alto =
///   ancho × factor: full (1, cuadrado), threeQuarters (3/4) o half (1/2,
///   rectangular). Solo aplica sin [height] (un [height] explícito manda).
/// - En modo rectangular la foto se acomoda a la derecha (ocupa
///   [imageWidthFactor] del ancho), recortada con `cover` y con un
///   desvanecido hacia el fondo en su borde izquierdo, dejando el texto
///   legible a la izquierda (como el diseño de referencia).
/// - [showImageFade]: true → la foto se funde con el fondo del tile en su
///   borde izquierdo (degradado a la izquierda); false → la foto cubre el
///   tile completo, sin degradado lateral.
/// - Se QUITÓ `imageDarkness`. Ahora el oscurecido es un degradado (overlay)
///   sobre la foto, con el mismo esquema de `VideoBackgroundContainer`:
///   [overlayColors], [overlayStops], [overlayBegin] y [overlayEnd].
///   [showOverlay] lo activa/desactiva (true por defecto). Si no se pasan
///   colores ni stops se usan [defaultOverlayColors] y [defaultOverlayStops]
///   (negro 100/200/255 de alpha en 0.4/0.5/0.7).
/// - [swapTextSizes]: true (por defecto) → título y descripción intercambian
///   sus tamaños de fuente. El color del texto por defecto es textPrimary.
/// - [swapTextOrder]: intercambia el orden del texto. false (por defecto) →
///   título ([labelPrefix]) encima y descripción ([label]) debajo; true →
///   descripción encima y título debajo. Siempre quedan juntos abajo a la
///   izquierda.
/// - Sin errores de "has no size" ni overflow: el tamaño se resuelve con
///   [LayoutBuilder] respetando las restricciones del padre y el texto usa
///   [FittedBox] (scaleDown) para reducirse en vez de desbordarse.
/// Forma de un [GridActionTile]: el alto es el ancho multiplicado por
/// [factor]. Afecta al tile completo (la foto y el texto se adaptan).
enum GridTileWidth {
  /// Alto = ancho (cuadrado).
  full(1.0),

  /// Alto = 3/4 del ancho.
  threeQuarters(0.75),

  /// Alto = la mitad del ancho (rectangular).
  half(0.5);

  const GridTileWidth(this.factor);
  final double factor;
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
    this.widthOption = GridTileWidth.half,
    this.imageHeight,

    // --- Imagen ---
    this.imageAsBackground = true,
    this.imageWidthFactor = 0.6,
    this.showImageFade = false,

    // --- Overlay oscuro (mismo esquema que VideoBackgroundContainer) ---
    this.showOverlay = false,
    this.overlayColors,
    this.overlayStops,
    this.overlayBegin = Alignment.topCenter,
    this.overlayEnd = Alignment.bottomCenter,

    // --- Texto (orden) ---
    this.swapTextOrder = false,
    this.swapTextSizes = true,
  }) : assert(
         overlayStops == null ||
             (overlayColors != null &&
                 overlayStops.length == overlayColors.length),
         'overlayStops debe tener el mismo largo que overlayColors',
       );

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
  /// Alto fijo. Si es null, se calcula según [widthOption] a partir del ancho
  /// (o se adapta si el padre fuerza un alto exacto, p. ej. en un GridView).
  final double? height;

  /// Ancho fijo. Si es null, toma el ancho que da el padre
  /// (160 si el padre no lo acota).
  final double? width;

  /// Forma del tile completo: alto = ancho × factor
  /// (full = cuadrado, threeQuarters = 3/4, half = 1/2). Por defecto half.
  final GridTileWidth widthOption;

  /// Alto máximo de la imagen en modo ilustración
  /// (solo se usa cuando [imageAsBackground] es false).
  final double? imageHeight;

  // --- Imagen ---
  /// true  → la imagen funciona como fondo (fotos): en modo cuadrado cubre
  ///         todo el tile; en modo rectangular se acomoda a la derecha.
  /// false → la imagen se ajusta dentro del tile (ilustraciones).
  final bool imageAsBackground;

  /// Fracción del ancho que ocupa la foto en modo rectangular (0.2 a 1.0).
  /// Solo se usa cuando [showImageFade] es true.
  final double imageWidthFactor;

  /// true  → la foto se funde con el fondo del tile en su borde izquierdo
  ///         (en modo rectangular); false → la foto cubre el tile completo.
  final bool showImageFade;

  // --- Overlay oscuro sobre la foto ---
  /// Valores por defecto del overlay (los de `VideoBackgroundContainer`):
  /// negro con alpha 100 → 200 → 255 en las posiciones 0.4 → 0.5 → 0.7.

  /// true  → pinta el degradado oscuro sobre la foto (solo con foto de fondo).
  /// false → sin degradado.
  final bool showOverlay;

  /// Colores del overlay (como `colors` de `VideoBackgroundContainer`).
  /// Si es null se usa [defaultOverlayColors].
  final List<Color>? overlayColors;

  /// Posición de cada color de [overlayColors] (mismo largo que la lista).
  /// Si [overlayColors] es null se usa [defaultOverlayStops]; si pasas
  /// colores propios sin stops, se reparten de forma uniforme.
  final List<double>? overlayStops;

  /// Inicio y fin del degradado del overlay.
  final Alignment overlayBegin;
  final Alignment overlayEnd;

  // --- Texto (orden) ---
  /// false → título ([labelPrefix]) encima y descripción ([label]) debajo.
  /// true  → descripción encima y título debajo.
  /// Sin [labelPrefix] no tiene efecto.
  final bool swapTextOrder;

  /// true  → el título usa el tamaño de la descripción ([labelFontSize]) y la
  ///         descripción el del título ([titleFontSize]).
  /// false → cada uno usa su propio tamaño.
  final bool swapTextSizes;

  static const double _fallbackWidth = 160.0;

  @override
  Widget build(BuildContext context) {

    final radius = BorderRadius.circular(context.spacing.radiusLg);

    // LayoutBuilder evita los errores "has no size" / "unbounded" y permite
    // que el tile se adapte al espacio real que le da el padre.
    return LayoutBuilder(
      builder: (context, constraints) {
        final double tileWidth = constraints.constrainWidth(
          width ??
              (constraints.hasBoundedWidth
                  ? constraints.maxWidth
                  : _fallbackWidth),
        );

        final double automaticHeight = tileWidth * widthOption.factor;

        // constrainHeight respeta un alto exacto del padre (GridView,
        // Expanded) y limita el alto al máximo disponible.
        final double tileHeight = constraints.constrainHeight(
          height ?? automaticHeight,
        );

        return SizedBox(
          width: tileWidth,
          height: tileHeight,
          child: ClipRRect(
            borderRadius: radius,
            child: _buildTile(context, Size(tileWidth, tileHeight), radius),
          ),
        );
      },
    );
  }

  /// Capa de imagen según el modo (fondo / ilustración) y la forma del tile.
  Widget _buildImageLayer(BuildContext context, Size size, double padding) {
    final bool isRectangle = widthOption != GridTileWidth.full;
    final Widget imageWidget = image!;

    if (imageAsBackground) {
      // Solo se acomoda a la derecha (con fundido) si es rectangular y
      // [showImageFade] está activo; en los demás casos cubre todo el tile.
      final bool sideImage = isRectangle && showImageFade;

      // Cubre su área sin deformarse ni depender del tamaño original.
      final Widget cover = SizedBox.expand(
        child: FittedBox(
          fit: BoxFit.cover,
          alignment: sideImage ? Alignment.centerRight : Alignment.center,
          clipBehavior: Clip.hardEdge,
          child: imageWidget,
        ),
      );

      if (!sideImage) return cover;

      // Rectangular: la foto va a la derecha y se desvanece hacia la
      // izquierda para fundirse con el fondo y dejar legible el texto.
      return Align(
        alignment: Alignment.centerRight,
        child: FractionallySizedBox(
          widthFactor: imageWidthFactor.clamp(0.2, 1.0),
          heightFactor: 1,
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (bounds) => const LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [Colors.transparent, Colors.white],
              stops: [0.0, 0.5],
            ).createShader(bounds),
            child: cover,
          ),
        ),
      );
    }

    // Modo ilustración: se ajusta (contain) dentro del tile sin desbordar.
    final double maxWidth = (size.width - padding * 2).clamp(0.0, double.infinity);
    final double maxHeight = (imageHeight ?? size.height)
        .clamp(0.0, size.height)
        .toDouble();

    return Align(
      alignment: isRectangle ? Alignment.centerRight : Alignment.center,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: padding),
        child: SizedBox(
          width: maxWidth,
          height: maxHeight,
          child: FittedBox(
            fit: BoxFit.contain,
            alignment: isRectangle ? Alignment.centerRight : Alignment.center,
            child: imageWidget,
          ),
        ),
      ),
    );
  }

  Widget _buildTile(BuildContext context, Size size, BorderRadius radius) {
    final colors = context.colors;
    final spacing = context.spacing;

    final bool isRectangle = widthOption != GridTileWidth.full;
    final bool hasImage = image != null;
    final bool isPhotoBackground = hasImage && imageAsBackground;

    // Padding que se reduce en tiles pequeños para no comerse el espacio.
    final double padding = (size.shortestSide * 0.08)
        .clamp(spacing.sm, spacing.md)
        .toDouble();

    final foreground =
        foregroundColor ?? (glass ? colors.secondary : colors.onSecondary);

    final baseColors = gradientColors ??
        [
          colors.primary,
          colors.primary.withValues(alpha: 0.6),
        ];

    // Color del texto: [textColor] o, por defecto, textPrimary del tema.
    final resolvedTextColor = textColor ?? colors.textPrimary;
    // final resolvedOverlayColor = textColor ?? colors.textPrimary;

  final List<Color> defaultOverlayColors = [
    context.colors.textAlt.withAlpha(25),
    context.colors.textAlt.withAlpha(125),
    context.colors.textAlt.withAlpha(195),
    // resolvedTextColor.withAlpha(25),
    // resolvedTextColor.withAlpha(50),
    // resolvedTextColor.withAlpha(150),
  ];

  const List<double> defaultOverlayStops = [0.4, 0.6, 0.8];

    // Tamaños: con [swapTextSizes] el título usa el tamaño de la descripción
    // y la descripción el del título.
    final double titleSize = swapTextSizes
        ? (labelFontSize ?? context.fontsSize.details)
        : (titleFontSize ?? context.fontsSize.caption);
    final double descriptionSize = swapTextSizes
        ? (titleFontSize ?? context.fontsSize.details)
        : (labelFontSize ?? context.fontsSize.caption);

    final hasPrefix = labelPrefix != null && labelPrefix!.trim().isNotEmpty;

    // Área disponible para el texto. En modo rectangular se deja un margen
    // a la derecha para que la foto siga viéndose.
    final double textAreaWidth =
        ((size.width - padding * 2) * (isRectangle ? 0.85 : 1.0))
            .clamp(0.0, double.infinity)
            .toDouble();
    final double textAreaHeight =
        (size.height - padding * 2).clamp(0.0, double.infinity).toDouble();

    // FittedBox(scaleDown): si el texto no cabe en el espacio disponible se
    // reduce en lugar de generar overflow.
    Widget fitText(Widget child, Alignment alignment) => ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: textAreaWidth,
        maxHeight: textAreaHeight,
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: alignment,
        child: SizedBox(width: textAreaWidth, child: child),
      ),
    );

    // Texto: título encima de la descripción, o al revés con [swapTextOrder].
    final Widget textBlock = (swapTextOrder && hasPrefix)
        ? Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CustomTextWidget(
                label: label,
                fontSize: descriptionSize,
                fontWeight: labelFontWeight,
                color: resolvedTextColor,
              ),
              CustomTextWidget(
                label: labelPrefix!,
                fontSize: titleSize,
                fontWeight: titleFontWeight,
                color: resolvedTextColor,
              ),
            ],
          )
        : CustomTextWidget(
            // Si no hay título, la descripción pasa a ser el título.
            label: hasPrefix ? label : '',
            labelPrefix: hasPrefix ? labelPrefix : label,
            vertical: true,
            fontSize: descriptionSize,
            prefixFontSize: titleSize,
            fontWeight: labelFontWeight,
            prefixFontWeight: titleFontWeight,
            color: resolvedTextColor,
          );

    final content = Stack(
      fit: StackFit.expand,
      children: [
        // ---------- Fondo: imagen ----------
        if (hasImage)
          Positioned.fill(child: _buildImageLayer(context, size, padding)),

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
        if (isPhotoBackground && showOverlay)
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: overlayBegin,
                    end: overlayEnd,
                    colors: overlayColors ?? defaultOverlayColors,
                    stops: overlayStops ?? defaultOverlayStops
                        // (overlayColors == null ? defaultOverlayStops : null),
                  ),
                ),
              ),
            ),
          ),

        // ---------- Título y descripción (juntos, abajo a la izquierda) ----------
        Positioned.fill(
          child: IgnorePointer(
            child: Padding(
              padding: EdgeInsets.all(padding),
              child: Align(
                alignment: Alignment.bottomLeft,
                child: fitText(textBlock, Alignment.bottomLeft),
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

    if (glass) {
      return GlassContainer(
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
    }

    return DecoratedBox(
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
//
// Rectangular con foto a la derecha (con fundido), texto invertido y overlay propio:
// GridActionTile(
//   widthOption: GridTileWidth.half,
//   labelPrefix: 'Cronómetro',
//   label: 'Ajusta minutos y segundos; la cuenta llega a cero y avisa.',
//   image: Image.asset('assets/images/stopwatch.png'),
//   showImageFade: true,
//   swapTextOrder: true,
//   overlayColors: [
//     Colors.black.withAlpha(100),
//     Colors.black.withAlpha(200),
//     Colors.black,
//   ],
//   overlayStops: [0.4, 0.5, 0.7],
//   color: const Color(0xFF2B2F2C),
// )
//
// Solo la foto completa, sin degradado lateral:
// GridActionTile(
//   widthOption: GridTileWidth.half,
//   label: 'Running',
//   image: Image.asset('assets/images/persons/running_foot.webp'),
//   showImageFade: false,
//   showOverlay: false, // sin oscurecer la foto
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
