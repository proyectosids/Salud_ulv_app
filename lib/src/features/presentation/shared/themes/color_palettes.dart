import 'package:flutter/material.dart';

// CAMBIO (ruta con colores del tema): colores del recorrido en los mapas.

/// Colores de la ruta y de sus marcadores sobre un tipo de fondo.
@immutable
class RouteColors {
  const RouteColors({
    required this.line,
    required this.start,
    required this.end,
    this.casing = const Color(0xFFFFFFFF),
    this.onMarker = const Color(0xFFFFFFFF),
  });

  /// Para fondos oscuros: borde e iconos oscuros sobre tonos pastel.
  const RouteColors.onDark({
    required this.line,
    required this.start,
    required this.end,
  }) : casing = const Color(0xFF14181B),
       onMarker = const Color(0xFF14181B);

  /// Trazo de la ruta.
  final Color line;

  /// Círculo de inicio.
  final Color start;

  /// Círculo de final.
  final Color end;

  /// Borde del trazo y de los círculos.
  final Color casing;

  /// Icono dentro de los círculos.
  final Color onMarker;
}

/// Los colores de ruta de una paleta. Dependen del fondo sobre el que se dibuja
/// (tipo de mapa), no de si la app está en modo oscuro.
///
/// En cada paleta la línea usa su color principal, el inicio un tono de la misma
/// familia y el final el complementario.
@immutable
class RoutePalette {
  const RoutePalette({required this.onLightMap, required this.onDarkMap});

  /// Mapas claros (normal, minimalista, 3D vectorial).
  final RouteColors onLightMap;

  /// Mapa oscuro, satélite e híbrido.
  final RouteColors onDarkMap;

  static const original = RoutePalette(
    onLightMap: RouteColors(
      line: Color(0xFF56992F),
      start: Color(0xFF115566),
      end: Color(0xFFA67C00),
    ),
    onDarkMap: RouteColors.onDark(
      line: Color(0xFFE4EC81),
      start: Color(0xFF8FD3DF),
      end: Color(0xFFE4BE26),
    ),
  );
}

