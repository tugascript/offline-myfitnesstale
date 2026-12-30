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

import '../../../data/repositories/workout_plans/dtos/workout_plan_dto.dart';
import 'entity_visual_thumbnail.dart';

/// Leading thumbnail for [WorkoutPlanDto] cards: shows the offline photo when
/// present, otherwise falls back to `categories/workout_plans.svg`.
class WorkoutPlanVisualThumbnail extends StatelessWidget {
  final WorkoutPlanDto plan;

  const WorkoutPlanVisualThumbnail({super.key, required this.plan});

  @override
  Widget build(BuildContext context) {
    return EntityVisualThumbnail.asset(
      picture: plan.picture,
      assetPath: 'assets/svgs/categories/workout_plans.svg',
    );
  }
}
