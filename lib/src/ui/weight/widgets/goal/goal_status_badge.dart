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

import '../../../../data/utils/display_names.dart';
import '../../../../data/utils/enums.dart';
import '../../../core/design_system/design_system.dart';

class GoalStatusBadge extends StatelessWidget {
  final ProgressStatus? status;
  final bool isCompact;
  final FontWeight fontWeight;

  const GoalStatusBadge({
    super.key,
    required this.status,
    this.isCompact = false,
    this.fontWeight = FontWeight.normal,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return AppBadge(
      label: EnumDisplayNames.getProgressStatusDisplayName(status),
      icon: _statusIcon(),
      color: _statusColor(colors),
      isCompact: isCompact,
      fontWeight: fontWeight,
    );
  }

  Color _statusColor(AppColorsExtension colors) {
    switch (status) {
      case ProgressStatus.inProgress:
        return colors.warning;
      case ProgressStatus.abandoned:
        return colors.danger;
      case ProgressStatus.completed:
        return colors.success;
      default:
        return colors.textSubtle;
    }
  }

  IconData _statusIcon() {
    switch (status) {
      case ProgressStatus.inProgress:
        return Icons.autorenew;
      case ProgressStatus.abandoned:
        return Icons.close;
      case ProgressStatus.completed:
        return Icons.check;
      default:
        return Icons.help;
    }
  }
}
