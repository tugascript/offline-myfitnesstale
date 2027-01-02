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

import '../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../data/repositories/exercises/inputs/exercise_input.dart';
import '../../../data/utils/enums.dart';
import '../../../data/utils/exercise_details.dart';
import '../../../data/utils/json_data.dart';
import '../../../utils/nullable.dart';
import '../../common/common.dart';
import '../../core/design_system/design_system.dart';
import '../view_models/exercise_cubit.dart';
import '../view_models/states/exercise_state.dart';
import '../widgets/details/exercise_draft_codec.dart';
import '../widgets/details/exercise_form.dart';
import 'exercise_detail_screen.dart';

class ExerciseEditScreen extends StatefulWidget {
  final int? exerciseId;
  final ExerciseType initialType;
  final String? draftScope;

  const ExerciseEditScreen._({
    super.key,
    required this.exerciseId,
    required this.initialType,
    required this.draftScope,
  });

  const ExerciseEditScreen.create({
    Key? key,
    ExerciseType initialType = ExerciseType.strength,
    String? draftScope,
  }) : this._(
         key: key,
         exerciseId: null,
         initialType: initialType,
         draftScope: draftScope,
       );

  const ExerciseEditScreen.edit({Key? key, required int exerciseId})
    : this._(
        key: key,
        exerciseId: exerciseId,
        initialType: ExerciseType.strength,
        draftScope: null,
      );

  bool get isNew => exerciseId == null;

  @override
  State<ExerciseEditScreen> createState() => _ExerciseEditScreenState();
}

class _ExerciseEditScreenState extends State<ExerciseEditScreen> {
  final _formKey = GlobalKey<ExerciseFormState>();
  late final ExerciseCubit _exerciseCubit;
  late final String _scope;
  late ExerciseDraftSnapshot _baseSnapshot;
  late String _baseFingerprint;
  late ExerciseDraftSnapshot _currentSnapshot;
  int _formVersion = 0;
  bool _isDirty = false;
  bool _isSubmitting = false;
  String? _errorMessage;
  Completer<bool>? _saveCompleter;
  ExerciseDto? _pendingCreatedExercise;
  bool _pendingEditPop = false;
  ExerciseDto? _loadedExercise;
  bool _isLoadingEntity = false;
  bool _isPictureFieldBusy = false;
  int _stagingPictureCount = 0;
  final Set<String> _stagedPictureUris = {};

  void _cleanupStagedPictures(ExerciseCubit cubit) {
    final uris = List<String>.from(_stagedPictureUris);
    _stagedPictureUris.clear();
    for (final uri in uris) {
      unawaited(cubit.deletePictureIfUnreferenced(uri));
    }
  }

  Future<void> _stageUploadedPicture(Uint8List bytes) async {
    final cubit = context.read<ExerciseCubit>();
    setState(() {
      _stagingPictureCount++;
      _errorMessage = null;
    });
    String? savedUri;
    try {
      savedUri = await cubit.savePictureBytes(bytes, prefix: 'exercise');
      if (!mounted || _isSubmitting) {
        if (savedUri != null) {
          unawaited(cubit.deletePictureIfUnreferenced(savedUri));
        }
        return;
      }
      if (savedUri == null) {
        setState(() {
          _errorMessage = 'Failed to save exercise photo';
        });
        _formKey.currentState?.applySnapshot(_currentSnapshot);
        return;
      }
      _stagedPictureUris.add(savedUri);
      final updated = ExerciseDraftSnapshot(
        type: _currentSnapshot.type,
        name: _currentSnapshot.name,
        description: _currentSnapshot.description,
        videoUrl: _currentSnapshot.videoUrl,
        picture: PictureData(storage: PictureStorage.files, uri: savedUri),
        muscleGroup: _currentSnapshot.muscleGroup,
        primaryMuscles: _currentSnapshot.primaryMuscles,
        secondaryMuscles: _currentSnapshot.secondaryMuscles,
        equipmentIds: _currentSnapshot.equipmentIds,
        difficulty: _currentSnapshot.difficulty,
        weightProgress: _currentSnapshot.weightProgress,
        cardioBaseMode: _currentSnapshot.cardioBaseMode,
        cardioUnitType: _currentSnapshot.cardioUnitType,
        cardioUnit: _currentSnapshot.cardioUnit,
        isFavorite: _currentSnapshot.isFavorite,
      );
      setState(() {
        _currentSnapshot = updated;
        _formVersion++;
        _isDirty = updated != _baseSnapshot;
        _errorMessage = null;
      });
      _formKey.currentState?.applySnapshot(updated);
    } finally {
      if (mounted) {
        setState(() {
          _stagingPictureCount = (_stagingPictureCount - 1).clamp(0, 999);
        });
      } else {
        _stagingPictureCount = (_stagingPictureCount - 1).clamp(0, 999);
      }
    }
  }

