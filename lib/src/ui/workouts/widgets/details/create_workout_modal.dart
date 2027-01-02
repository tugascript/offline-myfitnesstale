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
import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/core/dtos/picture_dto.dart';
import '../../../../data/repositories/workouts/dtos/workout_dto.dart';
import '../../../../data/repositories/workouts/inputs/workout_input.dart';
import '../../../../data/utils/display_names.dart';
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/json_data.dart';
import '../../../../utils/nullable.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/view_models/editor_draft_cubit.dart';
import '../../../home/view_models/profile_cubit.dart';
import '../../view_models/states/workout_state.dart';
import '../../view_models/workout_cubit.dart';
import './advanced_editor/advanced_editor.dart';
import './advanced_editor/complex_set_editor_data.dart';
import './basic_editor/basic_editor.dart';
import './basic_editor/set_editor_data.dart';
import './cardio_editor/cardio_editor.dart';
import './editors/workout_draft_metadata.dart';
import './workout_base_form.dart';
import './workout_header_edit_card.dart';

class CreateWorkoutDialog extends StatefulWidget {
  final EditorType initialEditorType;

  const CreateWorkoutDialog({
    super.key,
    this.initialEditorType = EditorType.basic,
  });

  @override
  State<CreateWorkoutDialog> createState() => _CreateWorkoutDialogState();
}

class _CreateWorkoutDialogState extends State<CreateWorkoutDialog> {
  int _draftsRefreshKey = 0;
  bool _isOpening = false;

