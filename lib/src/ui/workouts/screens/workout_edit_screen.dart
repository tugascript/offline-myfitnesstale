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

import '../../../data/repositories/workouts/dtos/workout_dto.dart';
import '../../../data/repositories/workouts/inputs/workout_input.dart';
import '../../../data/utils/enums.dart';
import '../../../data/utils/json_data.dart';
import '../../../utils/nullable.dart';
import '../../core/design_system/design_system.dart';
import '../../home/view_models/profile_cubit.dart';
import '../../home/view_models/states/profile_state.dart';
import '../view_models/states/workout_state.dart';
import '../view_models/workout_cubit.dart';
import '../widgets/details/advanced_editor/advanced_editor.dart';
import '../widgets/details/basic_editor/basic_editor.dart';
import '../widgets/details/cardio_editor/cardio_editor.dart';
import '../widgets/details/workout_header_card.dart';
import '../widgets/details/workout_header_edit_card.dart';
import '../widgets/details/workout_skeleton_placeholder.dart';

const _skeletonStrengthEditWorkout = WorkoutDto(
  id: 0,
  name: 'Loading Workout Name',
  description: 'Loading workout description placeholder...',
  muscleGroups: {MuscleGroup.push},
  muscles: TargetMuscles(primary: {}, secondary: {}),
  difficulty: Difficulty.beginner,
  version: 1,
  isFavorite: false,
  totalSets: 4,
  totalReps: 40,
  editorType: EditorType.advanced,
  createdBy: CreatedBy.user,
);

const _skeletonCardioEditWorkout = WorkoutDto(
  id: 0,
  name: 'Loading Cardio Workout',
  description: 'Loading workout description placeholder...',
  muscleGroups: {},
  muscles: TargetMuscles(primary: {}, secondary: {}),
  difficulty: Difficulty.beginner,
  version: 1,
  isFavorite: false,
  totalSets: 4,
  totalReps: 0,
  editorType: EditorType.cardio,
  createdBy: CreatedBy.user,
);

void _noopPress() {}

class WorkoutEditScreen extends StatefulWidget {
  static const name = "workout_edit";

  final int workoutId;

  const WorkoutEditScreen({super.key, required this.workoutId});

  @override
  State<WorkoutEditScreen> createState() => _WorkoutEditScreenState();
}

class _WorkoutEditScreenState extends State<WorkoutEditScreen> {
  bool _isEditingHeader = false;

  @override
  void initState() {
    super.initState();
    final cubit = context.read<WorkoutCubit>();

    if (cubit.state.selectedWorkout?.id != widget.workoutId) {
      cubit.getWorkout(widget.workoutId);
    }
  }

  Widget _buildSkeletonLoading(WorkoutState state) {
    WorkoutDto? cachedWorkout;
    for (final item in state.workouts) {
      if (item.id == widget.workoutId) {
        cachedWorkout = item;
        break;
      }
    }
    final header = cachedWorkout == null
        ? null
        : WorkoutHeaderCard(
            actionButtonIcon: Icons.edit_outlined,
            actionButtonPress: _noopPress,
            workoutDto: cachedWorkout.isCardio
                ? _skeletonCardioEditWorkout
                : _skeletonStrengthEditWorkout,
          );

    return AppScaffold(
      title: 'Edit Workout',
      showBackButton: false,
      isEntity: true,
      scrollable: true,
      body: AppSkeleton(
        enabled: true,
        child: WorkoutSkeletonPlaceholder(sectionTitle: 'Sets', header: header),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final route = ModalRoute.of(context);

    return BlocConsumer<WorkoutCubit, WorkoutState>(
      listenWhen: (previous, current) =>
          (route?.isCurrent ?? true) &&
          ((previous.isLoading &&
                  !current.isLoading &&
                  current.error != null) ||
              (previous.error != current.error && current.error != null)),
      listener: (context, state) {
        if (state.isLoading || state.error == null) {
          return;
        }

        AppSnackBar.showError(context, state.error!.description);
      },
      builder: (context, state) {
        final workout = state.selectedWorkout;
        final isSkeletonLoading =
            state.isLoading &&
            (workout == null || workout.id != widget.workoutId);

        if (isSkeletonLoading) {
          return _buildSkeletonLoading(state);
        }

        if (workout == null || workout.id != widget.workoutId) {
          return AppEntityErrorScreen(
            entityName: 'Workout',
            title: 'Edit Workout',
            errorDescription: state.error?.description,
          );
        }

        final bool hasComplexSets = (workout.sets ?? []).any(
          (set) => set.setType != WorkoutSetType.standard,
        );
        final bool useCardioEditor = workout.editorType == EditorType.cardio;
        final bool useAdvancedEditor =
            workout.editorType == EditorType.advanced || hasComplexSets;

        final Widget editor = useCardioEditor
            ? CardioEditor(
                workoutId: widget.workoutId,
                initialSets: workout.cardioSets ?? [],
              )
            : BlocBuilder<ProfileCubit, ProfileState>(
                builder: (context, profileState) {
                  final units = profileState.system?.units ?? Units.metric;
                  return useAdvancedEditor
                      ? AdvancedEditor(
                          workoutId: widget.workoutId,
                          initialSets: workout.sets ?? [],
                          units: units,
                        )
                      : BasicEditor(
                          workoutId: widget.workoutId,
                          initialSets: workout.sets ?? [],
                          units: units,
                        );
                },
              );

        return AppScaffold(
          title: workout.name,
          showBackButton: false,
          isEntity: true,
          scrollable: true,
          body: Padding(
            padding: EdgeInsets.all(sizes.viewPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_isEditingHeader)
                  WorkoutHeaderEditCard(
                    workout: workout,
                    isLoading: state.isLoading,
                    onCancel: () {
                      setState(() {
                        _isEditingHeader = false;
                      });
                    },
                    onSubmit:
                        ({
                          required String name,
                          required bool isFavorite,
                          required Difficulty difficulty,
                          required EditorType editorType,
                          String? description,
                        }) async {
                          await context.read<WorkoutCubit>().updateWorkout(
                            workout.id,
                            WorkoutInput(
                              name: name,
                              isFavorite: isFavorite,
                              difficulty: difficulty,
                              editorType: editorType,
                              description: Nullable(description),
                              picture: Nullable(
                                workout.picture != null
                                    ? PictureData(
                                        uri: workout.picture!.uri,
                                        storage: workout.picture!.storage,
                                      )
                                    : null,
                              ),
                              video: Nullable(
                                workout.video != null
                                    ? VideoData(
                                        uri: workout.video!.uri,
                                        platform: workout.video!.platform,
                                      )
                                    : null,
                              ),
                              phase: Nullable(workout.phase),
                            ),
                          );

                          if (!mounted) return;

                          setState(() {
                            _isEditingHeader = false;
                          });
                        },
                  )
                else
                  WorkoutHeaderCard(
                    actionButtonIcon: Icons.edit_outlined,
                    actionButtonPress: () {
                      setState(() {
                        _isEditingHeader = true;
                      });
                    },
                    workoutDto: workout,
                  ),
                Column(
                  mainAxisAlignment: MainAxisAlignment.start,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: sizes.halfSpacing),
                    Text(
                      'Sets',
                      style: TextStyle(
                        fontSize: sizes.titleFontSize,
                        fontWeight: FontWeight.bold,
                        color: colors.textMuted,
                      ),
                    ),
                    SizedBox(height: sizes.spacing),
                    editor,
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