  void _completeSave(bool value) {
    final completer = _saveCompleter;
    _saveCompleter = null;
    if (completer != null && !completer.isCompleted) {
      completer.complete(value);
    }
  }

  @override
  void initState() {
    super.initState();
    _exerciseCubit = context.read<ExerciseCubit>();
    if (widget.isNew) {
      _scope = resolveNewDraftScope(
        kind: 'exercise',
        requestedScope: widget.draftScope,
      );
      _baseSnapshot = ExerciseDraftSnapshot.empty(type: widget.initialType);
      _currentSnapshot = _baseSnapshot;
      _baseFingerprint = _baseSnapshot.baseFingerprint();
    } else {
      _scope = 'exercise:edit:${widget.exerciseId}';
      _isLoadingEntity = true;
      _baseSnapshot = ExerciseDraftSnapshot.empty(type: widget.initialType);
      _currentSnapshot = _baseSnapshot;
      _baseFingerprint = _baseSnapshot.baseFingerprint();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(_loadEntity());
      });
    }
  }

  Future<void> _loadEntity() async {
    final cubit = context.read<ExerciseCubit>();
    try {
      await cubit.getExercise(widget.exerciseId!);
    } finally {
      if (mounted) {
        final latest = cubit.state.selectedExercise;
        setState(() {
          _isLoadingEntity = false;
          if (latest != null && latest.id == widget.exerciseId) {
            _syncLoadedExercise(latest);
          }
        });
      }
    }
  }

  void _syncLoadedExercise(ExerciseDto exercise) {
    if (_loadedExercise == exercise) return;
    _loadedExercise = exercise;
    _baseSnapshot = ExerciseDraftSnapshot.fromExercise(exercise);
    _baseFingerprint = _baseSnapshot.baseFingerprint();
    if (!_isDirty) {
      _currentSnapshot = _baseSnapshot;
    }
  }

  void _onSnapshotChanged(ExerciseDraftSnapshot snapshot) {
    if (!mounted || snapshot == _currentSnapshot) return;
    setState(() {
      _currentSnapshot = snapshot;
      _formVersion++;
      _isDirty = snapshot != _baseSnapshot;
      if (_errorMessage != null) {
        _errorMessage = null;
      }
    });
  }

  bool _onRestoreDraft(Map<String, dynamic> formJson) {
    final restored = ExerciseDraftSnapshot.fromJson(
      formJson,
      fallbackPicture: widget.isNew ? null : _baseSnapshot.picture,
    );
    if (restored == null) return false;
    final adjusted = widget.isNew || _loadedExercise == null
        ? restored
        : ExerciseDraftSnapshot(
            type: _loadedExercise!.type,
            name: restored.name,
            description: restored.description,
            videoUrl: restored.videoUrl,
            picture: restored.picture,
            muscleGroup: restored.muscleGroup,
            primaryMuscles: restored.primaryMuscles,
            secondaryMuscles: restored.secondaryMuscles,
            equipmentIds: restored.equipmentIds,
            difficulty: restored.difficulty,
            weightProgress: restored.weightProgress,
            cardioBaseMode: restored.cardioBaseMode,
            cardioUnitType: _loadedExercise!.isCardioUnitLocked
                ? _baseSnapshot.cardioUnitType
                : restored.cardioUnitType,
            cardioUnit: _loadedExercise!.isCardioUnitLocked
                ? _baseSnapshot.cardioUnit
                : restored.cardioUnit,
            isFavorite: restored.isFavorite,
          );
    setState(() {
      _currentSnapshot = adjusted;
      _formVersion++;
      _isDirty = adjusted != _baseSnapshot;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _formKey.currentState?.applySnapshot(adjusted);
    });
    return true;
  }

  Future<bool> _triggerSave() async {
    if (_stagingPictureCount > 0 || _isPictureFieldBusy) return false;
    final formState = _formKey.currentState;
    if (formState == null) return false;

    final completer = Completer<bool>();
    _saveCompleter = completer;
    final didValidateAndSubmit = formState.submit();
    if (!didValidateAndSubmit) {
      _saveCompleter = null;
      return false;
    }
    return completer.future;
  }

  Future<void> _handleFormSubmit({
    required String name,
    required String? description,
    required String? videoUrl,
    PictureData? picture,
    Uint8List? uploadedPictureBytes,
    required ExerciseDetails details,
    required Set<int> equipmentIds,
    required Difficulty? difficulty,
    required bool isFavorite,
  }) async {
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final cubit = context.read<ExerciseCubit>();
    var resolvedPicture = picture;
    String? newlySavedUri;
    if (uploadedPictureBytes != null) {
      newlySavedUri = await cubit.savePictureBytes(
        uploadedPictureBytes,
        prefix: 'exercise',
      );
      if (newlySavedUri == null) {
        if (mounted) {
          setState(() {
            _isSubmitting = false;
            _errorMessage = 'Failed to save exercise photo';
          });
        }
        _completeSave(false);
        return;
      }
      _stagedPictureUris.add(newlySavedUri);
      resolvedPicture = PictureData(
        storage: PictureStorage.files,
        uri: newlySavedUri,
      );
    }

    if (widget.isNew) {
      final ExerciseDto? created;
      try {
        created = await cubit.createExercise(
          ExerciseInput(
            name: name,
            description: Nullable(description),
            picture: Nullable(resolvedPicture),
            video: Nullable(
              videoUrl != null
                  ? VideoData(uri: videoUrl, platform: VideoPlatform.youtube)
                  : null,
            ),
            details: details,
            equipmentIds: equipmentIds,
            difficulty: Nullable(difficulty),
            isFavorite: isFavorite,
          ),
          CreatedBy.user,
          _scope,
        );
      } catch (_) {
        if (newlySavedUri != null) {
          unawaited(cubit.deletePictureIfUnreferenced(newlySavedUri));
        }
        if (mounted) {
          setState(() {
            _isSubmitting = false;
            _errorMessage = 'Failed to create exercise';
          });
        }
        _completeSave(false);
        return;
      }
      if (!mounted) {
        if (created == null && newlySavedUri != null) {
          unawaited(cubit.deletePictureIfUnreferenced(newlySavedUri));
        }
        _completeSave(false);
        return;
      }
      if (created != null) {
        _pendingCreatedExercise = created;
        _cleanupStagedPictures(cubit);
        setState(() => _isSubmitting = false);
        _completeSave(true);
        return;
      }
      if (newlySavedUri != null) {
        unawaited(cubit.deletePictureIfUnreferenced(newlySavedUri));
      }
      setState(() {
        _isSubmitting = false;
        _errorMessage =
            cubit.state.error?.description ?? 'Failed to create exercise';
      });
      _completeSave(false);
      return;
    }

    final currentExercise = _loadedExercise ?? cubit.state.selectedExercise;
    if (currentExercise == null || currentExercise.id != widget.exerciseId) {
      if (newlySavedUri != null) {
        unawaited(cubit.deletePictureIfUnreferenced(newlySavedUri));
      }
      setState(() {
        _isSubmitting = false;
        _errorMessage = 'Exercise not found';
      });
      _completeSave(false);
      return;
    }

    final existingVideo = currentExercise.video;
    final bool updated;
    try {
      updated = await cubit.updateExercise(
        currentExercise.id,
        ExerciseInput(
          name: name,
          description: Nullable(description),
          details: details,
          picture: Nullable(resolvedPicture),
          video: Nullable(
            videoUrl != null
                ? VideoData(uri: videoUrl, platform: VideoPlatform.youtube)
                : (existingVideo != null &&
                          existingVideo.platform != VideoPlatform.youtube
                      ? VideoData(
                          uri: existingVideo.uri,
                          platform: existingVideo.platform,
                        )
                      : null),
          ),
          equipmentIds: equipmentIds,
          difficulty: Nullable(difficulty),
          isFavorite: isFavorite,
        ),
        draftScope: _scope,
      );
    } catch (_) {
      if (newlySavedUri != null) {
        unawaited(cubit.deletePictureIfUnreferenced(newlySavedUri));
      }
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _errorMessage = 'Failed to update exercise';
        });
      }
      _completeSave(false);
      return;
    }
    if (!mounted) {
      if (!updated && newlySavedUri != null) {
        unawaited(cubit.deletePictureIfUnreferenced(newlySavedUri));
      }
      _completeSave(false);
      return;
    }
    if (updated) {
      _pendingEditPop = true;
      _cleanupStagedPictures(cubit);
      setState(() => _isSubmitting = false);
      _completeSave(true);
      return;
    }
    if (newlySavedUri != null) {
      unawaited(cubit.deletePictureIfUnreferenced(newlySavedUri));
    }
    setState(() {
      _isSubmitting = false;
      _errorMessage =
          cubit.state.error?.description ?? 'Failed to update exercise';
    });
    _completeSave(false);
  }

  void _onDraftCleared() {
    if (!mounted) return;
    final created = _pendingCreatedExercise;
    if (created != null) {
      _pendingCreatedExercise = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final router = GoRouter.maybeOf(context);
        if (router != null) {
          router.pushReplacement(
            ExerciseDetailScreen.location(created.id, type: created.type),
          );
        } else {
          Navigator.of(context).pop(created);
        }
      });
      return;
    }
    if (_pendingEditPop) {
      _pendingEditPop = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).pop(true);
      });
      return;
    }
    setState(() {
      _isDirty = false;
      _currentSnapshot = _baseSnapshot;
    });
  }

  @override
  void dispose() {
    if (_stagedPictureUris.isNotEmpty) {
      _cleanupStagedPictures(_exerciseCubit);
    }
    _completeSave(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ExerciseCubit, ExerciseState>(
      buildWhen: (previous, current) =>
          previous.isLoading != current.isLoading ||
          previous.error?.description != current.error?.description ||
          (!widget.isNew &&
              previous.selectedExercise != current.selectedExercise),
      listener: (context, state) {
        if (!widget.isNew &&
            !_isLoadingEntity &&
            state.selectedExercise?.id == widget.exerciseId &&
            state.selectedExercise != _loadedExercise) {
          setState(() {
            _syncLoadedExercise(state.selectedExercise!);
          });
        }
      },
      builder: (context, state) {
        if (!widget.isNew && _loadedExercise == null) {
          if (_isLoadingEntity || state.isLoading) {
            return AppScaffold(
              title: 'Edit Exercise',
              showBackButton: true,
              homeEnabled: false,
              scrollable: true,
              body: Padding(
                padding: EdgeInsets.all(context.appSizes.viewPadding),
                child: AppSkeleton.detailPlaceholder(),
              ),
            );
          }
          return AppEntityErrorScreen(
            entityName: 'Exercise',
            title: 'Exercise Not Found',
            errorDescription: state.error?.description,
          );
        }

        final exercise = _loadedExercise;
        if (!widget.isNew &&
            exercise != null &&
            exercise.createdBy == CreatedBy.system) {
          return const AppEntityErrorScreen(
            entityName: 'Exercise',
            title: 'Cannot Edit Exercise',
            errorDescription: 'Built-in exercises cannot be edited. Duplicate it to create an editable copy.',
          );
        }
        final isBusy =
            _isSubmitting ||
            _stagingPictureCount > 0 ||
            _isPictureFieldBusy ||
            state.isLoading;

        return DraftFormScaffold(
          title: widget.isNew ? 'Create Exercise' : 'Edit Exercise',
          scope: _scope,
          isNew: widget.isNew,
          baseFingerprint: _baseFingerprint,
          legacyBaseFingerprints: widget.isNew
              ? const {}
              : {_baseSnapshot.legacyBaseFingerprintWithoutPicture()},
          formVersion: _formVersion,
          isBusy: isBusy,
          isDirty: _isDirty,
          errorMessage: _errorMessage,
          encodeDraft: () =>
              _currentSnapshot.encodeDraftEnvelope(base: _baseFingerprint),
          onRestoreDraft: _onRestoreDraft,
          onSave: _triggerSave,
          onDraftCleared: _onDraftCleared,
          consumesDraftInSave: true,
          child: ExerciseForm(
            key: _formKey,
            isLoading: isBusy,
            showSubmitButton: false,
            submitLabel: widget.isNew ? 'CREATE EXERCISE' : 'UPDATE EXERCISE',
            submitIcon: widget.isNew ? Icons.add : Icons.save,
            initialType: _currentSnapshot.type,
            allowTypeSelection: widget.isNew,
            allowCardioUnitEditing: widget.isNew
                ? true
                : !(exercise?.isCardioUnitLocked ?? false),
            initialName: _currentSnapshot.name,
            initialDescription: _currentSnapshot.description.isEmpty
                ? null
                : _currentSnapshot.description,
            initialVideoUrl: _currentSnapshot.videoUrl.isEmpty
                ? null
                : _currentSnapshot.videoUrl,
            initialPicture: _currentSnapshot.picture,
            onUploadedPictureBytes: (bytes) =>
                unawaited(_stageUploadedPicture(bytes)),
            onPictureBusyChanged: (busy) {
              if (!mounted || _isPictureFieldBusy == busy) return;
              setState(() => _isPictureFieldBusy = busy);
            },
            initialMuscleGroup: _currentSnapshot.muscleGroup,
            initialPrimaryMuscles: _currentSnapshot.primaryMuscles,
            initialSecondaryMuscles: _currentSnapshot.secondaryMuscles,
            initialEquipmentIds: _currentSnapshot.equipmentIds,
            initialEquipmentNames: {
              for (final e in exercise?.equipments ?? const []) e.id: e.name,
            },
            initialDifficulty: _currentSnapshot.difficulty,
            initialWeightProgress: _currentSnapshot.weightProgress,
            initialCardioBaseMode: _currentSnapshot.cardioBaseMode,
            initialCardioUnitType: _currentSnapshot.cardioUnitType,
            initialCardioUnit: _currentSnapshot.cardioUnit,
            initialIsFavorite: _currentSnapshot.isFavorite,
            onSnapshotChanged: _onSnapshotChanged,
            onSubmit: _handleFormSubmit,
          ),
        );
      },
    );
  }
}
