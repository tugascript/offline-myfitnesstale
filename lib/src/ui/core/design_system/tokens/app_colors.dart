// Copyright (C) 2026 Afonso Barracha
//
// This file is part of My Fitness Tale.
//
// My Fitness Tale is free software: you can redistribute it and/or modify
// it under the terms of the GNU General Public License as published by
// the Free Software Foundation, either version 3 of the License, or
// (at your option) any later version.
//
// My Fitness Tale is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
// GNU General Public License for more details.
//
// You should have received a copy of the GNU General Public License
// along with My Fitness Tale.  If not, see <https://www.gnu.org/licenses/>.

import 'package:material_ui/material_ui.dart';

const int kPrimaryOrangeValue = 0xFFDB7B5B;
const Color kPrimaryOrange200 = Color(0xFFEDB8A9);
const Color kPrimaryOrange900 = Color(0xFFC14B23);

const MaterialColor kPrimaryOrangeSwatch = MaterialColor(
  kPrimaryOrangeValue,
  <int, Color>{
    50: Color(0xFFF9E6E1),
    100: Color(0xFFF3CFC5),
    200: kPrimaryOrange200,
    300: Color(0xFFE7A08C),
    400: Color(0xFFE18970),
    500: Color(kPrimaryOrangeValue),
    600: Color(0xFFD86F4D),
    700: Color(0xFFD26441),
    800: Color(0xFFCC5935),
    900: kPrimaryOrange900,
  },
);

/// Semantic color tokens exposed on [ThemeData] via [ThemeExtension].
///
/// Always access through `context.appColors` rather than branching on
/// `theme.brightness` inline or hardcoding `Colors.grey[...]` / `Colors.red`.
@immutable
final class AppColorsExtension extends ThemeExtension<AppColorsExtension> {
  final Color primary;
  final Color primaryEmphasis;
  final Color secondary;
  final Color scaffoldBackground;
  final Color surface;
  final Color surfaceVariant;
  final Color border;
  final Color borderSubtle;
  final Color divider;
  final Color textPrimary;
  final Color textMuted;
  final Color textSubtle;
  final Color onPrimary;
  final Color disabled;
  final Color danger;
  final Color onDanger;
  final Color success;
  final Color onSuccess;
  final Color warning;
  final Color info;
  final Color water;
  final Color accentPurple;
  final Color accentTeal;
  final Color accentOrange;
  final Color accentDeepOrange;
  final Color accentLightGreen;
  final Color accentAmber;
  final Color musclePrimary;
  final Color muscleSecondary;
  final Color muscleNeutral;
  final Color muscleOutline;
  final Color scrim;

  const AppColorsExtension({
    required this.primary,
    required this.primaryEmphasis,
    required this.secondary,
    required this.scaffoldBackground,
    required this.surface,
    required this.surfaceVariant,
    required this.border,
    required this.borderSubtle,
    required this.divider,
    required this.textPrimary,
    required this.textMuted,
    required this.textSubtle,
    required this.onPrimary,
    required this.disabled,
    required this.danger,
    required this.onDanger,
    required this.success,
    required this.onSuccess,
    required this.warning,
    required this.info,
    required this.water,
    required this.accentPurple,
    required this.accentTeal,
    required this.accentOrange,
    required this.accentDeepOrange,
    required this.accentLightGreen,
    required this.accentAmber,
    required this.musclePrimary,
    required this.muscleSecondary,
    required this.muscleNeutral,
    required this.muscleOutline,
    required this.scrim,
  });

