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
import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/workout_plans/dtos/workout_plan_dto.dart';
import '../../../data/repositories/workout_plans/inputs/workout_plan_input.dart';
import '../../../data/utils/enums.dart';
import '../../../data/utils/json_data.dart';
import '../../../utils/nullable.dart';
import '../../core/design_system/design_system.dart';
import '../view_models/states/workout_plan_state.dart';
import '../view_models/workout_plan_cubit.dart';
import '../widgets/details/workout_plan_header.dart';
import '../widgets/editor/weeks/workout_plan_weeks_editor.dart';
import '../widgets/editor/workout_plan_header_edit_card.dart';

class WorkoutPlanEditScreen extends StatefulWidget {
  static const String name = 'workout_plan_edit';

  final int workoutPlanId;

  const WorkoutPlanEditScreen({super.key, required this.workoutPlanId});

  @override
  State<WorkoutPlanEditScreen> createState() => _WorkoutPlanEditScreenState();
}

class _WorkoutPlanEditScreenState extends State<WorkoutPlanEditScreen> {
  WorkoutPlanInput? _details;
  bool _isEditingHeader = false;

  @override
  void initState() {
    super.initState();
    final cubit = context.read<WorkoutPlanCubit>();

    if (cubit.state.selectedWorkoutPlan?.id != widget.workoutPlanId) {
      cubit.getWorkoutPlan(widget.workoutPlanId);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<WorkoutPlanCubit, WorkoutPlanState>(
      builder: (context, state) {
        final plan = state.selectedWorkoutPlan;

        if (plan == null) {
          return AppScaffold(
            title: 'Edit Workout Plan',
            isEntity: true,
            body: AppSkeleton.detailPlaceholder(),
          );
        }

        final changed = _details;
        final preview = changed == null
            ? plan
            : plan.copyWith(
                name: changed.name,
                difficulty: changed.difficulty,
                isFavorite: changed.isFavorite,
                description: changed.description,
                scheduleType: changed.scheduleType,
              );
        void restoreMetadata(Map<String, dynamic> map) {
          final nameValue = map['name'] as String;
          final difficulty = Difficulty.values.byName(
            map['difficulty'] as String,
          );
          final isFavorite = map['isFavorite'] as bool;
          final description = map['description'] as String?;
          final scheduleType = WorkoutPlanScheduleType.values.byName(
            map['scheduleType'] as String,
          );
          setState(
            () => _details = WorkoutPlanInput(
              name: nameValue,
              isFavorite: isFavorite,
              difficulty: difficulty,
              scheduleType: scheduleType,
              totalWeeks: plan.totalWeeks,
              description: Nullable(description),
              picture: Nullable(
                plan.picture != null
                    ? PictureData(
                        uri: plan.picture!.uri,
                        storage: plan.picture!.storage,
                      )
                    : null,
              ),
              video: Nullable(
                plan.video != null
                    ? VideoData(
                        uri: plan.video!.uri,
                        platform: plan.video!.platform,
                      )
                    : null,
              ),
            ),
          );
        }

        return WorkoutPlanWeeksEditor(
          editingHeader: _isEditingHeader,
          restoreMetadata: restoreMetadata,
          creation: changed,
          workoutPlanId: plan.id,
          currentVersion: plan.currentVersion,
          scheduleType: preview.scheduleType,
          initialWeeks: plan.weeks ?? const [],
          header: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(preview.name, style: context.appTheme.textTheme.titleLarge),
              _WorkoutPlanEditHeader(
                plan: preview,
                onCancel: () {
                  setState(() {
                    _isEditingHeader = false;
                  });
                },
                onSubmit:
                    ({
                      String? description,
                      required Difficulty difficulty,
                      required WorkoutPlanScheduleType scheduleType,
                      required bool isFavorite,
                      required String name,
                    }) async {
                      _details = WorkoutPlanInput(
                        name: name,
                        isFavorite: isFavorite,
                        difficulty: difficulty,
                        scheduleType: scheduleType,
                        totalWeeks: plan.totalWeeks,
                        description: Nullable(description),
                        picture: Nullable(
                          plan.picture != null
                              ? PictureData(
                                  uri: plan.picture!.uri,
                                  storage: plan.picture!.storage,
                                )
                              : null,
                        ),
                        video: Nullable(
                          plan.video != null
                              ? VideoData(
                                  uri: plan.video!.uri,
                                  platform: plan.video!.platform,
                                )
                              : null,
                        ),
                      );
                      if (mounted) {
                        setState(() {
                          _isEditingHeader = false;
                        });
                      }
                    },
                onEdit: () {
                  setState(() {
                    _isEditingHeader = true;
                  });
                },
                isEditing: _isEditingHeader,
                isLoading: state.isLoading,
              ),
            ],
          ),
        );
      },
      listener: (context, state) {
        if (state.isLoading) {
          return;
        }

        if (state.error != null) {
          AppSnackBar.showError(context, state.error!.description);
        }
      },
      listenWhen: (previous, current) =>
          previous.isLoading != current.isLoading,
    );
  }
}

class _WorkoutPlanEditHeader extends StatelessWidget {
  final WorkoutPlanDto plan;
  final VoidCallback onCancel;
  final void Function({
    required String name,
    required bool isFavorite,
    required Difficulty difficulty,
    required WorkoutPlanScheduleType scheduleType,
    String? description,
  })
  onSubmit;

  final VoidCallback onEdit;
  final bool isEditing;
  final bool isLoading;

  const _WorkoutPlanEditHeader({
    required this.plan,
    required this.onCancel,
    required this.onSubmit,
    required this.onEdit,
    required this.isEditing,
    required this.isLoading,
  });

  @override
  Widget build(BuildContext context) {
    if (!isEditing) {
      return WorkoutPlanHeader(
        isEditAction: true,
        actionButtonPress: onEdit,
        plan: plan,
      );
    }

    return WorkoutPlanHeaderEditCard(
      plan: plan,
      onCancel: onCancel,
      onSubmit: onSubmit,
      isLoading: isLoading,
    );
  }
}
