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

import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/utils/enums.dart';
import '../design_system/tokens/app_colors.dart';
import '../design_system/widgets/inputs/input_decoration_helpers.dart';

sealed class ThemeGenerator {
  // google_fonts 9 types its TextTheme against material_ui. Apply individual
  // font styles to Flutter's TextTheme while preserving its colors and metrics.
  static TextTheme _robotoMonoTextTheme(TextTheme base) => base.copyWith(
    displayLarge: GoogleFonts.robotoMono(textStyle: base.displayLarge),
    displayMedium: GoogleFonts.robotoMono(textStyle: base.displayMedium),
    displaySmall: GoogleFonts.robotoMono(textStyle: base.displaySmall),
    headlineLarge: GoogleFonts.robotoMono(textStyle: base.headlineLarge),
    headlineMedium: GoogleFonts.robotoMono(textStyle: base.headlineMedium),
    headlineSmall: GoogleFonts.robotoMono(textStyle: base.headlineSmall),
    titleLarge: GoogleFonts.robotoMono(textStyle: base.titleLarge),
    titleMedium: GoogleFonts.robotoMono(textStyle: base.titleMedium),
    titleSmall: GoogleFonts.robotoMono(textStyle: base.titleSmall),
    bodyLarge: GoogleFonts.robotoMono(textStyle: base.bodyLarge),
    bodyMedium: GoogleFonts.robotoMono(textStyle: base.bodyMedium),
    bodySmall: GoogleFonts.robotoMono(textStyle: base.bodySmall),
    labelLarge: GoogleFonts.robotoMono(textStyle: base.labelLarge),
    labelMedium: GoogleFonts.robotoMono(textStyle: base.labelMedium),
    labelSmall: GoogleFonts.robotoMono(textStyle: base.labelSmall),
  );

  static ThemeData themeFromContext(
    BuildContext context, {
    ThemeType? themeOverride,
  }) {
    if (themeOverride == ThemeType.light) {
      return _lightTheme;
    }
    if (themeOverride == ThemeType.dark) {
      return _darkTheme;
    }
    return MediaQuery.platformBrightnessOf(context) == Brightness.dark
        ? _darkTheme
        : _lightTheme;
  }

  static ThemeData get defaultTheme => _lightTheme;

  static ThemeData get lightTheme => _lightTheme;

  static ThemeData get darkTheme => _darkTheme;

  static ThemeData _buildTheme({
    required Brightness brightness,
    required AppColorsExtension appColors,
  }) {
    final isDark = brightness == Brightness.dark;
    final baseTextTheme = isDark
        ? ThemeData.dark().textTheme
        : ThemeData.light().textTheme;

    final colorScheme = ColorScheme.fromSwatch(
      primarySwatch: kPrimaryOrangeSwatch,
      accentColor: appColors.secondary,
      brightness: brightness,
      backgroundColor: appColors.surface,
      cardColor: appColors.surface,
    ).copyWith(secondary: appColors.secondary);

    const sharpShape = BeveledRectangleBorder();

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      primarySwatch: kPrimaryOrangeSwatch,
      primaryColorDark: isDark ? Colors.black : null,
      primaryColor: appColors.primary,
      colorScheme: colorScheme,
      extensions: <ThemeExtension<dynamic>>[appColors],
      textTheme: _robotoMonoTextTheme(baseTextTheme).copyWith(
        displayLarge: GoogleFonts.majorMonoDisplay(
          fontSize: 36.0,
          fontWeight: FontWeight.bold,
        ),
        titleLarge: GoogleFonts.majorMonoDisplay(
          fontSize: 22.0,
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: GoogleFonts.robotoMono(
          fontSize: 16.0,
          fontWeight: FontWeight.w500,
        ),
        bodyMedium: GoogleFonts.robotoMono(fontSize: 14.0),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: appSharpInputBorder(appColors.secondary),
        enabledBorder: appSharpInputBorder(appColors.secondary),
        focusedBorder: appSharpInputBorder(appColors.secondary, width: 2.0),
        disabledBorder: appSharpInputBorder(appColors.disabled),
        labelStyle: TextStyle(color: appColors.primaryEmphasis),
        isDense: true,
      ),
      buttonTheme: ButtonThemeData(
        buttonColor: appColors.primary,
        shape: sharpShape,
        textTheme: ButtonTextTheme.primary,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(shape: sharpShape),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(shape: sharpShape),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(shape: sharpShape),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: sharpShape),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(shape: sharpShape),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(shape: const WidgetStatePropertyAll(sharpShape)),
      ),
      chipTheme: ChipThemeData(shape: sharpShape),
      scaffoldBackgroundColor: appColors.scaffoldBackground,
      appBarTheme: AppBarTheme(
        elevation: 0,
        backgroundColor: appColors.surface,
        titleTextStyle: GoogleFonts.majorMonoDisplay(
          color: isDark ? kPrimaryOrangeSwatch : Colors.black,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
        iconTheme: IconThemeData(
          color: isDark ? appColors.secondary : Colors.black,
        ),
      ),
      cardTheme: CardThemeData(
        color: appColors.surface,
        shape: sharpShape,
        elevation: 0,
      ),
      iconTheme: IconThemeData(
        color: isDark ? appColors.secondary : Colors.black,
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        selectedItemColor: appColors.primaryEmphasis,
        unselectedItemColor: appColors.textSubtle,
        backgroundColor: appColors.surface,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        foregroundColor: appColors.onPrimary,
        backgroundColor: appColors.secondary,
        shape: sharpShape,
      ),
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return appColors.primary;
          }
          return Colors.grey.withValues(alpha: 0.2);
        }),
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return Colors.white;
          }
          return Colors.grey;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return null;
          }
          return Colors.grey.withValues(alpha: 0.5);
        }),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: sharpShape,
        fillColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (states.contains(WidgetState.disabled)) {
            return null;
          }
          if (states.contains(WidgetState.selected)) {
            return appColors.primary;
          }
          return null;
        }),
      ),
      expansionTileTheme: const ExpansionTileThemeData(
        shape: Border(),
        collapsedShape: Border(),
      ),
      dialogTheme: const DialogThemeData(shape: sharpShape),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: appColors.surface,
        shape: sharpShape,
      ),
      snackBarTheme: const SnackBarThemeData(
        shape: sharpShape,
        showCloseIcon: true,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: appColors.surface,
        shape: sharpShape,
      ),
      dividerTheme: DividerThemeData(color: appColors.divider, thickness: 1),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: appColors.surface,
        shape: sharpShape,
        rangePickerBackgroundColor: appColors.surface,
        rangePickerShape: sharpShape,
        dayShape: const WidgetStatePropertyAll(sharpShape),
        yearShape: const WidgetStatePropertyAll(sharpShape),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: appColors.surface,
        shape: sharpShape,
        hourMinuteShape: sharpShape,
        dayPeriodShape: sharpShape,
      ),
    );
  }

  static final ThemeData _darkTheme = _buildTheme(
    brightness: Brightness.dark,
    appColors: AppColorsExtension.dark,
  );

  static final ThemeData _lightTheme = _buildTheme(
    brightness: Brightness.light,
    appColors: AppColorsExtension.light,
  );
}