  static final AppColorsExtension light = AppColorsExtension(
    primary: const Color(kPrimaryOrangeValue),
    primaryEmphasis: const Color(0xFFB5431C),
    secondary: Colors.orangeAccent,
    scaffoldBackground: Colors.grey.shade100,
    surface: Colors.white,
    surfaceVariant: Colors.grey.shade200,
    border: Colors.grey.shade400,
    borderSubtle: Colors.grey.shade300,
    divider: Colors.grey.shade300,
    textPrimary: Colors.black,
    textMuted: Colors.grey.shade800,
    textSubtle: Colors.grey.shade600,
    onPrimary: Colors.black,
    disabled: Colors.grey.shade600,
    danger: Colors.red.shade700,
    onDanger: Colors.white,
    success: Colors.green.shade800,
    onSuccess: Colors.white,
    warning: const Color(0xFF8A4B00),
    info: Colors.blue.shade700,
    water: Colors.cyan.shade900,
    accentPurple: Colors.purple.shade700,
    accentTeal: Colors.teal.shade800,
    accentOrange: const Color(0xFFB34700),
    accentDeepOrange: Colors.deepOrange.shade900,
    accentLightGreen: Colors.lightGreen.shade900,
    accentAmber: const Color(0xFF8C6200),
    musclePrimary: const Color(0xFFB5431C),
    muscleSecondary: const Color(0xFFE8925E),
    muscleNeutral: const Color(0xFFD9D9D9),
    muscleOutline: const Color(0xFF6E6E6E),
    scrim: Colors.black,
  );

  static final AppColorsExtension dark = AppColorsExtension(
    primary: const Color(kPrimaryOrangeValue),
    primaryEmphasis: const Color(kPrimaryOrangeValue),
    secondary: Colors.orangeAccent,
    scaffoldBackground: Colors.grey.shade900,
    surface: Colors.black,
    surfaceVariant: Colors.grey.shade800,
    border: Colors.grey.shade700,
    borderSubtle: Colors.grey.shade800,
    divider: Colors.grey.shade800,
    textPrimary: Colors.white,
    textMuted: Colors.grey.shade400,
    textSubtle: Colors.grey.shade400,
    onPrimary: Colors.black,
    disabled: Colors.grey.shade400,
    danger: Colors.red.shade400,
    onDanger: Colors.black,
    success: Colors.green.shade400,
    onSuccess: Colors.black,
    warning: Colors.amber.shade400,
    info: Colors.blue.shade400,
    water: Colors.cyan.shade300,
    accentPurple: Colors.purple.shade300,
    accentTeal: Colors.teal.shade300,
    accentOrange: Colors.orange.shade300,
    accentDeepOrange: Colors.deepOrange.shade300,
    accentLightGreen: Colors.lightGreen.shade300,
    accentAmber: Colors.amber.shade300,
    musclePrimary: const Color(0xFFFF8A5B),
    muscleSecondary: const Color(0xFFC8643B),
    muscleNeutral: const Color(0xFF3A3A3A),
    muscleOutline: const Color(0xFF7A7A7A),
    scrim: Colors.black,
  );

