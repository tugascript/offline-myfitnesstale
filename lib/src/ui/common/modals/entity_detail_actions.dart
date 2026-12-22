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

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/design_system/design_system.dart';
import '../../core/view_models/states/common_state.dart';
import 'duplicate_entity_modal.dart';

/// Opens an entity edit screen via [GoRouter] when available, falling back to
/// [Navigator.push] in standalone widget tests.
Future<void> openEntityEditRoute(
  BuildContext context, {
  required String routeLocation,
  required Widget Function() fallbackBuilder,
}) async {
  final router = GoRouter.maybeOf(context);
  if (router != null) {
    await router.push(routeLocation);
  } else {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => fallbackBuilder()));
  }
}

/// Shows [showDuplicateEntityModal], displays a confirmation snackbar, and
/// replaces the current route with the duplicated entity's detail location.
Future<T?> duplicateEntityAndNavigate<T>(
  BuildContext context, {
  required String title,
  required String originalName,
  required Future<DuplicateEntityOutcome<T>> Function(String? name) onDuplicate,
  required String Function(T entity) nameOf,
  required String Function(T entity) locationOf,
}) async {
  final duplicated = await showDuplicateEntityModal<T>(
    context: context,
    title: title,
    originalName: originalName,
    onDuplicate: onDuplicate,
  );
  if (duplicated == null || !context.mounted) return null;
  AppSnackBar.showSuccess(context, 'Duplicated as "${nameOf(duplicated)}"');
  final router = GoRouter.maybeOf(context);
  if (router != null) {
    router.pushReplacement(locationOf(duplicated));
  }
  return duplicated;
}

/// Prompts for delete confirmation, invokes [onDelete], pops or redirects to
/// [fallbackRoute] on success, and optionally shows [successMessage].
Future<bool> confirmDeleteEntityAndPop(
  BuildContext context, {
  required String title,
  required String content,
  required Future<bool> Function() onDelete,
  required String fallbackRoute,
  String? successMessage,
}) async {
  final confirmed = await showAppConfirmationDialog(
    context: context,
    title: title,
    icon: Icons.delete,
    content: content,
    confirmLabel: 'Delete',
    isDestructive: true,
  );
  if (confirmed != true || !context.mounted) return false;
  final deleted = await onDelete();
  if (!deleted || !context.mounted) return false;
  final router = GoRouter.maybeOf(context);
  if (router != null) {
    if (router.canPop()) {
      router.pop();
    } else {
      router.go(fallbackRoute);
    }
  } else {
    Navigator.of(context).pop();
  }
  if (successMessage != null && context.mounted) {
    AppSnackBar.showSuccess(context, successMessage);
  }
  return true;
}
