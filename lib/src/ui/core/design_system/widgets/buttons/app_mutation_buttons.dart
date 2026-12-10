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
import 'app_outlined_button.dart';

class AppMutationButtons extends StatelessWidget {
  final bool isLoading;
  final double? horizontalPadding;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const AppMutationButtons({
    super.key,
    this.isLoading = false,
    required this.onEdit,
    required this.onDelete,
    this.horizontalPadding,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPadding ?? sizes.thirdPadding,
      ),
      child: Row(
        children: [
          Expanded(
            child: AppOutlinedButton(
              isLoading: isLoading,
              onPressed: onEdit,
              label: 'EDIT',
              icon: Icons.edit,
            ),
          ),
          SizedBox(width: sizes.spacing),
          Expanded(
            child: AppOutlinedButton(
              isLoading: isLoading,
              onPressed: onDelete,
              label: 'DELETE',
              icon: Icons.delete,
              isDestructive: true,
            ),
          ),
        ],
      ),
    );
  }
}
