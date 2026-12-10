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
import '../utils/progress_status_presentation.dart';

class ProgressStatusBadge extends StatelessWidget {
  final ProgressStatus status;
  final bool isCompact;
  final FontWeight fontWeight;

  const ProgressStatusBadge({
    super.key,
    required this.status,
    this.isCompact = true,
    this.fontWeight = FontWeight.bold,
  });

  @override
  Widget build(BuildContext context) {
    final presentation = ProgressStatusPresentation.fromStatus(
      status,
      context.appTheme.brightness,
    );

    return AppBadge(
      label: presentation.label,
      icon: presentation.icon,
      color: presentation.color,
      isCompact: isCompact,
      fontWeight: fontWeight,
    );
  }
}
