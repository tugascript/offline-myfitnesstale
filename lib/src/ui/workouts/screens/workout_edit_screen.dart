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
  late final WorkoutCubit _workoutCubit;
  WorkoutInput? _details;
  bool _isEditingHeader = false;
  bool _isRefreshingEntry = false;
  bool _entryRefreshFailed = false;
  int _entryRefreshToken = 0;
  int? _pendingEntryRequestId;

  void _startEntryRefresh() {
    final selected = _workoutCubit.state.selectedWorkout;
    final hasMatchingSelection =
        selected != null && selected.id == widget.workoutId;
    final int token = ++_entryRefreshToken;
    _isRefreshingEntry = true;
    _entryRefreshFailed = false;

    final loadFuture = _workoutCubit.getWorkout(
      widget.workoutId,
      refresh: hasMatchingSelection,
    );
    final int reqId = _workoutCubit.state.selectedWorkoutRequestId;
    _pendingEntryRequestId = reqId;

    loadFuture.whenComplete(() {
      if (!mounted || _entryRefreshToken != token) return;
      if (_pendingEntryRequestId == reqId) {
        _pendingEntryRequestId = null;
      }
      if (_workoutCubit.state.isDetailLoading) {
        setState(() {
          _isRefreshingEntry = false;
        });
        return;
      }
      final current = _workoutCubit.state.selectedWorkout;
      final failed =
          _workoutCubit.state.error != null ||
          current == null ||
          current.id != widget.workoutId;
      setState(() {
        _isRefreshingEntry = false;
        _entryRefreshFailed = failed;
      });
    });
  }

  @override
  void initState() {
    super.initState();
    _workoutCubit = context.read<WorkoutCubit>();
    _startEntryRefresh();
  }

  @override
  void didUpdateWidget(covariant WorkoutEditScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workoutId != widget.workoutId) {
      _isEditingHeader = false;
      _details = null;
      _startEntryRefresh();
    }
  }

  @override
  void dispose() {
    if (_isRefreshingEntry &&
        _pendingEntryRequestId != null &&
        !_workoutCubit.isClosed) {
      _workoutCubit.cancelSelectedWorkoutRequest(_pendingEntryRequestId!);
    }
    super.dispose();
  }

  Widget _buildSkeletonLoading(WorkoutState state) {
    WorkoutDto? cachedWorkout;
    for (final item in state.workouts) {
      if (item.id == widget.workoutId) {
        cachedWorkout = item;
        break;
      }
    }
    if (cachedWorkout == null &&
        state.selectedWorkout?.id == widget.workoutId) {
      cachedWorkout = state.selectedWorkout;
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
            _isRefreshingEntry ||
            (state.isDetailLoading &&
                (workout == null || workout.id != widget.workoutId));

        if (isSkeletonLoading) {
          return _buildSkeletonLoading(state);
        }

        if (_entryRefreshFailed ||
            workout == null ||
            workout.id != widget.workoutId) {
          final canRetry =
              _entryRefreshFailed &&
              workout != null &&
              workout.id == widget.workoutId;
          return AppEntityErrorScreen(
            entityName: 'Workout',
            title: 'Edit Workout',
            errorDescription: state.error?.description,
            actionLabel: canRetry ? 'Retry' : 'Go Back',
            onAction: canRetry ? () => setState(_startEntryRefresh) : null,
          );
        }

        final bool hasComplexSets = (workout.sets ?? []).any(
          (set) => set.setType != WorkoutSetType.standard,
        );
        final bool useCardioEditor = workout.editorType == EditorType.cardio;
        final bool useAdvancedEditor =
            workout.editorType == EditorType.advanced || hasComplexSets;

        final changed = _details;
        final preview = changed == null
            ? workout
            : workout.copyWith(
                name: changed.name,
                difficulty: changed.difficulty,
                isFavorite: changed.isFavorite,
                description: changed.description,
                editorType: changed.editorType,
              );
        void restoreMetadata(Map<String, dynamic> map) {
          final nameValue = map['name'] as String;
          final difficulty = Difficulty.values.byName(
            map['difficulty'] as String,
          );
          final isFavorite = map['isFavorite'] as bool;
          final description = map['description'] as String?;
          final editorType = EditorType.values.byName(
            map['editorType'] as String,
          );
          setState(
            () => _details = WorkoutInput(
              name: nameValue,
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
        }

        final header = _isEditingHeader
            ? WorkoutHeaderEditCard(
                workout: preview,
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
                      _details = WorkoutInput(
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
                      );

                      if (!mounted) return;

                      setState(() {
                        _isEditingHeader = false;
                      });
                    },
              )
            : WorkoutHeaderCard(
                actionButtonIcon: Icons.edit_outlined,
                actionButtonPress: () {
                  setState(() {
                    _isEditingHeader = true;
                  });
                },
                workoutDto: preview,
              );
        final overviewHeader = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(preview.name, style: context.appTheme.textTheme.titleLarge),
            header,
          ],
        );
        final Widget editor = useCardioEditor
            ? CardioEditor(
                revision: workout.version,
                editingHeader: _isEditingHeader,
                restoreMetadata: restoreMetadata,
                creation: changed,
                workoutId: widget.workoutId,
                header: overviewHeader,
                initialSets: workout.cardioSets ?? [],
              )
            : BlocBuilder<ProfileCubit, ProfileState>(
                builder: (context, profileState) {
                  final units = profileState.system?.units ?? Units.metric;
                  return useAdvancedEditor
                      ? AdvancedEditor(
                          revision: workout.version,
                          editingHeader: _isEditingHeader,
                          restoreMetadata: restoreMetadata,
                          creation: changed,
                          workoutId: widget.workoutId,
                          header: overviewHeader,
                          initialSets: workout.sets ?? [],
                          units: units,
                        )
                      : BasicEditor(
                          revision: workout.version,
                          editingHeader: _isEditingHeader,
                          restoreMetadata: restoreMetadata,
                          creation: changed,
                          workoutId: widget.workoutId,
                          header: overviewHeader,
                          initialSets: workout.sets ?? [],
                          units: units,
                        );
                },
              );

        return editor;
      },
    );
  }
}
