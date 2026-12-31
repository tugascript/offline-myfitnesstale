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

import '../../tokens/app_colors.dart';
import '../../tokens/build_context_tokens.dart';

enum AppSnackBarTone { info, success, error }

typedef AppSnackBarReporter = void Function(
  String message, {
  Duration duration,
  SnackBarAction? action,
  bool showCloseIcon,
  bool? persist,
});

/// Centralized toast/snackbar feedback helper replacing raw `ScaffoldMessenger`
/// + `SnackBar` boilerplate.
sealed class AppSnackBar {
  static final Expando<int> _messengerTokens = Expando<int>(
    'AppSnackBarMessengerToken',
  );

  static VoidCallback _showOnMessenger(
    ScaffoldMessengerState messenger,
    AppColorsExtension colors,
    String message, {
    AppSnackBarTone tone = AppSnackBarTone.info,
    Duration duration = const Duration(seconds: 4),
    SnackBarAction? action,
    bool showCloseIcon = true,
    bool? persist,
  }) {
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

    final token = (_messengerTokens[messenger] ?? 0) + 1;
    _messengerTokens[messenger] = token;
    // Clear queued entries and remove any currently visible/reversing snackbar
    // synchronously so the new bar becomes head immediately instead of queueing.
    messenger.clearSnackBars();
    messenger.removeCurrentSnackBar();
    final controller = messenger.showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: textColor != null ? TextStyle(color: textColor) : null,
        ),
        backgroundColor: backgroundColor,
        duration: duration,
        shape: const BeveledRectangleBorder(),
        action: action,
        showCloseIcon: showCloseIcon,
        closeIconColor: textColor,
        persist: persist,
      ),
    );

    var isClosed = false;
    var dismissScheduled = false;
    controller.closed.whenComplete(() {
      isClosed = true;
    });
    return () {
      if (isClosed ||
          dismissScheduled ||
          !messenger.mounted ||
          _messengerTokens[messenger] != token) {
        return;
      }
      dismissScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!isClosed &&
            messenger.mounted &&
            _messengerTokens[messenger] == token) {
          isClosed = true;
          messenger.clearSnackBars();
          messenger.removeCurrentSnackBar();
        }
      });
    };
  }

  static void showOnMessenger(
    ScaffoldMessengerState? messenger,
    AppColorsExtension colors,
    String message, {
    AppSnackBarTone tone = AppSnackBarTone.info,
    Duration duration = const Duration(seconds: 4),
    SnackBarAction? action,
    bool showCloseIcon = true,
    bool? persist,
  }) {
    if (messenger == null || !messenger.mounted) return;
    _showOnMessenger(
      messenger,
      colors,
      message,
      tone: tone,
      duration: duration,
      action: action,
      showCloseIcon: showCloseIcon,
      persist: persist,
    );
  }

  static Object? messengerOf(BuildContext context) {
    return ScaffoldMessenger.maybeOf(context);
  }

  static void hideCurrent(BuildContext context) {
    ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
  }

  /// Shows a snackbar and returns a callback that dismisses this specific
  /// snackbar (safe to call from `State.dispose`), or `null` when no
  /// `ScaffoldMessenger` is available.
  static VoidCallback? show(
    BuildContext context,
    String message, {
    AppSnackBarTone tone = AppSnackBarTone.info,
    Duration duration = const Duration(seconds: 4),
    SnackBarAction? action,
    bool showCloseIcon = true,
    bool? persist,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) {
      return null;
    }

    return _showOnMessenger(
      messenger,
      context.appColors,
      message,
      tone: tone,
      duration: duration,
      action: action,
      showCloseIcon: showCloseIcon,
      persist: persist,
    );
  }

  /// Shows an info snackbar and returns a dismiss callback safe to call from
  /// `State.dispose`.
  static VoidCallback? showInfo(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 4),
    SnackBarAction? action,
    bool showCloseIcon = true,
    bool? persist,
  }) {
    return show(
      context,
      message,
      tone: AppSnackBarTone.info,
      duration: duration,
      action: action,
      showCloseIcon: showCloseIcon,
      persist: persist,
    );
  }

  static void showSuccess(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 4),
    SnackBarAction? action,
    bool showCloseIcon = true,
    bool? persist,
  }) {
    show(
      context,
      message,
      tone: AppSnackBarTone.success,
      duration: duration,
      action: action,
      showCloseIcon: showCloseIcon,
      persist: persist,
    );
  }

  static void showError(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 4),
    SnackBarAction? action,
    bool showCloseIcon = true,
    bool? persist,
  }) {
    show(
      context,
      message,
      tone: AppSnackBarTone.error,
      duration: duration,
      action: action,
      showCloseIcon: showCloseIcon,
      persist: persist,
    );
  }

  static AppSnackBarReporter _captureReporter(
    BuildContext context, {
    required AppSnackBarTone tone,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) {
      return (
        String message, {
        Duration duration = const Duration(seconds: 4),
        SnackBarAction? action,
        bool showCloseIcon = true,
        bool? persist,
      }) {};
    }
    final colors = context.appColors;
    return (
      String message, {
      Duration duration = const Duration(seconds: 4),
      SnackBarAction? action,
      bool showCloseIcon = true,
      bool? persist,
    }) {
      if (!messenger.mounted) return;
      _showOnMessenger(
        messenger,
        colors,
        message,
        tone: tone,
        duration: duration,
        action: action,
        showCloseIcon: showCloseIcon,
        persist: persist,
      );
    };
  }

  /// Captures the enclosing [ScaffoldMessengerState] so async callbacks
  /// (such as snackbar actions) can still surface errors even if the
  /// originating widget context has been unmounted.
  static void Function(String message) captureErrorReporter(
    BuildContext context,
  ) {
    final report = _captureReporter(context, tone: AppSnackBarTone.error);
    return (String message) => report(message);
  }

  /// Captures the enclosing [ScaffoldMessengerState] so async flows can
  /// still display an info snackbar even if the initiating subtree unmounts
  /// during a loading transition (such as [AppSkeleton] toggling).
  static AppSnackBarReporter captureInfoReporter(BuildContext context) {
    return _captureReporter(context, tone: AppSnackBarTone.info);
  }
}
