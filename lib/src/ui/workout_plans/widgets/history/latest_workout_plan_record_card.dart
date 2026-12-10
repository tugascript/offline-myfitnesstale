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

import '../../../../data/repositories/workout_plans/dtos/workout_plan_record_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../../view_models/workout_plan_record_cubit.dart';
import './workout_plan_record_head.dart';

class LatestWorkoutPlanRecordCard extends StatelessWidget {
  final Units units;
  final bool isLoading;
  final bool isMutating;
  final int? workoutPlanId;
  final int? workoutPlanVersion;
  final WorkoutPlanRecordDto? workoutPlanRecord;

  const LatestWorkoutPlanRecordCard({
    super.key,
    required this.units,
    required this.isLoading,
    this.isMutating = false,
    required this.workoutPlanId,
    required this.workoutPlanVersion,
    required this.workoutPlanRecord,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return LatestRecordCard(
      title: 'Latest Record',
      isLoading: isLoading || workoutPlanRecord == null,
      showChevron: true,
      onTap: isLoading || isMutating || workoutPlanRecord == null
          ? null
          : () {
              if (workoutPlanId != null &&
                  workoutPlanRecord!.workoutPlanId != workoutPlanId) {
                return;
              }

              final targetPlanId =
                  workoutPlanId ?? workoutPlanRecord!.workoutPlanId;
              if (workoutPlanRecord!.status == ProgressStatus.inProgress) {
                context.push('/workout-plans/$targetPlanId/active');
              } else {
                context.push('/workout-plans/$targetPlanId');
              }
            },
      trailing: !isLoading && workoutPlanRecord != null
          ? Padding(
              padding: EdgeInsets.only(right: sizes.quarterSpacing),
              child: AppDeleteIconButton(
                key: const ValueKey('latest-workout-plan-record-delete'),
                isLoading: isLoading || isMutating,
                onDelete: () {
                  final cubit = context.read<WorkoutPlanRecordCubit>();
                  final recordId = workoutPlanRecord!.id;
                  showAppConfirmationDialog(
                    context: context,
                    title: 'Delete Workout Plan Record',
                    icon: Icons.delete,
                    content: 'Are you sure you want to delete this workout plan record? This action cannot be undone.',
                    confirmLabel: 'Delete',
                    isDestructive: true,
                    onConfirm: () {
                      cubit.deleteWorkoutPlanRecord(recordId);
                    },
                  );
                },
              ),
            )
          : null,
      child: WorkoutPlanRecordHead(
        units: units,
        isLoading: isLoading,
        workoutPlanRecord: workoutPlanRecord,
      ),
    );
  }
}
