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
import 'app_button_row.dart';
import 'app_elevated_button.dart';
import 'app_mutation_buttons.dart';
import 'app_outlined_button.dart';

class AppActionButtons extends StatelessWidget {
  final bool isLoading;
  final bool showMutationButtons;
  final VoidCallback? onStart;
  final String startLabel;
  final IconData startIcon;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onHistory;
  final String historyLabel;
  final IconData historyIcon;
  final VoidCallback? onSecondaryAction;
  final String? secondaryActionLabel;
  final IconData? secondaryActionIcon;
  final VoidCallback? onDuplicate;
  final String duplicateLabel;
  final IconData duplicateIcon;

  const AppActionButtons({
    super.key,
    this.isLoading = false,
    required this.showMutationButtons,
    this.onStart,
    this.startLabel = 'START',
    this.startIcon = Icons.play_arrow,
    this.onEdit,
    this.onDelete,
    this.onHistory,
    this.historyLabel = 'HISTORY',
    this.historyIcon = Icons.history,
    this.onSecondaryAction,
    this.secondaryActionLabel,
    this.secondaryActionIcon,
    this.onDuplicate,
    this.duplicateLabel = 'DUPLICATE',
    this.duplicateIcon = Icons.copy,
  }) : assert(
         onSecondaryAction == null || secondaryActionLabel != null,
         'secondaryActionLabel is required when onSecondaryAction is provided.',
       );

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final secondaryLabel = secondaryActionLabel;
    final outlinedActions = <Widget>[
      if (onSecondaryAction != null && secondaryLabel != null)
        AppOutlinedButton(
          isLoading: isLoading,
          onPressed: onSecondaryAction,
          label: secondaryLabel,
          icon: secondaryActionIcon,
        ),
      if (onDuplicate != null)
        AppOutlinedButton(
          isLoading: isLoading,
          onPressed: onDuplicate,
          label: duplicateLabel,
          icon: duplicateIcon,
        ),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: sizes.spacing,
      children: [
        AppButtonRow(
          children: [
            AppElevatedButton(
              isLoading: isLoading,
              onPressed: onStart,
              label: startLabel,
              icon: startIcon,
            ),
            AppElevatedButton(
              isLoading: isLoading,
              isSecondary: true,
              onPressed: onHistory,
              label: historyLabel,
              icon: historyIcon,
            ),
          ],
        ),
        if (outlinedActions.isNotEmpty) AppButtonRow(children: outlinedActions),
        if (showMutationButtons)
          AppMutationButtons(
            isLoading: isLoading,
            horizontalPadding: 0,
            onEdit: onEdit,
            onDelete: onDelete,
          ),
      ],
    );
  }
}
