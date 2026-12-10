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

import '../../tokens/build_context_tokens.dart';

enum AppSnackBarTone { info, success, error }

/// Centralized toast/snackbar feedback helper replacing raw `ScaffoldMessenger`
/// + `SnackBar` boilerplate.
sealed class AppSnackBar {
  static void show(
    BuildContext context,
    String message, {
    AppSnackBarTone tone = AppSnackBarTone.info,
    Duration duration = const Duration(seconds: 4),
    SnackBarAction? action,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) {
      return;
    }

    final colors = context.appColors;
    final backgroundColor = switch (tone) {
      AppSnackBarTone.info => null,
      AppSnackBarTone.success => colors.success,
      AppSnackBarTone.error => colors.danger,
    };

    final textColor = switch (tone) {
      AppSnackBarTone.info => null,
      AppSnackBarTone.success => colors.onSuccess,
      AppSnackBarTone.error => colors.onDanger,
    };

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            message,
            style: textColor != null ? TextStyle(color: textColor) : null,
          ),
          backgroundColor: backgroundColor,
          duration: duration,
          shape: const BeveledRectangleBorder(),
          action: action,
        ),
      );
  }

  static void showInfo(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 4),
    SnackBarAction? action,
  }) {
    show(
      context,
      message,
      tone: AppSnackBarTone.info,
      duration: duration,
      action: action,
    );
  }

  static void showSuccess(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 4),
    SnackBarAction? action,
  }) {
    show(
      context,
      message,
      tone: AppSnackBarTone.success,
      duration: duration,
      action: action,
    );
  }

  static void showError(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 4),
    SnackBarAction? action,
  }) {
    show(
      context,
      message,
      tone: AppSnackBarTone.error,
      duration: duration,
      action: action,
    );
  }
}
