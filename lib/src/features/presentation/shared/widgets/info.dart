import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
// import 'package:flutter/widgets.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';

class TextTile extends StatelessWidget {
  final String label;
  final String? sideTitle;

  const TextTile({super.key, required this.label, this.sideTitle});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.md,
        vertical: spacing.sm,
      ),

      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(spacing.radiusMd),
        // border: Border.all(color: colors.border),
      ),

      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: sideTitle == null ? '' : '$sideTitle ',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            TextSpan(
              text: label,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ],
        ),
        style: TextStyle(color: colors.textPrimary), // shared/base style
      ),
    );
  }
}




class CustomDivider extends StatelessWidget {
  final Color? color;
  final double? height;
  final double thickness;
  final double indent;
  final double endIndent;

  const CustomDivider({
    super.key,
    this.color,
    this.height,
    this.thickness = 2,
    this.indent = 0,
    this.endIndent = 0,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Divider(
      height: height ?? context.spacing.md,
      thickness: thickness,
      indent: indent,
      endIndent: endIndent,
      color: color ?? colors.border,
    );
  }
}





class CustomTextWidget extends StatelessWidget {
  final String label;
  final String? labelPrefix;
  final String? labelSuffix;
  final double? fontSize;
  final double? prefixFontSize;
  final Color? color;
  final Color? backgroundColor;
  final FaIconData? icon;
  final double? iconSize;
  final double paddingSize;
  final TextAlign textAlign;
  final FontWeight fontWeight;
  final FontWeight prefixFontWeight;

  /// Line height multiplier (e.g. 1.2 = 120% of the font size).
  final double? lineHeight;

  /// Line height for the prefix. Defaults to [lineHeight].
  final double? prefixLineHeight;

  /// Extra space between words.
  final double? wordSpacing;

  /// Extra space between letters.
  final double? letterSpacing;

  /// true  -> prefix on top, label (+ suffix) below it.
  /// false -> everything on one line.
  final bool vertical;

  /// true -> takes all the available width.
  /// - horizontal: prefix goes to the left, label (+ suffix) to the right.
  /// - vertical: the column fills the width, so [textAlign] is respected.
  ///
  /// Requires bounded width from the parent.
  final bool stretch;

  const CustomTextWidget({
    super.key,
    required this.label,
    this.labelPrefix,
    this.labelSuffix,
    this.fontSize,
    this.prefixFontSize,
    this.textAlign = TextAlign.left,
    this.fontWeight = FontWeight.w500,
    this.prefixFontWeight = FontWeight.bold,
    this.lineHeight = 1.4,
    this.prefixLineHeight,
    this.wordSpacing,
    this.letterSpacing,
    this.vertical = false,
    this.stretch = false,
    this.color,
    this.backgroundColor,
    this.icon,
    this.iconSize,
    this.paddingSize = 0,
  });

