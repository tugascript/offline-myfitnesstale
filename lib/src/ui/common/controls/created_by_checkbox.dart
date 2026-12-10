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

import '../../../data/utils/enums.dart';
import '../../core/design_system/design_system.dart';

class CreatedByCheckbox extends StatelessWidget {
  final CreatedBy? value;
  final ValueChanged<CreatedBy?> onChanged;
  final String? tooltip;
  final AppIconButtonSize size;

  const CreatedByCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
    this.tooltip,
    this.size = AppIconButtonSize.medium,
  });

  @override
  Widget build(BuildContext context) {
    final isUser = value == CreatedBy.user;

    return AppIconButton(
      icon: isUser ? Icons.person : Icons.person_outline,
      color: context.appTheme.colorScheme.secondary,
      tooltip:
          tooltip ?? (isUser ? 'Show all items' : 'Filter by created by user'),
      onPressed: () => onChanged(isUser ? null : CreatedBy.user),
      size: size,
    );
  }
}
