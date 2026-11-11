import 'package:flutter/material.dart';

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
    );
  }
}