  CrossAxisAlignment get _crossAxis {
    switch (textAlign) {
      case TextAlign.start:
      case TextAlign.left:
        return CrossAxisAlignment.start;
      case TextAlign.end:
      case TextAlign.right:
        return CrossAxisAlignment.end;
      default:
        return CrossAxisAlignment.center;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textColor = color ?? colors.textPrimary;
    final fontsize = context.fontsSize;

    final prefixStyle = TextStyle(
      color: textColor,
      fontSize: prefixFontSize ?? fontsize.body,
      fontWeight: prefixFontWeight,
      height: prefixLineHeight ?? lineHeight,
      wordSpacing: wordSpacing,
      letterSpacing: letterSpacing,
    );

    final valueStyle = TextStyle(
      color: textColor,
      fontSize: fontSize ?? fontsize.details,
      fontWeight: fontWeight,
      height: lineHeight,
      wordSpacing: wordSpacing,
      letterSpacing: letterSpacing,
    );

    // label + suffix (e.g. "25:02 min")
    final valueSpan = TextSpan(
      style: valueStyle,
      children: [
        TextSpan(text: label),
        if (labelSuffix != null)
          TextSpan(text: ' $labelSuffix'),
      ],
    );

    Widget buildContent() {
      // ---------- VERTICAL ----------
      if (vertical) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: stretch
              ? CrossAxisAlignment.stretch
              : _crossAxis,
          children: [
            if (labelPrefix != null)
              Text(
                labelPrefix!,
                style: prefixStyle,
                textAlign: textAlign,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            Text.rich(
              valueSpan,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              softWrap: true,
              textAlign: textAlign,
            ),
          ],
        );
      }

      // ---------- HORIZONTAL + STRETCH ----------
      // Prefix left, value right.
      if (stretch) {
        return Row(
          mainAxisSize: MainAxisSize.max,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (labelPrefix != null)
              Flexible(
                child: Text(
                  labelPrefix!,
                  style: prefixStyle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            Flexible(
              child: Text.rich(
                valueSpan,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
              ),
            ),
          ],
        );
      }

      // ---------- DEFAULT (INLINE) ----------
      return Text.rich(
        TextSpan(
          children: [
            if (labelPrefix != null)
              TextSpan(
                text: labelPrefix,
                style: prefixStyle,
              ),
            TextSpan(
              text: label,
              style: valueStyle,
            ),
            if (labelSuffix != null)
              TextSpan(
                text: ' $labelSuffix',
                style: valueStyle,
              ),
          ],
        ),
        maxLines: 4,
        overflow: TextOverflow.ellipsis,
        softWrap: true,
        textAlign: textAlign,
      );
    }

    final content = buildContent();

    return Container(
      width: stretch ? double.infinity : null,
      padding: EdgeInsets.all(paddingSize),
      decoration: BoxDecoration(
        color: backgroundColor ?? Colors.transparent,
        borderRadius: BorderRadius.circular(
          context.spacing.radiusLg,
        ),
      ),
      child: Row(
        mainAxisSize: stretch
            ? MainAxisSize.max
            : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (icon != null) ...[
            FaIcon(
              icon,
              size: iconSize ?? context.iconSize.md,
              color: context.colors.onSecondary,
            ),
            SizedBox(width: context.spacing.md),
          ],
          if (stretch)
            Expanded(child: content)
          else
            Flexible(child: content),
        ],
      ),
    );
  }
}









class GradientText extends StatelessWidget {
  const GradientText({
    super.key,
    required this.text,
    required this.colors,
    this.fontSize = 24,
    this.fontWeight = FontWeight.bold,
    this.begin = Alignment.centerLeft,
    this.end = Alignment.centerRight,
    this.textAlign = TextAlign.center,
  });

  final String text;
  final List<Color> colors;
  final double fontSize;
  final FontWeight fontWeight;
  final AlignmentGeometry begin;
  final AlignmentGeometry end;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      shaderCallback: (bounds) => LinearGradient(
        colors: colors,
        begin: begin,
        end: end,
      ).createShader(bounds),
      child: Text(
        text,
        textAlign: textAlign,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: fontWeight,
          color: Colors.white, // necesario para que el shader se aplique bien
        ),
      ),
    );
  }
}

class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar({
    super.key,
    required this.firstName,
    required this.lastName,
    this.size = 64,
    this.backgroundColor,
    this.textColor,
    this.fontWeight = FontWeight.w600,
  });

  final String firstName;
  final String lastName;
  final double size;
  final Color? backgroundColor;
  final Color? textColor;
  final FontWeight fontWeight;

  String get _initials {
    final first = firstName.trim().isNotEmpty ? firstName.trim()[0] : '';
    final last = lastName.trim().isNotEmpty ? lastName.trim()[0] : '';
    return '$first$last'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: backgroundColor ?? colors.surface,
        border: Border.all(color: colors.border),
      ),
      alignment: Alignment.center,
      child: Text(
        _initials,
        style: TextStyle(
          color: textColor ?? colors.secondary,
          fontSize: size * 0.4,
          fontWeight: fontWeight,
        ),
      ),
    );
  }
}
