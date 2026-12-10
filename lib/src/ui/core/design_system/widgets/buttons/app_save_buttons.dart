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
import 'app_elevated_button.dart';
import 'app_outlined_button.dart';

class AppSaveButtons extends StatelessWidget {
  final bool isLoading;
  final VoidCallback? onCancel;
  final VoidCallback? onSave;
  final String cancelLabel;
  final String saveLabel;

  const AppSaveButtons({
    super.key,
    this.isLoading = false,
    required this.onCancel,
    required this.onSave,
    this.cancelLabel = 'CANCEL',
    this.saveLabel = 'SAVE',
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return Row(
      children: [
        Expanded(
          child: AppOutlinedButton(
            onPressed: onCancel,
            isLoading: isLoading,
            label: cancelLabel,
            icon: Icons.cancel,
            isDestructive: true,
          ),
        ),
        SizedBox(width: sizes.halfSpacing),
        Expanded(
          child: AppElevatedButton(
            onPressed: onSave,
            isLoading: isLoading,
            label: saveLabel,
            icon: Icons.save,
          ),
        ),
      ],
    );
  }
}
