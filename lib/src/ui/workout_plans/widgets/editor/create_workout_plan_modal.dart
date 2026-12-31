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
import '../../../../data/repositories/workout_plans/dtos/workout_plan_dto.dart';
import '../../../../data/repositories/workout_plans/inputs/workout_plan_input.dart';
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/json_data.dart';
import '../../../../utils/nullable.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/view_models/editor_draft_cubit.dart';
import '../../view_models/states/workout_plan_state.dart';
import '../../view_models/workout_plan_cubit.dart';
import '../workout_plan_schedule_type_badge.dart';
import './weeks/workout_plan_weeks_editor.dart';
import './workout_plan_base_form.dart';
import './workout_plan_draft_metadata.dart';
import './workout_plan_header_edit_card.dart';

class CreateWorkoutPlanModal extends StatefulWidget {
  const CreateWorkoutPlanModal({super.key});

  @override
  State<CreateWorkoutPlanModal> createState() => _CreateWorkoutPlanModalState();
}

class _CreateWorkoutPlanModalState extends State<CreateWorkoutPlanModal> {
  int _draftsRefreshKey = 0;
  bool _selectedAdvanced = false;
  bool _isOpening = false;

  Future<void> _openEditor({
    required String name,
    required bool isFavorite,
    required Difficulty difficulty,
    required WorkoutPlanScheduleType scheduleType,
    String? description,
    PictureData? picture,
    Uint8List? uploadedPictureBytes,
    String? draftScope,
    bool autoResume = false,
    bool? initialAdvanced,
  }) async {
    if (_isOpening) return;
    setState(() => _isOpening = true);
    final router = GoRouter.of(context);
    final cubit = context.read<WorkoutPlanCubit>();
    var resolvedPicture = picture;
    String? newlySavedUri;
    try {
      if (uploadedPictureBytes != null) {
        newlySavedUri = await cubit.savePictureBytes(
          uploadedPictureBytes,
          prefix: 'workout_plan',
        );
        if (newlySavedUri == null) {
          if (mounted) {
            AppSnackBar.showError(context, 'Failed to save workout plan photo');
          }
          return;
        }
        resolvedPicture = PictureData(
          storage: PictureStorage.files,
          uri: newlySavedUri,
        );
      }
      final input = WorkoutPlanInput(
        name: name,
        isFavorite: isFavorite,
        difficulty: difficulty,
        scheduleType: scheduleType,
        description: Nullable(normalizePlanOptionalText(description)),
        picture: Nullable(resolvedPicture),
      );
      if (!mounted) {
        if (newlySavedUri != null) {
          unawaited(cubit.deletePictureIfUnreferenced(newlySavedUri));
        }
        return;
      }
      final saved = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => _UnpublishedWorkoutPlanEditorPage(
            initialInput: input,
            initialAdvanced: initialAdvanced ?? _selectedAdvanced,
            draftScope: draftScope,
            autoResume: autoResume,
          ),
        ),
      );
      if (newlySavedUri != null) {
        unawaited(cubit.deletePictureIfUnreferenced(newlySavedUri));
      }
      if (!mounted) return;
      final id = cubit.state.selectedWorkoutPlan?.id;
      final route = ModalRoute.of(context);
      if (route?.isActive == true && route?.isCurrent == true) {
        Navigator.of(context).pop();
      }
      if (saved == true && id != null) router.push('/workout-plans/$id');
    } finally {
      if (mounted) {
        setState(() => _isOpening = false);
      } else {
        _isOpening = false;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<WorkoutPlanCubit, WorkoutPlanState>(
      buildWhen: (previous, current) => previous.isLoading != current.isLoading,
      builder: (context, state) {
        final isBusy = state.isLoading || _isOpening;
        final canClose = !isBusy;
        return PopScope(
          canPop: canClose,
          child: AppModal(
            title: 'Create Workout Plan',
            icon: Icons.event_note,
            canClose: canClose,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                UnpublishedEditors(
                  key: ValueKey(_draftsRefreshKey),
                  kinds: const ['plan'],
                  onSelect: (entry) async {
                    final restored = tryPlanInputFromDraftMetadata(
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
                    await _openEditor(
                      name: restored.name,
                      isFavorite: restored.isFavorite,
                      difficulty: restored.difficulty,
                      scheduleType: restored.scheduleType,
                      description: restored.description.value,
                      picture: restored.picture.value,
                      draftScope: entry.scope,
                      autoResume: true,
                      initialAdvanced: tryPlanAdvancedFromDraftMetadata(
                        entry.details,
                      ),
                    );
                  },
                ),
                WorkoutPlanBaseForm(
                  isLoading: isBusy,
                  submitLabel: 'CREATE WORKOUT PLAN',
                  initialName: '',
                  initialIsFavorite: false,
                  initialDifficulty: Difficulty.beginner,
                  showEditorMode: true,
                  initialAdvanced: _selectedAdvanced,
                  onAdvancedSubmitted: (value) => _selectedAdvanced = value,
                  initialDescription: null,
                  onSubmit: _openEditor,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _UnpublishedWorkoutPlanEditorPage extends StatefulWidget {
  final WorkoutPlanInput initialInput;
  final bool initialAdvanced;
  final String? draftScope;
  final bool autoResume;

  const _UnpublishedWorkoutPlanEditorPage({
    required this.initialInput,
    this.initialAdvanced = false,
    this.draftScope,
    required this.autoResume,
  });

  @override
  State<_UnpublishedWorkoutPlanEditorPage> createState() =>
      _UnpublishedWorkoutPlanEditorPageState();
}

class _UnpublishedWorkoutPlanEditorPageState
    extends State<_UnpublishedWorkoutPlanEditorPage> {
  late final WorkoutPlanCubit _workoutPlanCubit;
  late final String _draftScope =
      widget.draftScope ?? newUnpublishedPlanScope();
  late WorkoutPlanInput _input = widget.initialInput;
  late bool _advanced = widget.initialAdvanced;
  bool _requiresAdvanced = false;
  bool _isEditingHeader = false;
  bool _hasBlocks = false;
  bool _isSavingHeader = false;
  final Set<String> _stagedPictureUris = {};

  @override
  void initState() {
    super.initState();
    _workoutPlanCubit = context.read<WorkoutPlanCubit>();
  }

  @override
  void dispose() {
    final uris = List<String>.from(_stagedPictureUris);
    _stagedPictureUris.clear();
    for (final uri in uris) {
      unawaited(_workoutPlanCubit.deletePictureIfUnreferenced(uri));
    }
    super.dispose();
  }

  PictureDto? get _previewPicture => _input.picture.value != null
      ? PictureDto.fromModel(_input.picture.value!)
      : null;

  WorkoutPlanDto get _previewDto => WorkoutPlanDto(
    id: 0,
    name: _input.name,
    description: _input.description.value,
    picture: _previewPicture,
    currentVersion: 1,
    totalWeeks: _hasBlocks ? 1 : 0,
    totalDays: 0,
    totalWorkouts: 0,
    scheduleType: _input.scheduleType,
    difficulty: _input.difficulty,
    isFavorite: _input.isFavorite,
    createdBy: CreatedBy.user,
  );

  bool get _effectiveAdvanced => _advanced || _requiresAdvanced;

  void _restoreMetadata(Map<String, dynamic> map) {
    setState(() {
      _input = planInputFromDraftMetadata(map);
      final restoredAdv = tryPlanAdvancedFromDraftMetadata(map);
      if (restoredAdv != null) {
        _advanced = restoredAdv;
      }
    });
  }

  Widget _buildHeaderCard(BuildContext context, bool isLoading) {
    final effectiveAdvanced = _effectiveAdvanced;
    if (_isEditingHeader) {
      return WorkoutPlanHeaderEditCard(
        plan: _previewDto,
        isLoading: isLoading || _isSavingHeader,
        initialAdvanced: effectiveAdvanced,
        canChangeEditorMode: !_requiresAdvanced,
        onAdvancedSubmitted: (value) => setState(() => _advanced = value),
        onCancel: () => setState(() => _isEditingHeader = false),
        onSubmit:
            ({
              required String name,
              required bool isFavorite,
              required Difficulty difficulty,
              required WorkoutPlanScheduleType scheduleType,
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
                  savedUri = await _workoutPlanCubit.savePictureBytes(
                    uploadedPictureBytes,
                    prefix: 'workout_plan',
                  );
                  if (!mounted || !_isEditingHeader) {
                    if (savedUri != null) {
                      unawaited(
                        _workoutPlanCubit.deletePictureIfUnreferenced(savedUri),
                      );
                    }
                    return;
                  }
                  if (savedUri == null) {
                    if (context.mounted) {
                      AppSnackBar.showError(
                        context,
                        'Failed to save workout plan photo',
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
                _input = WorkoutPlanInput(
                  name: name,
                  isFavorite: isFavorite,
                  difficulty: difficulty,
                  scheduleType: scheduleType,
                  description: Nullable(normalizePlanOptionalText(description)),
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
      editButtonKey: const ValueKey('workout-plan-header-edit'),
      editTooltip: 'Edit plan details',
      onEdit: () => setState(() => _isEditingHeader = true),
      badges: [
        DifficultyBadge(difficulty: _input.difficulty, isCompact: true),
        WorkoutPlanScheduleTypeBadge(
          scheduleType: _input.scheduleType,
          isCompact: true,
        ),
        AppBadge(
          label: effectiveAdvanced ? 'Advanced' : 'Basic',
          color: effectiveAdvanced ? colors.primaryEmphasis : colors.textSubtle,
          isCompact: true,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = context.select<WorkoutPlanCubit, bool>(
      (cubit) => cubit.state.isLoading,
    );

    return WorkoutPlanWeeksEditor(
      draftScope: _draftScope,
      workoutPlanId: 0,
      creation: _input,
      currentVersion: 0,
      scheduleType: _input.scheduleType,
      initialWeeks: const [],
      editingHeader: _isEditingHeader,
      advanced: _effectiveAdvanced,
      onRequiresAdvancedChanged: (req) {
        if (_requiresAdvanced != req) {
          setState(() => _requiresAdvanced = req);
        }
      },
      autoResume: widget.autoResume,
      restoreMetadata: _restoreMetadata,
      onHasWeeksChanged: (hasWeeks) {
        if (_hasBlocks == hasWeeks) return;
        if (_isEditingHeader) {
          setState(() => _hasBlocks = hasWeeks);
        } else {
          _hasBlocks = hasWeeks;
        }
      },
      header: _buildHeaderCard(context, isLoading),
    );
  }
}
