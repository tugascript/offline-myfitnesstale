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

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/core/dtos/picture_dto.dart';
import '../../../../data/services/storage/local_file_storage_service.dart';
import '../../../../data/utils/display_names.dart';
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/exercise_details.dart';
import '../../../../data/utils/json_data.dart';
import '../../../../data/utils/youtube_video_utils.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../../view_models/exercise_cubit.dart';
import '../../view_models/states/exercise_state.dart';
import 'exercise_draft_codec.dart';

class ExerciseForm extends StatefulWidget {
  final bool isLoading;
  final String submitLabel;
  final IconData? submitIcon;
  final bool showSubmitButton;
  final ValueChanged<ExerciseDraftSnapshot>? onSnapshotChanged;
  final ValueChanged<Uint8List>? onUploadedPictureBytes;
  final LocalFileStorageService? storageService;
  final EntityImagePicker? pickImageBytes;
  final EntityPictureEditor? editPictureBytes;

  final ExerciseType initialType;
  final bool allowTypeSelection;
  final bool allowCardioUnitEditing;
  final String initialName;
  final String? initialDescription;
  final String? initialVideoUrl;
  final PictureData? initialPicture;
  final ValueChanged<bool>? onPictureBusyChanged;
  final MuscleGroup? initialMuscleGroup;
  final Set<Muscle> initialPrimaryMuscles;
  final Set<Muscle> initialSecondaryMuscles;
  final Set<int> initialEquipmentIds;
  final Difficulty? initialDifficulty;
  final ExerciseWeightProgress initialWeightProgress;
  final CardioBaseMode initialCardioBaseMode;
  final CardioUnitType initialCardioUnitType;
  final String initialCardioUnit;
  final bool initialIsFavorite;

  final void Function({
    required String name,
    required String? description,
    required String? videoUrl,
    PictureData? picture,
    Uint8List? uploadedPictureBytes,
    required ExerciseDetails details,
    required Set<int> equipmentIds,
    required Difficulty? difficulty,
    required bool isFavorite,
  })
  onSubmit;

  const ExerciseForm({
    super.key,
    required this.isLoading,
    required this.submitLabel,
    this.submitIcon,
    this.showSubmitButton = true,
    this.onSnapshotChanged,
    this.onUploadedPictureBytes,
    this.onPictureBusyChanged,
    this.storageService,
    this.pickImageBytes,
    this.editPictureBytes,
    this.initialType = ExerciseType.strength,
    this.allowTypeSelection = true,
    this.allowCardioUnitEditing = true,
    required this.initialName,
    required this.initialDescription,
    this.initialVideoUrl,
    this.initialPicture,
    this.initialMuscleGroup,
    this.initialPrimaryMuscles = const {},
    this.initialSecondaryMuscles = const {},
    required this.initialEquipmentIds,
    required this.initialDifficulty,
    this.initialWeightProgress = ExerciseWeightProgress.positive,
    this.initialCardioBaseMode = CardioBaseMode.time,
    this.initialCardioUnitType = CardioUnitType.distance,
    this.initialCardioUnit = '',
    required this.initialIsFavorite,
    required this.onSubmit,
  });

  @override
  State<ExerciseForm> createState() => ExerciseFormState();
}

