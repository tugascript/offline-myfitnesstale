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

import '../../tokens/build_context_tokens.dart';
import '../layout/app_scaffold.dart';
import 'app_error_state.dart';

/// Standard full-screen error/not-found view for entity detail & edit screens.
class AppEntityErrorScreen extends StatelessWidget {
  final String entityName;
  final String? title;
  final String? errorDescription;
  final String actionLabel;
  final VoidCallback? onAction;

  const AppEntityErrorScreen({
    super.key,
    required this.entityName,
    this.title,
    this.errorDescription,
    this.actionLabel = 'Go Back',
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return AppScaffold(
      title: title ?? 'Unknown $entityName',
      scrollable: true,
      body: AppErrorState(
        title: errorDescription ?? '$entityName not found',
        iconColor: colors.textSubtle,
        actionLabel: actionLabel,
        onAction:
            onAction ??
            () {
              final router = GoRouter.maybeOf(context);
              if (router != null) {
                if (router.canPop()) {
                  router.pop();
                } else {
                  router.go('/');
                }
                return;
              }
              Navigator.of(context).maybePop();
            },
      ),
    );
  }
}