  @override
  Widget build(BuildContext context) {
    Future<void> open({
      required String name,
      required bool isFavorite,
      required Difficulty difficulty,
      required EditorType editorType,
      String? description,
      PictureData? picture,
      Uint8List? uploadedPictureBytes,
      String? draftScope,
      bool autoResume = false,
    }) async {
      if (_isOpening) return;
      setState(() => _isOpening = true);
      final router = GoRouter.of(context);
      final cubit = context.read<WorkoutCubit>();
      var resolvedPicture = picture;
      String? newlySavedUri;
      try {
        if (uploadedPictureBytes != null) {
          newlySavedUri = await cubit.savePictureBytes(
            uploadedPictureBytes,
            prefix: 'workout',
          );
          if (newlySavedUri == null) {
            if (context.mounted) {
              AppSnackBar.showError(context, 'Failed to save workout photo');
            }
            return;
          }
          resolvedPicture = PictureData(
            storage: PictureStorage.files,
            uri: newlySavedUri,
          );
        }
        final input = WorkoutInput(
          name: name,
          isFavorite: isFavorite,
          difficulty: difficulty,
          editorType: editorType,
          description: Nullable(normalizeOptionalText(description)),
          picture: Nullable(resolvedPicture),
        );
        if (!context.mounted) {
          if (newlySavedUri != null) {
            unawaited(cubit.deletePictureIfUnreferenced(newlySavedUri));
          }
          return;
        }
        Units units = Units.metric;
        if (editorType != EditorType.cardio) {
          try {
            units =
                context.read<ProfileCubit>().state.system?.units ??
                Units.metric;
          } on ProviderNotFoundException {
            units = Units.metric;
          }
        }
        final saved = await Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder: (_) => _UnpublishedWorkoutEditorPage(
              initialInput: input,
              units: units,
              draftScope: draftScope,
              autoResume: autoResume,
            ),
          ),
        );
        if (newlySavedUri != null) {
          unawaited(cubit.deletePictureIfUnreferenced(newlySavedUri));
        }
        if (!context.mounted) return;
        final id = cubit.state.selectedWorkout?.id;
        final route = ModalRoute.of(context);
        if (route?.isActive == true && route?.isCurrent == true) {
          Navigator.of(context).pop();
        }
        if (saved == true && id != null) router.push('/workouts/$id');
      } finally {
        if (mounted) {
          setState(() => _isOpening = false);
        } else {
          _isOpening = false;
        }
      }
    }

    return BlocBuilder<WorkoutCubit, WorkoutState>(
      buildWhen: (previous, current) => previous.isLoading != current.isLoading,
      builder: (context, state) {
        final isBusy = state.isLoading || _isOpening;
        final canClose = !isBusy;
        return PopScope(
          canPop: canClose,
          child: AppModal(
            title: 'Create Workout',
            icon: Icons.fitness_center,
            canClose: canClose,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                UnpublishedEditors(
                  key: ValueKey(_draftsRefreshKey),
                  kinds: const ['workout', 'basic', 'advanced', 'cardio'],
                  onSelect: (entry) async {
                    final restored = tryWorkoutInputFromDraftMetadata(
                      entry.details,
                    );
                    if (restored == null) {
                      await EditorDraftCubit.withContext(
                        context,
                        (cubit) => cubit.deleteScope(entry.scope),
                      );
                      if (!context.mounted) return;
                      AppSnackBar.showError(
                        context,
                        'Unable to restore draft.',
                      );
                      setState(() => _draftsRefreshKey++);
                      return;
                    }
                    await open(
                      name: restored.name,
                      isFavorite: restored.isFavorite,
                      difficulty: restored.difficulty,
                      editorType: restored.editorType,
                      description: restored.description.value,
                      picture: restored.picture.value,
                      draftScope: entry.scope,
                      autoResume: true,
                    );
                  },
                ),
                WorkoutBaseForm(
                  isLoading: isBusy,
                  isEditing: false,
                  submitLabel: 'CREATE WORKOUT',
                  initialName: '',
                  initialIsFavorite: false,
                  initialDifficulty: Difficulty.beginner,
                  initialEditorType: widget.initialEditorType,
                  onSubmit: open,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _UnpublishedWorkoutEditorPage extends StatefulWidget {
  final WorkoutInput initialInput;
  final Units units;
  final String? draftScope;
  final bool autoResume;

  const _UnpublishedWorkoutEditorPage({
    required this.initialInput,
    required this.units,
    this.draftScope,
    required this.autoResume,
  });

  @override
  State<_UnpublishedWorkoutEditorPage> createState() =>
      _UnpublishedWorkoutEditorPageState();
}

class _UnpublishedWorkoutEditorPageState
    extends State<_UnpublishedWorkoutEditorPage> {
  late final WorkoutCubit _workoutCubit;
  late final String _draftScope =
      widget.draftScope ?? newUnpublishedWorkoutScope();
  late WorkoutInput _input = widget.initialInput;
  bool _isEditingHeader = false;
  bool _upgradedFromBasic = false;
  List<SetEditorData> _latestBasicSets = const [];
  List<ComplexSetEditorData>? _upgradedBasicSets;
  bool _isSavingHeader = false;
  final Set<String> _stagedPictureUris = {};

  @override
  void initState() {
    super.initState();
    _workoutCubit = context.read<WorkoutCubit>();
  }

  @override
  void dispose() {
    final uris = List<String>.from(_stagedPictureUris);
    _stagedPictureUris.clear();
    for (final uri in uris) {
      unawaited(_workoutCubit.deletePictureIfUnreferenced(uri));
    }
    super.dispose();
  }

  PictureDto? get _previewPicture => _input.picture.value != null
      ? PictureDto.fromModel(_input.picture.value!)
      : null;

  WorkoutDto get _previewDto => WorkoutDto(
    id: 0,
    name: _input.name,
    muscleGroups: const {},
    muscles: const TargetMuscles(primary: {}, secondary: {}),
    description: _input.description.value,
    picture: _previewPicture,
    difficulty: _input.difficulty,
    version: 1,
    isFavorite: _input.isFavorite,
    totalSets: 0,
    totalReps: 0,
    editorType: _input.editorType,
    createdBy: CreatedBy.user,
  );

  void _restoreMetadata(Map<String, dynamic> map) {
    setState(() {
      _input = workoutInputFromDraftMetadata(map);
    });
  }

  Widget _buildHeaderCard(BuildContext context, bool isLoading) {
    if (_isEditingHeader) {
      return WorkoutHeaderEditCard(
        workout: _previewDto,
        isLoading: isLoading || _isSavingHeader,
        onCancel: () => setState(() => _isEditingHeader = false),
        onSubmit:
            ({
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
                      unawaited(
                        _workoutCubit.deletePictureIfUnreferenced(savedUri),
                      );
                    }
                    return;
                  }
                  if (savedUri == null) {
                    if (context.mounted) {
                      AppSnackBar.showError(
                        context,
                        'Failed to save workout photo',
                      );
                    }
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
              setState(() {
                if (_input.editorType == EditorType.basic &&
                    editorType == EditorType.advanced) {
                  _upgradedFromBasic = true;
                  _upgradedBasicSets = basicSetsToComplexSets(_latestBasicSets);
                }
                _input = WorkoutInput(
                  name: name,
                  isFavorite: isFavorite,
                  difficulty: difficulty,
                  editorType: editorType,
                  description: Nullable(normalizeOptionalText(description)),
                  picture: Nullable(resolvedPicture),
                );
                _isEditingHeader = false;
              });
            },
      );
    }

    final colors = context.appColors;
    return DraftEntityHeaderCard(
      name: _input.name,
      isFavorite: _input.isFavorite,
      picture: _previewPicture,
      description: _input.description.value,
      editButtonKey: const ValueKey('workout-header-edit'),
      editTooltip: 'Edit workout details',
      onEdit: () => setState(() => _isEditingHeader = true),
      badges: [
        DifficultyBadge(difficulty: _input.difficulty, isCompact: true),
        AppBadge(
          label: EnumDisplayNames.getEditorTypeDisplayName(_input.editorType),
          color: colors.primary,
          isCompact: true,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = context.select<WorkoutCubit, bool>(
      (cubit) => cubit.state.isLoading,
    );
    final header = _buildHeaderCard(context, isLoading);

    return switch (_input.editorType) {
      EditorType.basic => BasicEditor(
        key: ValueKey((_draftScope, EditorType.basic)),
        draftScope: _draftScope,
        workoutId: 0,
        creation: _input,
        initialSets: const [],
        header: header,
        editingHeader: _isEditingHeader,
        autoResume: widget.autoResume,
        restoreMetadata: _restoreMetadata,
        units: widget.units,
        onDraftSetsChanged: (sets) => _latestBasicSets = sets,
      ),
      EditorType.advanced => AdvancedEditor(
        key: ValueKey((_draftScope, EditorType.advanced)),
        draftScope: _draftScope,
        workoutId: 0,
        creation: _input,
        initialSets: const [],
        initialEditorSets: _upgradedBasicSets,
        header: header,
        editingHeader: _isEditingHeader,
        autoResume: widget.autoResume && !_upgradedFromBasic,
        startsDirty: _upgradedFromBasic,
        skipResume: _upgradedFromBasic,
        restoreMetadata: _restoreMetadata,
        units: widget.units,
      ),
      EditorType.cardio => CardioEditor(
        key: ValueKey((_draftScope, EditorType.cardio)),
        draftScope: _draftScope,
        workoutId: 0,
        creation: _input,
        initialSets: const [],
        header: header,
        editingHeader: _isEditingHeader,
        autoResume: widget.autoResume,
        restoreMetadata: _restoreMetadata,
      ),
    };
  }
}