  static AppColorsExtension fromBrightness(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;

  @override
  AppColorsExtension copyWith({
    Color? primary,
    Color? primaryEmphasis,
    Color? secondary,
    Color? scaffoldBackground,
    Color? surface,
    Color? surfaceVariant,
    Color? border,
    Color? borderSubtle,
    Color? divider,
    Color? textPrimary,
    Color? textMuted,
    Color? textSubtle,
    Color? onPrimary,
    Color? disabled,
    Color? danger,
    Color? onDanger,
    Color? success,
    Color? onSuccess,
    Color? warning,
    Color? info,
    Color? water,
    Color? accentPurple,
    Color? accentTeal,
    Color? accentOrange,
    Color? accentDeepOrange,
    Color? accentLightGreen,
    Color? accentAmber,
    Color? musclePrimary,
    Color? muscleSecondary,
    Color? muscleNeutral,
    Color? muscleOutline,
    Color? scrim,
  }) {
    return AppColorsExtension(
      primary: primary ?? this.primary,
      primaryEmphasis: primaryEmphasis ?? this.primaryEmphasis,
      secondary: secondary ?? this.secondary,
      scaffoldBackground: scaffoldBackground ?? this.scaffoldBackground,
      surface: surface ?? this.surface,
      surfaceVariant: surfaceVariant ?? this.surfaceVariant,
      border: border ?? this.border,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      divider: divider ?? this.divider,
      textPrimary: textPrimary ?? this.textPrimary,
      textMuted: textMuted ?? this.textMuted,
      textSubtle: textSubtle ?? this.textSubtle,
      onPrimary: onPrimary ?? this.onPrimary,
      disabled: disabled ?? this.disabled,
      danger: danger ?? this.danger,
      onDanger: onDanger ?? this.onDanger,
      success: success ?? this.success,
      onSuccess: onSuccess ?? this.onSuccess,
      warning: warning ?? this.warning,
      info: info ?? this.info,
      water: water ?? this.water,
      accentPurple: accentPurple ?? this.accentPurple,
      accentTeal: accentTeal ?? this.accentTeal,
      accentOrange: accentOrange ?? this.accentOrange,
      accentDeepOrange: accentDeepOrange ?? this.accentDeepOrange,
      accentLightGreen: accentLightGreen ?? this.accentLightGreen,
      accentAmber: accentAmber ?? this.accentAmber,
      musclePrimary: musclePrimary ?? this.musclePrimary,
      muscleSecondary: muscleSecondary ?? this.muscleSecondary,
      muscleNeutral: muscleNeutral ?? this.muscleNeutral,
      muscleOutline: muscleOutline ?? this.muscleOutline,
      scrim: scrim ?? this.scrim,
    );
  }

  @override
  AppColorsExtension lerp(ThemeExtension<AppColorsExtension>? other, double t) {
    if (other is! AppColorsExtension) {
      return this;
    }
    return AppColorsExtension(
      primary: Color.lerp(primary, other.primary, t) ?? primary,
      primaryEmphasis:
          Color.lerp(primaryEmphasis, other.primaryEmphasis, t) ??
          primaryEmphasis,
      secondary: Color.lerp(secondary, other.secondary, t) ?? secondary,
      scaffoldBackground:
          Color.lerp(scaffoldBackground, other.scaffoldBackground, t) ??
          scaffoldBackground,
      surface: Color.lerp(surface, other.surface, t) ?? surface,
      surfaceVariant:
          Color.lerp(surfaceVariant, other.surfaceVariant, t) ?? surfaceVariant,
      border: Color.lerp(border, other.border, t) ?? border,
      borderSubtle:
          Color.lerp(borderSubtle, other.borderSubtle, t) ?? borderSubtle,
      divider: Color.lerp(divider, other.divider, t) ?? divider,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t) ?? textPrimary,
      textMuted: Color.lerp(textMuted, other.textMuted, t) ?? textMuted,
      textSubtle: Color.lerp(textSubtle, other.textSubtle, t) ?? textSubtle,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t) ?? onPrimary,
      disabled: Color.lerp(disabled, other.disabled, t) ?? disabled,
      danger: Color.lerp(danger, other.danger, t) ?? danger,
      onDanger: Color.lerp(onDanger, other.onDanger, t) ?? onDanger,
      success: Color.lerp(success, other.success, t) ?? success,
      onSuccess: Color.lerp(onSuccess, other.onSuccess, t) ?? onSuccess,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      info: Color.lerp(info, other.info, t) ?? info,
      water: Color.lerp(water, other.water, t) ?? water,
      accentPurple:
          Color.lerp(accentPurple, other.accentPurple, t) ?? accentPurple,
      accentTeal: Color.lerp(accentTeal, other.accentTeal, t) ?? accentTeal,
      accentOrange:
          Color.lerp(accentOrange, other.accentOrange, t) ?? accentOrange,
      accentDeepOrange:
          Color.lerp(accentDeepOrange, other.accentDeepOrange, t) ??
          accentDeepOrange,
      accentLightGreen:
          Color.lerp(accentLightGreen, other.accentLightGreen, t) ??
          accentLightGreen,
      accentAmber: Color.lerp(accentAmber, other.accentAmber, t) ?? accentAmber,
      musclePrimary:
          Color.lerp(musclePrimary, other.musclePrimary, t) ?? musclePrimary,
      muscleSecondary:
          Color.lerp(muscleSecondary, other.muscleSecondary, t) ??
          muscleSecondary,
      muscleNeutral:
          Color.lerp(muscleNeutral, other.muscleNeutral, t) ?? muscleNeutral,
      muscleOutline:
          Color.lerp(muscleOutline, other.muscleOutline, t) ?? muscleOutline,
      scrim: Color.lerp(scrim, other.scrim, t) ?? scrim,
    );
  }
}
