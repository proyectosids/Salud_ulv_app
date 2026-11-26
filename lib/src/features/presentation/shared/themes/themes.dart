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

  static ThemeData light = ThemeData(
    useMaterial3: true,
    textTheme: textTheme,
    dialogTheme: _dialogTheme(AppColors.light),
    brightness: Brightness.light,
    scaffoldBackgroundColor: AppColors.light.background,
    colorScheme: ColorScheme.light(
      primary: AppColors.light.primary,
      onPrimary: AppColors.light.secondary,
      secondary: AppColors.light.secondary,
      onSecondary: AppColors.light.onSecondary,
      tertiary: AppColors.light.tertiary,
      onTertiary: AppColors.light.onTertiary,
      surface: AppColors.light.surface,
      error: AppColors.light.danger,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      focusColor: AppColors.light.primary,
      fillColor: AppColors.light.surface,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 14,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
    ),
    extensions: const [
      AppColors.light,
      AppSpacing.standard,
      AppFonts.standard,
      AppIconSizes.standard,
      AppShadows.standard,
    ],
  );

  static ThemeData dark = ThemeData(
    useMaterial3: true,
    textTheme: textTheme,
    dialogTheme: _dialogTheme(AppColors.dark),
    brightness: Brightness.dark,
    scaffoldBackgroundColor: const Color.fromARGB(255, 0, 0, 0),
    colorScheme: ColorScheme.dark(
      surface: AppColors.dark.surface,
      primary: AppColors.dark.primary,
      onPrimary: AppColors.dark.secondary,
      secondary: AppColors.dark.secondary,
      onSecondary: AppColors.dark.onSecondary,
      tertiary: AppColors.dark.tertiary,
      onTertiary: AppColors.dark.onTertiary,
      error: AppColors.dark.danger,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      focusColor: AppColors.dark.primary,
      fillColor: AppColors.dark.surface,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 14,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
    ),
    extensions: const [
      AppColors.dark,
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

  ThemeMode _mode = ThemeMode.system;

  ThemeMode get mode => _mode;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();

    _mode = switch (prefs.getString(_preferencesKey)) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };

    notifyListeners();
  }

  Future<void> setMode(ThemeMode mode) async {
    if (_mode == mode) return;

    _mode = mode;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_preferencesKey, mode.name);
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
