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

import '../../../../data/utils/enums.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../../../workout_plans/view_models/states/workout_plan_record_state.dart';
import '../../../workout_plans/view_models/workout_plan_record_cubit.dart';
import './active_plan_frame.dart';
import './empty_active_plan.dart';

class ActivePlanWidget extends StatelessWidget {
  final bool showTitle;

  const ActivePlanWidget({super.key, this.showTitle = true});

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return BlocBuilder<WorkoutPlanRecordCubit, WorkoutPlanRecordState>(
      builder: (context, state) {
        final appColors = context.appColors;
        final currentPlanRecord = state.currentPlanRecord;

        if (currentPlanRecord.workoutPlan == null) {
          return EmptyActivePlan(showTitle: showTitle);
        }

        final plan = currentPlanRecord.workoutPlan!;
        final rawProgress = currentPlanRecord.totalWorkouts == 0
            ? 0.0
            : currentPlanRecord.completedWorkouts /
                  currentPlanRecord.totalWorkouts;
        final progressFraction = rawProgress.clamp(0.0, 1.0).toDouble();

        return ActivePlanFrame(
          title: 'Active Workout Plan',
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
                      DifficultyBadge(difficulty: plan.difficulty),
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
                                color: appColors.textSubtle,
                              ),
                            ),
                          ),
                          Text(
                            '${(progressFraction * 100).toStringAsFixed(0)}%',
                            style: TextStyle(
                              fontSize: sizes.fontSize,
                              fontWeight: FontWeight.w600,
                              color: appColors.textSubtle,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: sizes.halfSpacing),
                      AppSegmentedGauge(
                        value: progressFraction,
                        segments: 12,
                        color: appColors.primaryEmphasis,
                        trackColor: appColors.surfaceVariant,
                        semanticsLabel: 'Workout plan progress',
                        semanticsValue:
                            '${(progressFraction * 100).toStringAsFixed(0)}%',
                      ),
                      SizedBox(height: sizes.halfSpacing),
                      Text(
                        '${currentPlanRecord.completedWorkouts} of ${currentPlanRecord.totalWorkouts} workouts',
                        style: TextStyle(
                          fontSize: sizes.smallFontSize,
                          color: appColors.textSubtle,
                        ),
                      ),
                    ],
                  ),
                  if (currentPlanRecord.todaysWorkouts.isNotEmpty) ...[
                    SizedBox(height: sizes.spacing),
                    Container(
                      padding: EdgeInsets.all(sizes.padding),
                      decoration: BoxDecoration(
                        color: appColors.surfaceVariant,
                        border: Border(
                          left: BorderSide(
                            color: appColors.primaryEmphasis,
                            width: sizes.accentBarWidth,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          Builder(
                            builder: (context) {
                              final todayWorkout =
                                  currentPlanRecord.todaysWorkouts.first;
                              final picture = todayWorkout.picture;
                              if (AppPicture.hasValidPicture(picture) &&
                                  picture!.storage != PictureStorage.network) {
                                return AppThumbnailFrame(
                                  size: sizes.compactThumbnailSize,
                                  child: AppPicture(
                                    picture: picture,
                                    aspectRatio: 1.0,
                                    showBorder: false,
                                    compactFallback: true,
                                    cacheHeight: 160,
                                    allowNetwork: false,
                                  ),
                                );
                              }
                              return Icon(
                                todayWorkout.isCardio
                                    ? Icons.directions_run
                                    : Icons.fitness_center,
                                color: appColors.primaryEmphasis,
                                size: sizes.fontSize * 2,
                              );
                            },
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
                                    color: appColors.textSubtle,
                                  ),
                                ),
                                Text(
                                  currentPlanRecord.todaysWorkouts.first.name,
                                  style: TextStyle(
                                    fontSize: sizes.fontSize,
                                    fontWeight: FontWeight.w600,
                                    color: appColors.textPrimary,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          AppIconButton(
                            icon: Icons.play_arrow,
                            color: appColors.primaryEmphasis,
                            iconSize: sizes.fontSize * 2,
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
                      child: AppTextButton(
                        onPressed: () {
                          context.push('/workout-plans/${plan.id}');
                        },
                        icon: Icons.arrow_forward,
                        label: 'View Plan Details',
                        isDense: true,
                        uppercase: false,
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
