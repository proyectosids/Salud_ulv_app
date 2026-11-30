import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/icon_sizes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/spacers.dart';

final TextTheme textTheme = GoogleFonts.commissionerTextTheme();

class AppTheme {
  AppTheme._();

  // CAMBIO: sin esto el título y el texto de AlertDialog salían en negro en
  // modo oscuro (color que trae el textTheme).
  static DialogThemeData _dialogTheme(AppColors colors) => DialogThemeData(
    backgroundColor: colors.surface,
    // Con tamaño explícito: sin él el título queda igual que el texto.
    titleTextStyle: textTheme.headlineSmall?.copyWith(color: colors.textPrimary, fontSize: 24),
    contentTextStyle: textTheme.bodyMedium?.copyWith(color: colors.textPrimary, fontSize: 14),
  );

  // CAMBIO (paletas de color): los temas se arman a partir de la paleta
  // elegida. [light] y [dark] siguen siendo los de la paleta original.
  static final ThemeData light = lightFor(AppPalette.original);
  static final ThemeData dark = darkFor(AppPalette.original);

  static ThemeData lightFor(AppPalette palette) =>
      _lightTheme(palette.light);

  static ThemeData darkFor(AppPalette palette) => _darkTheme(palette.dark);

  static ThemeData _lightTheme(AppColors colors) => ThemeData(
    useMaterial3: true,
    textTheme: textTheme,
    dialogTheme: _dialogTheme(colors),
    brightness: Brightness.light,
    scaffoldBackgroundColor: colors.background,
    colorScheme: ColorScheme.light(
      primary: colors.primary,
      onPrimary: colors.secondary,
      secondary: colors.secondary,
      onSecondary: colors.onSecondary,
      tertiary: colors.tertiary,
      onTertiary: colors.onTertiary,
      surface: colors.surface,
      error: colors.danger,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      focusColor: colors.primary,
      fillColor: colors.surface,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 14,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
    ),
    extensions: [
      colors,
      AppSpacing.standard,
      AppFonts.standard,
      AppIconSizes.standard,
      AppShadows.standard,
    ],
  );

  static ThemeData _darkTheme(AppColors colors) => ThemeData(
    useMaterial3: true,
    textTheme: textTheme,
    dialogTheme: _dialogTheme(colors),
    brightness: Brightness.dark,
    scaffoldBackgroundColor: const Color.fromARGB(255, 0, 0, 0),
    colorScheme: ColorScheme.dark(
      surface: colors.surface,
      primary: colors.primary,
      onPrimary: colors.secondary,
      secondary: colors.secondary,
      onSecondary: colors.onSecondary,
      tertiary: colors.tertiary,
      onTertiary: colors.onTertiary,
      error: colors.danger,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      focusColor: colors.primary,
      fillColor: colors.surface,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 14,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
    ),
    extensions: [
      colors,
      AppSpacing.standard,
      AppFonts.standard,
      AppIconSizes.standard,
      AppShadows.dark,
    ],
  );
}

// ---------------------------------------------------------------------
// THEME CONTROLLER
// ---------------------------------------------------------------------

class ThemeController extends ChangeNotifier {
  static const String _preferencesKey = 'theme_mode_v1';

  // CAMBIO (paletas de color): la paleta elegida se guarda aparte del modo.
  static const String _paletteKey = palettePreferencesKey;

  ThemeMode _mode = ThemeMode.system;
  AppPalette _palette = AppPalette.original;

  ThemeMode get mode => _mode;
  AppPalette get palette => _palette;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();

    _mode = switch (prefs.getString(_preferencesKey)) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    _palette = AppPalette.fromId(prefs.getString(_paletteKey));

    notifyListeners();
  }

  Future<void> setMode(ThemeMode mode) async {
    if (_mode == mode) return;

    _mode = mode;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_preferencesKey, mode.name);
  }

  Future<void> setPalette(AppPalette palette) async {
    if (_palette == palette) return;

    _palette = palette;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_paletteKey, palette.id);
  }

  Future<void> toggle() async {
    await setMode(
      _mode == ThemeMode.dark
          ? ThemeMode.light
          : ThemeMode.dark,
    );
  }
}

// ---------------------------------------------------------------------
// THEME SCOPE
// ---------------------------------------------------------------------

class ThemeControllerScope extends InheritedNotifier<ThemeController> {
  const ThemeControllerScope({
    super.key,
    required ThemeController controller,
    required super.child,
  }) : super(notifier: controller);

  static ThemeController of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<ThemeControllerScope>();

    assert(scope != null, 'ThemeControllerScope not found.');

    return scope!.notifier!;
  }
}

// ---------------------------------------------------------------------
// THEME EXTENSIONS
// ---------------------------------------------------------------------

extension ThemeContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
  AppSpacing get spacing => Theme.of(this).extension<AppSpacing>()!;
  AppFonts get fonts => Theme.of(this).extension<AppFonts>()!;
  AppIconSizes get iconSize => Theme.of(this).extension<AppIconSizes>()!;
}
