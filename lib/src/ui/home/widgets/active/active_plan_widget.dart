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

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sizes/data_display_sizes.dart';
import '../../../core/widgets/difficulty_badge.dart';
import '../../../workout_plans/view_models/states/workout_plan_record_state.dart';
import '../../../workout_plans/view_models/workout_plan_record_cubit.dart';
import './active_plan_frame.dart';
import './empty_active_plan.dart';

class ActivePlanWidget extends StatelessWidget {
  final DataDisplaySizesList sizes;
  final bool showTitle;

  const ActivePlanWidget({
    super.key,
    required this.sizes,
    this.showTitle = true,
  });

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<WorkoutPlanRecordCubit, WorkoutPlanRecordState>(
      builder: (context, state) {
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final currentPlanRecord = state.currentPlanRecord;

        if (currentPlanRecord.workoutPlan == null) {
          return EmptyActivePlan(sizes: sizes, showTitle: showTitle);
        }

        final plan = currentPlanRecord.workoutPlan!;
        final rawProgress = currentPlanRecord.totalWorkouts == 0
            ? 0.0
            : currentPlanRecord.completedWorkouts /
                  currentPlanRecord.totalWorkouts;
        final progressFraction = rawProgress.clamp(0.0, 1.0).toDouble();

        return ActivePlanFrame(
          title: 'Active Workout Plan',
          sizes: sizes,
          showTitle: showTitle,
          child: InkWell(
            onTap: () {
              context.push(
                '/workout-plans/${plan.id}/active?preserveBonus=true',
              );
            },
            child: Padding(
              padding: EdgeInsets.all(sizes.padding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        plan.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: sizes.subtitleFontSize,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: sizes.halfSpacing),
                      DifficultyBadge(
                        difficulty: plan.difficulty,
                        sizes: sizes,
                      ),
                    ],
                  ),
                  SizedBox(height: sizes.spacing),
                  // Progress Bar
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              'Progress',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: sizes.fontSize,
                                fontWeight: FontWeight.w600,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                          Text(
                            '${(progressFraction * 100).toStringAsFixed(0)}%',
                            style: TextStyle(
                              fontSize: sizes.fontSize,
                              fontWeight: FontWeight.w600,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: sizes.halfSpacing),
                      LinearProgressIndicator(
                        value: progressFraction,
                        minHeight: 6,
                        backgroundColor: colors.surfaceContainerHighest,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          colors.primary,
                        ),
                      ),
                      SizedBox(height: sizes.halfSpacing),
                      Text(
                        '${currentPlanRecord.completedWorkouts} of ${currentPlanRecord.totalWorkouts} workouts',
                        style: TextStyle(
                          fontSize: sizes.smallFontSize,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  if (currentPlanRecord.todaysWorkouts.isNotEmpty) ...[
                    SizedBox(height: sizes.spacing),
                    Container(
                      padding: EdgeInsets.all(sizes.padding),
                      decoration: BoxDecoration(color: colors.primaryContainer),
                      child: Row(
                        children: [
                          Icon(
                            currentPlanRecord.todaysWorkouts.first.isCardio
                                ? Icons.directions_run
                                : Icons.fitness_center,
                            color: colors.onPrimaryContainer,
                            size: sizes.fontSize * 2,
                          ),
                          SizedBox(width: sizes.spacing),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "Today's Workout",
                                  style: TextStyle(
                                    fontSize: sizes.smallFontSize,
                                    color: colors.onPrimaryContainer,
                                  ),
                                ),
                                Text(
                                  currentPlanRecord.todaysWorkouts.first.name,
                                  style: TextStyle(
                                    fontSize: sizes.fontSize,
                                    fontWeight: FontWeight.w600,
                                    color: colors.onPrimaryContainer,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              Icons.play_arrow,
                              color: colors.onPrimaryContainer,
                              size: sizes.fontSize * 2,
                            ),
                            onPressed: () {
                              context.push(
                                '/workout-plans/${plan.id}/active?preserveBonus=true',
                              );
                            },
                            tooltip: 'Start Workout',
                          ),
                        ],
                      ),
                    ),
                  ],
                  SizedBox(height: sizes.spacing),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () {
                          context.push('/workout-plans/${plan.id}');
                        },
                        icon: Icon(
                          Icons.arrow_forward,
                          size: sizes.fontSize * 1.2,
                        ),
                        label: Text(
                          'View Plan Details',
                          style: TextStyle(fontSize: sizes.fontSize),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