@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.background,
    required this.surface,
    required this.primary,
    required this.onPrimary,
    required this.secondary,
    required this.onSecondary,
    required this.tertiary,
    required this.onTertiary,
    required this.textPrimary,
    required this.textSecondary,
    required this.textAlt,
    required this.success,
    required this.warning,
    required this.low,
    required this.danger,
    required this.border,
    this.route = RoutePalette.original,
  });

  final Color background;
  final Color surface;
  final Color primary;
  final Color onPrimary;
  final Color secondary;
  final Color onSecondary;
  final Color tertiary;
  final Color onTertiary;
  final Color textPrimary;
  final Color textSecondary;
  final Color textAlt;
  final Color success;
  final Color warning;
  final Color low;
  final Color danger;
  final Color border;

  /// Colores de la ruta en los mapas y miniaturas.
  final RoutePalette route;

  // CAMBIO (paletas de color): los dos métodos siguientes son nuevos.

  /// Los mismos colores con los seis de acento de [accents] y, si se dan, los
  /// de [route]. Fondo, superficie, textos, bordes y colores de aviso no cambian.
  AppColors withAccents(PaletteAccents accents, {RoutePalette? route}) => AppColors(
    background: background,
    surface: surface,
    primary: accents.primary,
    onPrimary: accents.onPrimary,
    secondary: accents.secondary,
    onSecondary: accents.onSecondary,
    tertiary: accents.tertiary,
    onTertiary: accents.onTertiary,
    textPrimary: textPrimary,
    textSecondary: textSecondary,
    textAlt: textAlt,
    success: success,
    warning: warning,
    low: low,
    danger: danger,
    border: border,
    route: route ?? this.route,
  );

  /// Color de texto o icono legible sobre un relleno de acento. Usa
  /// [preferred] si llega a [minContrast]; si no, el que más contraste de
  /// [textAlt] y [textPrimary].
  Color readableOn(
    Color fill, {
    required Color preferred,
    double minContrast = 3,
  }) {
    double contrast(Color color) {
      final a = color.computeLuminance() + 0.05;
      final b = fill.computeLuminance() + 0.05;
      return a > b ? a / b : b / a;
    }

    if (contrast(preferred) >= minContrast) return preferred;
    return contrast(textAlt) >= contrast(textPrimary) ? textAlt : textPrimary;
  }


  // CAMBIO (toques suaves): tonos derivados de los acentos. Se calculan aquí
  // para que todas las pantallas usen los mismos y sigan la paleta elegida.

  bool get _isDarkSurface => surface.computeLuminance() < 0.2;

  Color _tint(Color accent, double alpha) =>
      Color.alphaBlend(accent.withValues(alpha: alpha), surface);

  /// Relleno pastel (avatar, botones de lista, círculos de iconos, barras).
  Color get softFill => _tint(primary, 0.5);

  /// El mismo relleno con el color complementario y el intermedio.
  Color get softFillAlt => _tint(onTertiary, 0.45);
  Color get softFillMid => _tint(onPrimary, 0.4);

  /// Borde teñido.
  Color get softBorder => _tint(onPrimary, 0.6);

  /// Iconos y texto sobre los rellenos suaves.
  Color get onSoftFill => _isDarkSurface ? textPrimary : onSecondary;

  /// Títulos de sección y etiquetas con color.
  Color get softTitle => readableOn(
    surface,
    preferred: _isDarkSurface ? secondary : tertiary,
    minContrast: 4.5,
  );

  // main light palette: light blue, cyan, light yellow

  // static const light = AppColors(
  //   background: Color.fromARGB(255, 214, 232, 232),
  //   surface: Color.fromARGB(255, 120, 214, 99),
  //   primary:  Color.fromARGB(255, 4, 111, 154),
  //   secondary: Color.fromARGB(255, 82, 185, 244),
  //   textPrimary: Color(0xFF111111),
  //   textSecondary: Color(0xFF6B7280),
  //   success: Color.fromARGB(255, 15, 201, 242),
  //   warning: Color.fromARGB(255, 233, 154, 7),
  //   danger: Color.fromARGB(255, 245, 33, 33),
  //   border: Color(0xFFE5E7EB),
  // );

  static const light = AppColors(
    background: Color(0xFFEBEBEB),
    surface: Color(0xFFFAFAFA),
    primary:  Color(0xFFE4EC81),
    onPrimary:  Color(0xFF9BC43C),
    secondary: Color(0xFF56992F),
    onSecondary: Color(0xFF1B693C),
    tertiary: Color(0xFF115566),
    onTertiary: Color.fromARGB(255, 228, 190, 38),
    textPrimary: Color(0xFF1A1A1A),
    textSecondary: Color(0xFF4E4E4E),
    textAlt: Color(0xFFF2F2F2),
    success: Color.fromARGB(255, 21, 145, 33),
    warning: Color.fromARGB(255, 209, 145, 25),
    low: Colors.blue,
    danger: Color.fromARGB(255, 200, 25, 25),
    border: Color(0xFFE5E7EB),
  );

  static const dark = AppColors(
    background: Color(0xFF151912),
    surface: Color(0xFF212121),
    primary: Color.fromARGB(255, 5, 98, 50),
    onPrimary: Color.fromARGB(255, 12, 174, 31),
    secondary: Color.fromARGB(255, 12, 102, 93),
    onSecondary: Color.fromARGB(255, 10, 105, 85),
    tertiary: Color.fromARGB(255, 13, 72, 131),
    onTertiary: Color.fromARGB(255, 11, 18, 91),
    textPrimary: Color(0xFFF2F2F2),
    textSecondary: Color(0xFFCACACA),
    textAlt: Color(0xFF1A1A1A),
    success: Color.fromARGB(255, 131, 221, 48),
    warning: Color.fromARGB(255, 218, 144, 65),
    low: Color.fromARGB(255, 52, 144, 178),
    danger: Color.fromARGB(255, 213, 87, 62),
    border: Color.fromARGB(255, 199, 199, 199),
  );

  @override
  AppColors copyWith({
    Color? background,
    Color? surface,
    Color? onSurface,
    Color? primary,
    Color? onPrimary,
    Color? secondary,
    Color? onSecondary,
    Color? tertiary,
    Color? onTertiary,
    Color? textPrimary,
    Color? textSecondary,
    Color? textAlt,
    Color? success,
    Color? warning,
    Color? low,
    Color? danger,
    Color? border,
  }) {
    return AppColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      primary: primary ?? this.primary,
      onPrimary: primary ?? this.onPrimary,
      secondary: secondary ?? this.secondary,
      onSecondary: secondary ?? this.onSecondary,
      tertiary: tertiary ?? this.tertiary,
      onTertiary: onTertiary ?? this.onTertiary,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textAlt: textAlt ?? this.textAlt,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      low: low ?? this.low,
      danger: danger ?? this.danger,
      border: border ?? this.border,
      route: route,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      onSecondary: Color.lerp(onSecondary, other.onSecondary, t)!,
      tertiary: Color.lerp(tertiary, other.tertiary, t)!,
      onTertiary: Color.lerp(onTertiary, other.onTertiary, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textAlt: Color.lerp(textAlt, other.textAlt, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      low: Color.lerp(low, other.low, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      border: Color.lerp(border, other.border, t)!,
      route: t < 0.5 ? route : other.route,
    );
  }
}

// ---------------------------------------------------------------------
// CAMBIO (paletas de color): todo lo que sigue es nuevo.
// ---------------------------------------------------------------------

/// CAMBIO (notificaciones con color): clave con la que se guarda la paleta; las
/// notificaciones la leen sin cargar el tema completo.
const String palettePreferencesKey = 'theme_palette_v1';

/// Los seis colores que cambian de una paleta a otra.
@immutable
class PaletteAccents {
  const PaletteAccents({
    required this.primary,
    required this.onPrimary,
    required this.secondary,
    required this.onSecondary,
    required this.tertiary,
    required this.onTertiary,
  });

  final Color primary;
  final Color onPrimary;
  final Color secondary;
  final Color onSecondary;
  final Color tertiary;
  final Color onTertiary;
}

/// Paletas que se eligen en Perfil > Apariencia.
///
/// [original] son los colores de siempre ([AppColors.light] / [AppColors.dark]).
/// En claro, el pastel va en los rellenos (primary, onPrimary, onTertiary) y los
/// iconos y botones usan un tono profundo de la misma familia para leerse sobre
/// blanco. En oscuro, el pastel va en iconos y botones.
///
/// [id] es lo que se guarda en el teléfono: no cambiarlo.
enum AppPalette {
  original('original', 'Original'),
  logo(
    'logo',
    'Logo ULV',
    // Verde y azul petróleo del logo (análogos) con durazno (complementario).
    route: RoutePalette(
      onLightMap: RouteColors(
        line: Color(0xFF04708F),
        start: Color(0xFF3F7D33),
        end: Color(0xFFC2541F),
      ),
      onDarkMap: RouteColors.onDark(
        line: Color(0xFF8FD3E8),
        start: Color(0xFFB7DC7C),
        end: Color(0xFFFFC7A6),
      ),
    ),
    lightAccents: PaletteAccents(
      primary: Color(0xFFDCEBA8),
      onPrimary: Color(0xFFA5D48F),
      secondary: Color(0xFF04708F),
      onSecondary: Color(0xFF03536B),
      tertiary: Color(0xFF0C4A5E),
      onTertiary: Color(0xFFFFD0B5),
    ),
    darkAccents: PaletteAccents(
      primary: Color(0xFF34664B),
      onPrimary: Color(0xFF3F7A55),
      secondary: Color(0xFF8FD3E8),
      onSecondary: Color(0xFFC4ECF6),
      tertiary: Color(0xFFB7DC7C),
      onTertiary: Color(0xFF0C3F50),
    ),
  ),
  cyan(
    'cyan',
    'Cian',
    // Cian con coral (complementario).
    route: RoutePalette(
      onLightMap: RouteColors(
        line: Color(0xFF0B7782),
        start: Color(0xFF24506E),
        end: Color(0xFFC8503A),
      ),
      onDarkMap: RouteColors.onDark(
        line: Color(0xFF95DEE4),
        start: Color(0xFFA9CBE8),
        end: Color(0xFFFFB4A3),
      ),
    ),
    lightAccents: PaletteAccents(
      primary: Color(0xFFC3ECEF),
      onPrimary: Color(0xFF8FD6DC),
      secondary: Color(0xFF0B7782),
      onSecondary: Color(0xFF085962),
      tertiary: Color(0xFF24506E),
      onTertiary: Color(0xFFFFCBBF),
    ),
    darkAccents: PaletteAccents(
      primary: Color(0xFF25656C),
      onPrimary: Color(0xFF2A7178),
      secondary: Color(0xFF95DEE4),
      onSecondary: Color(0xFFCDF2F4),
      tertiary: Color(0xFFA9CBE8),
      onTertiary: Color(0xFF6E2417),
    ),
  ),
  green(
    'green',
    'Verde',
    // Verde hoja con rosa (complementario).
    route: RoutePalette(
      onLightMap: RouteColors(
        line: Color(0xFF39773F),
        start: Color(0xFF1D574C),
        end: Color(0xFFB63D68),
      ),
      onDarkMap: RouteColors.onDark(
        line: Color(0xFFAEDDA3),
        start: Color(0xFF9FD9CA),
        end: Color(0xFFF6B5CC),
      ),
    ),
    lightAccents: PaletteAccents(
      primary: Color(0xFFD3EDCB),
      onPrimary: Color(0xFFA4D89A),
      secondary: Color(0xFF39773F),
      onSecondary: Color(0xFF27562D),
      tertiary: Color(0xFF1D574C),
      onTertiary: Color(0xFFF8CBD6),
    ),
    darkAccents: PaletteAccents(
      primary: Color(0xFF396640),
      onPrimary: Color(0xFF417449),
      secondary: Color(0xFFAEDDA3),
      onSecondary: Color(0xFFDAF2D4),
      tertiary: Color(0xFF9FD9CA),
      onTertiary: Color(0xFF6A1F38),
    ),
  ),
  yellow(
    'yellow',
    'Amarillo',
    // Mantequilla y mostaza con índigo (complementario).
    route: RoutePalette(
      onLightMap: RouteColors(
        line: Color(0xFF816300),
        start: Color(0xFFA67C00),
        end: Color(0xFF474180),
      ),
      onDarkMap: RouteColors.onDark(
        line: Color(0xFFF3DA7C),
        start: Color(0xFFFBEEBB),
        end: Color(0xFFC3BDF2),
      ),
    ),
    lightAccents: PaletteAccents(
      primary: Color(0xFFFDF0AE),
      onPrimary: Color(0xFFF7DC7A),
      secondary: Color(0xFF816300),
      onSecondary: Color(0xFF5C4600),
      tertiary: Color(0xFF474180),
      onTertiary: Color(0xFFFCE588),
    ),
    darkAccents: PaletteAccents(
      primary: Color(0xFF6E5B19),
      onPrimary: Color(0xFF80691C),
      secondary: Color(0xFFF3DA7C),
      onSecondary: Color(0xFFFBEEBB),
      tertiary: Color(0xFFC3BDF2),
      onTertiary: Color(0xFF4A3A00),
    ),
  ),
  violet(
    'violet',
    'Violeta',
    // Lavanda con amarillo (complementario).
    route: RoutePalette(
      onLightMap: RouteColors(
        line: Color(0xFF6D4DAD),
        start: Color(0xFF3B3270),
        end: Color(0xFF9A7400),
      ),
      onDarkMap: RouteColors.onDark(
        line: Color(0xFFCBB8F2),
        start: Color(0xFFB9BDF5),
        end: Color(0xFFF3DA7C),
      ),
    ),
    lightAccents: PaletteAccents(
      primary: Color(0xFFE4D9F6),
      onPrimary: Color(0xFFC6B0EC),
      secondary: Color(0xFF6D4DAD),
      onSecondary: Color(0xFF4E3585),
      tertiary: Color(0xFF3B3270),
      onTertiary: Color(0xFFF8E7A0),
    ),
    darkAccents: PaletteAccents(
      primary: Color(0xFF654F9B),
      onPrimary: Color(0xFF7360AD),
      secondary: Color(0xFFCBB8F2),
      onSecondary: Color(0xFFE9E0FB),
      tertiary: Color(0xFFB9BDF5),
      onTertiary: Color(0xFF4E3F00),
    ),
  ),
  orange(
    'orange',
    'Naranja',
    // Durazno con azul (complementario).
    route: RoutePalette(
      onLightMap: RouteColors(
        line: Color(0xFFA44D18),
        start: Color(0xFFD9660F),
        end: Color(0xFF215474),
      ),
      onDarkMap: RouteColors.onDark(
        line: Color(0xFFFFC29A),
        start: Color(0xFFFFDC9C),
        end: Color(0xFFA7D0EC),
      ),
    ),
    lightAccents: PaletteAccents(
      primary: Color(0xFFFFDFC7),
      onPrimary: Color(0xFFFFC093),
      secondary: Color(0xFFA44D18),
      onSecondary: Color(0xFF79370F),
      tertiary: Color(0xFF215474),
      onTertiary: Color(0xFFFFDC9C),
    ),
    darkAccents: PaletteAccents(
      primary: Color(0xFF894D29),
      onPrimary: Color(0xFF995A32),
      secondary: Color(0xFFFFC29A),
      onSecondary: Color(0xFFFFE2CF),
      tertiary: Color(0xFFA7D0EC),
      onTertiary: Color(0xFF5C3300),
    ),
  ),
  pink(
    'pink',
    'Rosa',
    // Rosa con menta (complementario).
    route: RoutePalette(
      onLightMap: RouteColors(
        line: Color(0xFFA93D69),
        start: Color(0xFFC24A7C),
        end: Color(0xFF2B6357),
      ),
      onDarkMap: RouteColors.onDark(
        line: Color(0xFFF6B5CC),
        start: Color(0xFFFCE0EA),
        end: Color(0xFFA8DECB),
      ),
    ),
    lightAccents: PaletteAccents(
      primary: Color(0xFFFBD9E6),
      onPrimary: Color(0xFFF4AEC6),
      secondary: Color(0xFFA93D69),
      onSecondary: Color(0xFF802C4E),
      tertiary: Color(0xFF2B6357),
      onTertiary: Color(0xFFCBF0DD),
    ),
    darkAccents: PaletteAccents(
      primary: Color(0xFF8E4462),
      onPrimary: Color(0xFF9D4D6E),
      secondary: Color(0xFFF6B5CC),
      onSecondary: Color(0xFFFCE0EA),
      tertiary: Color(0xFFA8DECB),
      onTertiary: Color(0xFF134436),
    ),
  );

  const AppPalette(
    this.id,
    this.label, {
    this.lightAccents,
    this.darkAccents,
    this.route = RoutePalette.original,
  });

  final String id;
  final String label;

  /// null solo en [original].
  final PaletteAccents? lightAccents;
  final PaletteAccents? darkAccents;

  /// Colores de la ruta; los mismos en modo claro y oscuro.
  final RoutePalette route;

  AppColors get light => lightAccents == null
      ? AppColors.light
      : AppColors.light.withAccents(lightAccents!, route: route);

  AppColors get dark => darkAccents == null
      ? AppColors.dark
      : AppColors.dark.withAccents(darkAccents!, route: route);

  AppColors colorsFor(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;

  /// La paleta guardada; [original] si no hay ninguna o ya no existe.
  static AppPalette fromId(String? id) => values.firstWhere(
    (palette) => palette.id == id,
    orElse: () => original,
  );
}
