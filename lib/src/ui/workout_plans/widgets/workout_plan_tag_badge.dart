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

import '../../core/sizes/data_display_sizes.dart';
import '../../core/widgets/base_badge.dart';

class WorkoutPlanTagBadge extends StatelessWidget {
  final String label;
  final DataDisplaySizesList sizes;
  final bool isCompact;

  const WorkoutPlanTagBadge({
    super.key,
    required this.label,
    required this.sizes,
    this.isCompact = false,
  });

  @override
  Widget build(BuildContext context) {
    return BaseBadge(
      label: label,
      color: Theme.of(context).colorScheme.secondary,
      sizes: sizes,
      isCompact: isCompact,
    );
  }
}
