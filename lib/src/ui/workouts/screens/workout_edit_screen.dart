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

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/core/dtos/picture_dto.dart';
import '../../../data/repositories/workouts/dtos/workout_dto.dart';
import '../../../data/repositories/workouts/inputs/workout_input.dart';
import '../../../data/utils/display_names.dart';
import '../../../data/utils/enums.dart';
import '../../../data/utils/json_data.dart';
import '../../../utils/nullable.dart';
import '../../common/common.dart';
import '../../core/design_system/design_system.dart';
import '../../core/view_models/editor_draft_cubit.dart';
import '../../home/view_models/profile_cubit.dart';
import '../../home/view_models/states/profile_state.dart';
import '../view_models/states/workout_state.dart';
import '../view_models/workout_cubit.dart';
import '../widgets/details/advanced_editor/advanced_editor.dart';
import '../widgets/details/advanced_editor/complex_set_editor_data.dart';
import '../widgets/details/basic_editor/basic_editor.dart';
import '../widgets/details/basic_editor/set_editor_data.dart';
import '../widgets/details/cardio_editor/cardio_editor.dart';
import '../widgets/details/editors/workout_draft_metadata.dart';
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
  List<SetEditorData>? _latestBasicSets;
  List<ComplexSetEditorData>? _upgradedBasicSets;
  bool _upgradedFromBasic = false;
  bool _resumeUpgradedAdvancedDraft = false;
  bool _isEditingHeader = false;
  bool _isSavingHeader = false;
  bool _isRefreshingEntry = false;
  bool _entryRefreshFailed = false;
  int _entryRefreshToken = 0;
  int? _pendingEntryRequestId;
  final Set<String> _stagedPictureUris = {};

  Future<bool> _hasSavedAdvancedUpgradeDraft(WorkoutDto workout) async {
    if (workout.editorType != EditorType.basic ||
        (workout.sets ?? []).any(
          (set) => set.setType != WorkoutSetType.standard,
        )) {
      return false;
    }
    return EditorDraftCubit.withContext(context, (draft) async {
      try {
        final raw = await draft.readScope(existingWorkoutScope(workout.id));
        if (raw == null) return false;
        final record = jsonDecode(raw) as Map<String, dynamic>;
        final items = record['items'];
        if (items is! Map<String, dynamic>) return false;
        if (items['revision'] != '${workout.version}') return false;
        final details = items['details'];
        return details is Map<String, dynamic> &&
            details['editorType'] == EditorType.advanced.name;
      } catch (_) {
        return false;
      }
    });
  }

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

    loadFuture.whenComplete(() async {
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
      final resumeUpgraded = !failed
          ? await _hasSavedAdvancedUpgradeDraft(current)
          : false;
      if (!mounted || _entryRefreshToken != token) return;
      setState(() {
        _isRefreshingEntry = false;
        _entryRefreshFailed = failed;
        _resumeUpgradedAdvancedDraft = resumeUpgraded;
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
      _latestBasicSets = null;
      _upgradedBasicSets = null;
      _upgradedFromBasic = false;
      _resumeUpgradedAdvancedDraft = false;
      _startEntryRefresh();
    }
  }

  @override
  void dispose() {
    final uris = List<String>.from(_stagedPictureUris);
    _stagedPictureUris.clear();
    for (final uri in uris) {
      unawaited(_workoutCubit.deletePictureIfUnreferenced(uri));
    }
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
        : _buildCompactHeaderCard(
            context,
            cachedWorkout.isCardio
                ? _skeletonCardioEditWorkout
                : _skeletonStrengthEditWorkout,
            onEdit: _noopPress,
          );

    return AppScaffold(
      title: 'Edit Workout',
      showBackButton: true,
      homeEnabled: false,
      isEntity: true,
      scrollable: true,
      body: AppSkeleton(
        enabled: true,
        child: WorkoutSkeletonPlaceholder(sectionTitle: 'Sets', header: header),
      ),
    );
  }

  Future<void> _handleHeaderSubmit(
    WorkoutDto workout,
    WorkoutDto preview, {
    required String name,
    required bool isFavorite,
    required Difficulty difficulty,
    required EditorType editorType,
    String? description,
    PictureData? picture,
    Uint8List? uploadedPictureBytes,
  }) async {
    if (_isSavingHeader) return;
    var resolvedPicture = picture;
    if (uploadedPictureBytes != null) {
      setState(() => _isSavingHeader = true);
      String? savedUri;
      try {
        savedUri = await _workoutCubit.savePictureBytes(
          uploadedPictureBytes,
          prefix: 'workout',
        );
        if (!mounted || !_isEditingHeader) {
          if (savedUri != null) {
            unawaited(_workoutCubit.deletePictureIfUnreferenced(savedUri));
          }
          return;
        }
        if (savedUri == null) {
          AppSnackBar.showError(context, 'Failed to save workout photo');
          return;
        }
        _stagedPictureUris.add(savedUri);
        resolvedPicture = PictureData(
          storage: PictureStorage.files,
          uri: savedUri,
        );
      } finally {
        if (mounted) {
          setState(() => _isSavingHeader = false);
        } else {
          _isSavingHeader = false;
        }
      }
    }
    if (!mounted || !_isEditingHeader) return;
    final unchanged = isWorkoutMetadataUnchanged(
      workout,
      name: name,
      isFavorite: isFavorite,
      difficulty: difficulty,
      editorType: editorType,
      description: description,
      comparePicture: true,
      picture: resolvedPicture,
    );
    setState(() {
      if (preview.editorType == EditorType.basic &&
          editorType == EditorType.advanced) {
        _upgradedFromBasic = true;
        if (_latestBasicSets != null) {
          _upgradedBasicSets = basicSetsToComplexSets(_latestBasicSets!);
        }
      }
      _details = unchanged
          ? null
          : WorkoutInput(
              name: name,
              isFavorite: isFavorite,
              difficulty: difficulty,
              editorType: editorType,
              description: Nullable(normalizeOptionalText(description)),
              picture: Nullable(resolvedPicture),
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
      _isEditingHeader = false;
    });
  }

  Widget _buildCompactHeaderCard(
    BuildContext context,
    WorkoutDto preview, {
    required VoidCallback onEdit,
  }) {
    final colors = context.appColors;
    final subtitleMetadata = preview.isCardio
        ? '${preview.totalSets} ${preview.totalSets == 1 ? 'round' : 'rounds'}'
        : '${preview.totalSets} sets · ${preview.totalReps} reps';

    return DraftEntityHeaderCard(
      name: preview.name,
      isFavorite: preview.isFavorite,
      picture: preview.picture,
      description: preview.description,
      editButtonKey: const ValueKey('workout-header-edit'),
      editTooltip: 'Edit workout details',
      onEdit: onEdit,
      badges: [
        DifficultyBadge(difficulty: preview.difficulty, isCompact: true),
        AppBadge(
          label: EnumDisplayNames.getEditorTypeDisplayName(preview.editorType),
          color: colors.primary,
          isCompact: true,
        ),
        AppBadge(
          label: 'v${preview.version}',
          color: colors.textSubtle,
          isCompact: true,
        ),
      ],
      subtitleMetadata: subtitleMetadata,
    );
  }

  Widget _buildOverviewHeader(
    BuildContext context,
    WorkoutDto workout,
    WorkoutDto preview,
    bool isLoading,
  ) {
    if (_isEditingHeader) {
      return WorkoutHeaderEditCard(
        workout: preview,
        isLoading: isLoading || _isSavingHeader,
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
              PictureData? picture,
              Uint8List? uploadedPictureBytes,
            }) => _handleHeaderSubmit(
              workout,
              preview,
              name: name,
              isFavorite: isFavorite,
              difficulty: difficulty,
              editorType: editorType,
              description: description,
              picture: picture,
              uploadedPictureBytes: uploadedPictureBytes,
            ),
      );
    }

    return _buildCompactHeaderCard(
      context,
      preview,
      onEdit: () {
        setState(() {
          _isEditingHeader = true;
        });
      },
    );
  }

  Widget _buildEditor(
    BuildContext context, {
    required WorkoutDto workout,
    required WorkoutDto preview,
    required Widget overviewHeader,
    required bool useCardioEditor,
    required bool useAdvancedEditor,
    required void Function(Map<String, dynamic> map) restoreMetadata,
  }) {
    final scope = existingWorkoutScope(widget.workoutId);
    final savedMetadata = workoutDtoToDraftMetadata(workout);
    if (useCardioEditor) {
      return CardioEditor(
        key: ValueKey((widget.workoutId, EditorType.cardio)),
        draftScope: scope,
        revision: workout.version,
        editingHeader: _isEditingHeader,
        restoreMetadata: restoreMetadata,
        creation: _details,
        savedMetadata: savedMetadata,
        workoutId: widget.workoutId,
        header: overviewHeader,
        initialSets: workout.cardioSets ?? [],
      );
    }

    return BlocBuilder<ProfileCubit, ProfileState>(
      buildWhen: (previous, current) =>
          previous.system?.units != current.system?.units,
      builder: (context, profileState) {
        final units = profileState.system?.units ?? Units.metric;
        return useAdvancedEditor
            ? AdvancedEditor(
                key: ValueKey((widget.workoutId, true)),
                draftScope: scope,
                revision: workout.version,
                editingHeader: _isEditingHeader,
                restoreMetadata: restoreMetadata,
                creation: _details,
                savedMetadata: savedMetadata,
                workoutId: widget.workoutId,
                header: overviewHeader,
                initialSets: workout.sets ?? [],
                initialEditorSets: _upgradedBasicSets,
                startsDirty: _upgradedFromBasic || _resumeUpgradedAdvancedDraft,
                skipResume: _upgradedFromBasic && !_resumeUpgradedAdvancedDraft,
                onDraftDiscarded: () {
                  setState(() {
                    _resumeUpgradedAdvancedDraft = false;
                    _upgradedFromBasic = false;
                    _details = null;
                  });
                },
                units: units,
              )
            : BasicEditor(
                key: ValueKey((widget.workoutId, false)),
                draftScope: scope,
                revision: workout.version,
                editingHeader: _isEditingHeader,
                restoreMetadata: restoreMetadata,
                creation: _details,
                savedMetadata: savedMetadata,
                workoutId: widget.workoutId,
                header: overviewHeader,
                initialSets: workout.sets ?? [],
                units: units,
                onDraftSetsChanged: (sets) => _latestBasicSets = sets,
              );
      },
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
      buildWhen: (previous, current) =>
          previous.isLoading != current.isLoading ||
          previous.isDetailLoading != current.isDetailLoading ||
          previous.selectedWorkout != current.selectedWorkout ||
          previous.error != current.error,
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

        final changed = _details;
        final preview = changed == null
            ? workout
            : workout.copyWith(
                name: changed.name,
                difficulty: changed.difficulty,
                isFavorite: changed.isFavorite,
                description: changed.description,
                picture: Nullable(
                  changed.picture.value != null
                      ? PictureDto.fromModel(changed.picture.value!)
                      : null,
                ),
                editorType: changed.editorType,
              );
        final hasComplexSets = (workout.sets ?? []).any(
          (set) => set.setType != WorkoutSetType.standard,
        );
        final useCardioEditor = preview.editorType == EditorType.cardio;
        final useAdvancedEditor =
            preview.editorType == EditorType.advanced ||
            hasComplexSets ||
            _resumeUpgradedAdvancedDraft;

        void restoreMetadata(Map<String, dynamic> map) {
          final restored = workoutInputFromDraftMetadata(map, base: workout);
          setState(() {
            _details = restored;
            if (restored.editorType == EditorType.advanced &&
                workout.editorType == EditorType.basic &&
                !hasComplexSets) {
              _upgradedFromBasic = true;
            }
          });
        }

        final overviewHeader = _buildOverviewHeader(
          context,
          workout,
          preview,
          state.isLoading,
        );

        return _buildEditor(
          context,
          workout: workout,
          preview: preview,
          overviewHeader: overviewHeader,
          useCardioEditor: useCardioEditor,
          useAdvancedEditor: useAdvancedEditor,
          restoreMetadata: restoreMetadata,
        );
      },
    );
  }
}
