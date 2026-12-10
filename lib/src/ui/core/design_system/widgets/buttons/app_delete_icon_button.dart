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
import 'app_icon_button.dart';

class AppDeleteIconButton extends StatelessWidget {
  final VoidCallback? onDelete;
  final bool isLoading;
  final AppIconButtonSize size;
  final String tooltip;

  const AppDeleteIconButton({
    super.key,
    required this.onDelete,
    this.isLoading = false,
    this.size = AppIconButtonSize.medium,
    this.tooltip = 'Delete',
  });

  @override
  Widget build(BuildContext context) {
    return AppIconButton(
      icon: Icons.delete,
      tooltip: tooltip,
      color: context.appColors.danger,
      isLoading: isLoading,
      onPressed: onDelete,
      size: size,
    );
  }
}