class ExerciseFormState extends State<ExerciseForm> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _videoUrlController = TextEditingController();
  final _cardioUnitController = TextEditingController();
  late final _FormData _data;
  bool _hasVideoUrl = false;
  bool _equipmentSelectionLoaded = false;
  PictureDto? _initialPicture;
  String? _pictureError;
  Uint8List? _pendingPictureBytes;
  final _pictureFieldKey = GlobalKey<EntityPictureFormFieldState>();
  int _pictureResetToken = 0;

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      if (!mounted) return;
      final cubit = context.read<ExerciseCubit>();
      final loaded = await cubit.getSelectionEquipments();
      if (!mounted || !loaded) return;
      final selection = cubit.state.equipmentSelection;
      _equipmentSelectionLoaded = true;
      if (_data.equipmentIds.any((id) => !selection.containsKey(id))) {
        setState(() {
          _data.equipmentIds.removeWhere((id) => !selection.containsKey(id));
        });
        _notifySnapshotChanged();
      }
    });
    _data = _FormData(
      type: widget.initialType,
      picture: widget.initialPicture,
      muscleGroup: widget.initialMuscleGroup,
      primaryMuscles: {...widget.initialPrimaryMuscles},
      secondaryMuscles: {...widget.initialSecondaryMuscles},
      equipmentIds: {...widget.initialEquipmentIds},
      difficulty: widget.initialDifficulty,
      weightProgress: widget.initialWeightProgress,
      cardioBaseMode: widget.initialCardioBaseMode,
      cardioUnitType: widget.initialCardioUnitType,
      isFavorite: widget.initialIsFavorite,
    );
    _initialPicture = widget.initialPicture != null
        ? PictureDto.fromModel(widget.initialPicture!)
        : null;
    _nameController.text = widget.initialName;
    _descriptionController.text = widget.initialDescription ?? '';
    _videoUrlController.text = widget.initialVideoUrl ?? '';
    _hasVideoUrl = _videoUrlController.text.isNotEmpty;
    _cardioUnitController.text = widget.initialCardioUnit;
  }

  @override
  void didUpdateWidget(covariant ExerciseForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.allowCardioUnitEditing && !widget.allowCardioUnitEditing) {
      _data.cardioUnitType = widget.initialCardioUnitType;
      _cardioUnitController.text = widget.initialCardioUnit;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _videoUrlController.dispose();
    _cardioUnitController.dispose();
    super.dispose();
  }

  bool get _hasAvailableGroupMuscles {
    final muscleGroup = _data.muscleGroup;
    if (muscleGroup == null) {
      return false;
    }
    return Muscle.fromMuscleGroup(muscleGroup).any(
      (m) =>
          !_data.primaryMuscles.contains(m) &&
          !_data.secondaryMuscles.contains(m),
    );
  }

  List<Muscle> _muscleDropdownItems({
    required Muscle currentItem,
    required Set<Muscle> excludedMuscles,
  }) {
    final muscleGroup = _data.muscleGroup;
    final availableMuscles = muscleGroup != null
        ? Muscle.fromMuscleGroup(muscleGroup)
        : Muscle.values.toSet();
    final items = availableMuscles
        .where((m) => m == currentItem || !excludedMuscles.contains(m))
        .toList();
    if (!items.contains(currentItem)) {
      items.insert(0, currentItem);
    }
    return items;
  }

  ExerciseDraftSnapshot _toSnapshot() {
    return ExerciseDraftSnapshot(
      type: _data.type,
      name: _nameController.text,
      description: _descriptionController.text,
      videoUrl: _videoUrlController.text,
      picture: _data.picture,
      muscleGroup: _data.muscleGroup,
      primaryMuscles: {..._data.primaryMuscles},
      secondaryMuscles: {..._data.secondaryMuscles},
      equipmentIds: {..._data.equipmentIds},
      difficulty: _data.difficulty,
      weightProgress: _data.weightProgress,
      cardioBaseMode: _data.cardioBaseMode,
      cardioUnitType: _data.cardioUnitType,
      cardioUnit: _cardioUnitController.text,
      isFavorite: _data.isFavorite,
    );
  }

  void _notifySnapshotChanged() {
    widget.onSnapshotChanged?.call(_toSnapshot());
  }

  void applySnapshot(ExerciseDraftSnapshot snapshot) {
    setState(() {
      _data
        ..type = widget.allowTypeSelection ? snapshot.type : _data.type
        ..picture = snapshot.picture
        ..muscleGroup = snapshot.muscleGroup
        ..primaryMuscles = {...snapshot.primaryMuscles}
        ..secondaryMuscles = {...snapshot.secondaryMuscles}
        ..equipmentIds = {...snapshot.equipmentIds}
        ..difficulty = snapshot.difficulty
        ..weightProgress = snapshot.weightProgress
        ..cardioBaseMode = snapshot.cardioBaseMode
        ..cardioUnitType = widget.allowCardioUnitEditing
            ? snapshot.cardioUnitType
            : _data.cardioUnitType
        ..isFavorite = snapshot.isFavorite;
      _nameController.text = snapshot.name;
      _descriptionController.text = snapshot.description;
      _videoUrlController.text = snapshot.videoUrl;
      _hasVideoUrl = snapshot.videoUrl.isNotEmpty;
      if (widget.allowCardioUnitEditing) {
        _cardioUnitController.text = snapshot.cardioUnit;
      }
      _initialPicture = snapshot.picture != null
          ? PictureDto.fromModel(snapshot.picture!)
          : null;
      _pendingPictureBytes = null;
      _pictureError = null;
      _pictureResetToken++;
    });
  }

  bool submit() {
    final formState = _formKey.currentState;
    if (formState == null || !formState.validate()) {
      return false;
    }
    final pictureValid =
        _pictureFieldKey.currentState?.validateSelection() ?? true;
    if (!pictureValid || _pictureError != null) {
      return false;
    }
    if (_data.type == ExerciseType.strength && _data.muscleGroup == null) {
      return false;
    }

    formState.save();
    final ExerciseDetails details = switch (_data.type) {
      ExerciseType.strength => StrengthExerciseDetails(
        muscleGroup: _data.muscleGroup!,
        muscles: TargetMuscles(
          primary: _data.primaryMuscles,
          secondary: _data.secondaryMuscles,
        ),
        weightProgress: _data.weightProgress,
      ),
      ExerciseType.cardio => CardioExerciseDetails(
        defaultMode: _data.cardioBaseMode,
        unitType: widget.allowCardioUnitEditing
            ? _data.cardioUnitType
            : widget.initialCardioUnitType,
        unit: widget.allowCardioUnitEditing
            ? _cardioUnitController.text.trim()
            : widget.initialCardioUnit.trim(),
      ),
    };

    final selection = context.read<ExerciseCubit>().state.equipmentSelection;
    final equipmentIds = _equipmentSelectionLoaded
        ? _data.equipmentIds.where(selection.containsKey).toSet()
        : _data.equipmentIds;

    widget.onSubmit(
      name: _nameController.text.trim(),
      description: _descriptionController.text.trim().isEmpty
          ? null
          : _descriptionController.text.trim(),
      videoUrl: _videoUrlController.text.trim().isEmpty
          ? null
          : _videoUrlController.text.trim(),
      picture: _data.picture,
      uploadedPictureBytes: _pendingPictureBytes,
      details: details,
      equipmentIds: equipmentIds,
      difficulty: _data.difficulty,
      isFavorite: _data.isFavorite,
    );
    return true;
  }

  void _addMuscle(Set<Muscle> targetMuscles) {
    final muscleGroup = _data.muscleGroup;
    if (muscleGroup == null) {
      return;
    }
    for (final m in Muscle.fromMuscleGroup(muscleGroup)) {
      if (!(_data.primaryMuscles.contains(m) ||
          _data.secondaryMuscles.contains(m))) {
        setState(() {
          targetMuscles.add(m);
        });
        _notifySnapshotChanged();
        break;
      }
    }
  }

  Widget _buildTypeHeader() {
    if (widget.allowTypeSelection) {
      return ExerciseTypeToggle(
        key: const ValueKey('exercise-form-type-toggle'),
        selectedType: _data.type,
        enabled: !widget.isLoading,
        onChanged: (nextType) {
          setState(() {
            _data.type = nextType;
          });
          _notifySnapshotChanged();
        },
      );
    }

    return Align(
      alignment: Alignment.centerLeft,
      child: AppChip(
        key: const ValueKey('exercise-form-locked-type'),
        isCompact: true,
        icon: _data.type == ExerciseType.cardio
            ? Icons.directions_run
            : Icons.fitness_center,
        label: EnumDisplayNames.getExerciseTypeDisplayName(_data.type),
      ),
    );
  }

  Widget _buildStrengthSection(AppSizes sizes) {
    final colors = context.appColors;
    return AppFormSection(
      title: 'Targeting & Progression',
      icon: Icons.track_changes,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppDropdown<MuscleGroup>(
            isLoading: widget.isLoading,
            value: _data.muscleGroup,
            filled: true,
            emptyLabel: 'Muscle Group',
            labelText: 'Muscle Group',
            items: MuscleGroup.values,
            labelBuilder: (d) => EnumDisplayNames.getMuscleGroupDisplayName(d),
            onChanged: (value) {
              setState(() {
                _data.muscleGroup = value;
                if (value == null) {
                  _data.primaryMuscles.clear();
                  _data.secondaryMuscles.clear();
                } else {
                  final allowedMuscles = Muscle.fromMuscleGroup(value);
                  _data.primaryMuscles.retainAll(allowedMuscles);
                  _data.secondaryMuscles.retainAll(allowedMuscles);
                }
              });
              _notifySnapshotChanged();
            },
            onSaved: (value) {
              if (value != null) {
                setState(() {
                  _data.muscleGroup = value;
                });
              }
            },
            validator: (value) =>
                value == null ? 'Please select a muscle group' : null,
          ),
          SizedBox(height: sizes.spacing),
          AppDropdown<ExerciseWeightProgress>(
            isLoading: widget.isLoading,
            value: _data.weightProgress,
            filled: true,
            emptyLabel: 'Weight Progress',
            showEmptyValue: false,
            items: ExerciseWeightProgress.values,
            labelText: 'Weight Progress',
            labelBuilder: (d) =>
                EnumDisplayNames.getExerciseWeightProgressDisplayName(d),
            onChanged: (value) {
              if (value != null) {
                setState(() {
                  _data.weightProgress = value;
                });
                _notifySnapshotChanged();
              }
            },
            onSaved: (value) {
              if (value != null) {
                setState(() {
                  _data.weightProgress = value;
                });
              }
            },
          ),
          SizedBox(height: sizes.spacing),
          const AppDivider(),
          SizedBox(height: sizes.spacing),
          Text(
            'Primary Muscles',
            style: TextStyle(
              fontSize: sizes.fontSize,
              fontWeight: FontWeight.w600,
              color: colors.textMuted,
            ),
          ),
          SizedBox(height: sizes.halfSpacing),
          AppDynamicListInput<Muscle>(
            filled: true,
            items: _data.primaryMuscles.toList(),
            addEnabled: _hasAvailableGroupMuscles,
            itemBuilder: (context, index, item) {
              return AppDropdown<Muscle>(
                isLoading: widget.isLoading,
                filled: true,
                value: item,
                emptyLabel: 'Primary Muscle',
                items: _muscleDropdownItems(
                  currentItem: item,
                  excludedMuscles: _data.secondaryMuscles,
                ),
                labelBuilder: (d) => EnumDisplayNames.getMuscleDisplayName(d),
                onChanged: (value) {
                  setState(() {
                    _data.primaryMuscles.remove(item);
                    if (value != null) {
                      _data.primaryMuscles.add(value);
                    }
                  });
                  _notifySnapshotChanged();
                },
                onSaved: (value) {
                  if (value != null) {
                    setState(() {
                      _data.primaryMuscles.add(value);
                    });
                  }
                },
              );
            },
            onChanged: (value) {
              setState(() {
                _data.primaryMuscles = value.toSet();
              });
              _notifySnapshotChanged();
            },
            onAdd: () => _addMuscle(_data.primaryMuscles),
            keyBuilder: (item) => ValueKey(item),
            addLabel: 'Add Muscle',
            isLoading: widget.isLoading,
          ),
          SizedBox(height: sizes.spacing),
          Text(
            'Secondary Muscles',
            style: TextStyle(
              fontSize: sizes.fontSize,
              fontWeight: FontWeight.w600,
              color: colors.textMuted,
            ),
          ),
          SizedBox(height: sizes.halfSpacing),
          AppDynamicListInput<Muscle>(
            items: _data.secondaryMuscles.toList(),
            filled: true,
            addEnabled: _hasAvailableGroupMuscles,
            itemBuilder: (context, index, item) {
              return AppDropdown<Muscle>(
                isLoading: widget.isLoading,
                value: item,
                filled: true,
                emptyLabel: 'Secondary Muscle',
                items: _muscleDropdownItems(
                  currentItem: item,
                  excludedMuscles: _data.primaryMuscles,
                ),
                labelBuilder: (d) => EnumDisplayNames.getMuscleDisplayName(d),
                onChanged: (value) {
                  setState(() {
                    _data.secondaryMuscles.remove(item);
                    if (value != null) {
                      _data.secondaryMuscles.add(value);
                    }
                  });
                  _notifySnapshotChanged();
                },
                onSaved: (value) {
                  if (value != null) {
                    setState(() {
                      _data.secondaryMuscles.add(value);
                    });
                  }
                },
              );
            },
            onChanged: (value) {
              setState(() {
                _data.secondaryMuscles = value.toSet();
              });
              _notifySnapshotChanged();
            },
            onAdd: () => _addMuscle(_data.secondaryMuscles),
            keyBuilder: (item) => ValueKey(item),
            addLabel: 'Add Muscle',
            isLoading: widget.isLoading,
          ),
        ],
      ),
    );
  }

  Widget _buildCardioSection(AppSizes sizes) {
    final theme = context.appTheme;
    return AppFormSection(
      title: 'Cardio Tracking',
      icon: Icons.directions_run,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppDropdown<CardioBaseMode>(
            key: const ValueKey('exercise-form-cardio-mode'),
            isLoading: widget.isLoading,
            value: _data.cardioBaseMode,
            filled: true,
            emptyLabel: 'Default Mode',
            labelText: 'Default Mode',
            showEmptyValue: false,
            items: CardioBaseMode.values,
            labelBuilder: EnumDisplayNames.getCardioBaseModeDisplayName,
            onChanged: (value) {
              if (value != null) {
                setState(() {
                  _data.cardioBaseMode = value;
                });
                _notifySnapshotChanged();
              }
            },
            onSaved: (value) {
              if (value != null) {
                setState(() {
                  _data.cardioBaseMode = value;
                });
              }
            },
          ),
          SizedBox(height: sizes.spacing),
          AppDropdown<CardioUnitType>(
            key: const ValueKey('exercise-form-cardio-unit-type'),
            isLoading: widget.isLoading,
            enabled: widget.allowCardioUnitEditing,
            value: _data.cardioUnitType,
            filled: true,
            emptyLabel: 'Unit Type',
            labelText: 'Unit Type',
            showEmptyValue: false,
            items: CardioUnitType.values,
            labelBuilder: EnumDisplayNames.getCardioUnitTypeDisplayName,
            onChanged: (value) {
              if (value != null && widget.allowCardioUnitEditing) {
                setState(() {
                  _data.cardioUnitType = value;
                });
                _notifySnapshotChanged();
              }
            },
            onSaved: (value) {
              if (value != null && widget.allowCardioUnitEditing) {
                setState(() {
                  _data.cardioUnitType = value;
                });
              }
            },
          ),
          SizedBox(height: sizes.spacing),
          AppTextFormField(
            key: const ValueKey('exercise-form-cardio-unit'),
            filled: true,
            maxLines: 1,
            isLoading: widget.isLoading,
            enabled: widget.allowCardioUnitEditing,
            controller: _cardioUnitController,
            labelText: 'Unit',
            hintText: 'e.g., km, m, laps, steps',
            onChanged: (_) {
              if (!widget.allowCardioUnitEditing) {
                return;
              }
              _notifySnapshotChanged();
            },
            validator: (value) {
              if (!widget.allowCardioUnitEditing) {
                return null;
              }
              if (value == null || value.trim().isEmpty) {
                return 'Please enter a unit';
              }
              return null;
            },
          ),
          if (!widget.allowCardioUnitEditing) ...[
            SizedBox(height: sizes.halfSpacing),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                key: const ValueKey('exercise-form-locked-cardio-unit-note'),
                'Unit type and unit cannot be changed while this exercise is used in workouts, workout history, cardio goals, or cardio records.',
                style: TextStyle(
                  fontSize: sizes.smallFontSize,
                  color: theme.colorScheme.secondary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildTypeHeader(),
          SizedBox(height: sizes.spacing),
          AppFormSection(
            title: 'Basics',
            icon: Icons.tune,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.start,
                  mainAxisSize: MainAxisSize.max,
                  children: [
                    Expanded(
                      child: AppTextFormField(
                        filled: true,
                        maxLines: 1,
                        isLoading: widget.isLoading,
                        controller: _nameController,
                        labelText: "Name",
                        hintText: "Enter exercise name",
                        onChanged: (_) => _notifySnapshotChanged(),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please enter a name';
                          }
                          return null;
                        },
                      ),
                    ),
                    FavoriteIconButton(
                      isFavorite: _data.isFavorite,
                      onFavoriteToggle: () {
                        setState(() {
                          _data.isFavorite = !_data.isFavorite;
                        });
                        _notifySnapshotChanged();
                      },
                    ),
                  ],
                ),
                SizedBox(height: sizes.spacing),
                AppTextFormField(
                  filled: true,
                  isLoading: widget.isLoading,
                  controller: _descriptionController,
                  labelText: "Description",
                  hintText: "Enter exercise description",
                  maxLines: 4,
                  onChanged: (_) => _notifySnapshotChanged(),
                ),
                SizedBox(height: sizes.spacing),
                AppTextFormField(
                  filled: true,
                  isLoading: widget.isLoading,
                  controller: _videoUrlController,
                  labelText: "YouTube Video URL",
                  hintText: "https://www.youtube.com/watch?v=...",
                  maxLines: 1,
                  keyboardType: TextInputType.url,
                  prefixIcon: Icon(
                    Icons.ondemand_video,
                    size: sizes.subtitleIconSize,
                  ),
                  showClearButton: _hasVideoUrl,
                  onClear: () {
                    _videoUrlController.clear();
                    setState(() {
                      _hasVideoUrl = false;
                    });
                    _notifySnapshotChanged();
                  },
                  onChanged: (value) {
                    final hasValue = value.isNotEmpty;
                    if (hasValue != _hasVideoUrl) {
                      setState(() {
                        _hasVideoUrl = hasValue;
                      });
                    }
                    _notifySnapshotChanged();
                  },
                  validator: YoutubeVideoUtils.validateOptionalUrl,
                ),
                SizedBox(height: sizes.spacing),
                AppDropdown<Difficulty>(
                  isLoading: widget.isLoading,
                  value: _data.difficulty,
                  filled: true,
                  emptyLabel: 'Difficulty',
                  labelText: 'Difficulty',
                  items: Difficulty.values,
                  labelBuilder: (d) =>
                      EnumDisplayNames.getDifficultyDisplayName(d),
                  onChanged: (value) {
                    setState(() {
                      _data.difficulty = value;
                    });
                    _notifySnapshotChanged();
                  },
                  onSaved: (value) {
                    if (value != null) {
                      setState(() {
                        _data.difficulty = value;
                      });
                    }
                  },
                ),
              ],
            ),
          ),
          SizedBox(height: sizes.spacing),
          if (_data.type == ExerciseType.cardio)
            _buildCardioSection(sizes)
          else
            _buildStrengthSection(sizes),
          SizedBox(height: sizes.spacing),
          AppFormSection(
            title: 'Photo',
            icon: Icons.photo_outlined,
            child: EntityPictureFormField(
              key: _pictureFieldKey,
              resetToken: _pictureResetToken,
              keyPrefix: 'exercise-photo',
              label: 'Photo (Optional, Horizontal 4:3)',
              urlHintText: 'https://example.com/exercise.jpg',
              cropHintText: 'Only horizontal 4:3 photos are supported. Drag corners to frame the exercise.',
              initialPicture: _initialPicture,
              storageService: widget.storageService,
              pickImageBytes: widget.pickImageBytes,
              editPictureBytes: widget.editPictureBytes,
              enabled: !widget.isLoading,
              errorText: _pictureError,
              onBusyChanged: widget.onPictureBusyChanged,
              onChanged: (selection) {
                var snapshotChanged = false;
                setState(() {
                  _pictureError = selection.validationError;
                  switch (selection.mode) {
                    case EntityPictureSourceMode.none:
                      _pendingPictureBytes = null;
                      _data.picture = null;
                      snapshotChanged = true;
                    case EntityPictureSourceMode.url:
                      if (selection.isValid && selection.picture != null) {
                        _pendingPictureBytes = null;
                        _data.picture = selection.picture;
                        snapshotChanged = true;
                      }
                    case EntityPictureSourceMode.upload:
                      if (selection.uploadedBytes != null) {
                        if (widget.onUploadedPictureBytes != null) {
                          _pendingPictureBytes = null;
                          widget.onUploadedPictureBytes!(
                            selection.uploadedBytes!,
                          );
                        } else {
                          _pendingPictureBytes = selection.uploadedBytes;
                          _data.picture = null;
                          snapshotChanged = true;
                        }
                      } else if (selection.picture != null) {
                        _pendingPictureBytes = null;
                        _data.picture = selection.picture;
                        snapshotChanged = true;
                      }
                  }
                });
                if (snapshotChanged) {
                  _notifySnapshotChanged();
                }
              },
            ),
          ),
          BlocBuilder<ExerciseCubit, ExerciseState>(
            buildWhen: (prev, curr) =>
                prev.isLoading != curr.isLoading ||
                !mapEquals(prev.equipmentSelection, curr.equipmentSelection),
            builder: (context, state) {
              final equipmentIds = state.equipmentSelection.keys.toList();
              if (equipmentIds.isEmpty) {
                return const SizedBox.shrink();
              }

              return Padding(
                padding: EdgeInsets.only(top: sizes.spacing),
                child: AppFormSection(
                  title: 'Equipment',
                  icon: Icons.fitness_center,
                  child: AppDynamicListInput<int>(
                    items: _data.equipmentIds.toList(),
                    filled: true,
                    itemBuilder: (context, index, item) {
                      return AppDropdown<int>(
                        isLoading: widget.isLoading,
                        value: state.equipmentSelection.containsKey(item)
                            ? item
                            : null,
                        filled: true,
                        emptyLabel: 'Equipment',
                        items: equipmentIds,
                        labelBuilder: (d) => state.equipmentSelection[d]!,
                        onChanged: (value) {
                          setState(() {
                            _data.equipmentIds.remove(item);
                            if (value != null) {
                              _data.equipmentIds.add(value);
                            }
                          });
                          _notifySnapshotChanged();
                        },
                        onSaved: (value) {
                          if (value != null) {
                            setState(() {
                              _data.equipmentIds.add(value);
                            });
                          }
                        },
                      );
                    },
                    onChanged: (value) {
                      setState(() {
                        _data.equipmentIds = value.toSet();
                      });
                      _notifySnapshotChanged();
                    },
                    onAdd: () {
                      if (equipmentIds.isEmpty ||
                          _data.equipmentIds.length >= equipmentIds.length) {
                        return;
                      }

                      for (final id in equipmentIds) {
                        if (!_data.equipmentIds.contains(id)) {
                          setState(() {
                            _data.equipmentIds.add(id);
                          });
                          _notifySnapshotChanged();
                          break;
                        }
                      }
                    },
                    keyBuilder: (item) => ValueKey(item),
                    addLabel: 'Add Equipment',
                    isLoading: state.isLoading,
                  ),
                ),
              );
            },
          ),
          if (widget.showSubmitButton) ...[
            SizedBox(height: sizes.spacing),
            AppElevatedButton(
              onPressed: submit,
              isLoading: widget.isLoading,
              label: widget.submitLabel,
              icon: widget.submitIcon ?? Icons.add,
            ),
          ],
        ],
      ),
    );
  }
}

final class _FormData {
  ExerciseType type;
  PictureData? picture;
  MuscleGroup? muscleGroup;
  Set<Muscle> primaryMuscles;
  Set<Muscle> secondaryMuscles;
  Set<int> equipmentIds;
  Difficulty? difficulty;
  ExerciseWeightProgress weightProgress;
  CardioBaseMode cardioBaseMode;
  CardioUnitType cardioUnitType;
  bool isFavorite;

  _FormData({
    required this.type,
    this.picture,
    required this.muscleGroup,
    required this.primaryMuscles,
    required this.secondaryMuscles,
    required this.equipmentIds,
    required this.difficulty,
    required this.weightProgress,
    required this.cardioBaseMode,
    required this.cardioUnitType,
    required this.isFavorite,
  });
}
