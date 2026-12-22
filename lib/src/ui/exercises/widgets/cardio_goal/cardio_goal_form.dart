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

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../../data/utils/display_names.dart';
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/exercise_details.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';

class CardioGoalForm extends StatefulWidget {
  final String? initialName;
  final CardioBaseMode initialMode;
  final int initialQuantity;
  final int initialDurationSecs;
  final int? initialExerciseId;
  final String? initialUnit;
  final List<ExerciseDto> exercises;
  final bool showExerciseSelection;
  final bool isLoading;
  final String submitLabel;
  final IconData? submitIcon;
  final ValueChanged<bool>? onDirtyChanged;
  final void Function({
    String? name,
    required CardioBaseMode mode,
    required int targetQuantity,
    required int targetDurationSecs,
    required int exerciseId,
  })
  onSubmit;

  const CardioGoalForm({
    super.key,
    this.initialName,
    this.initialMode = CardioBaseMode.units,
    this.initialQuantity = 0,
    this.initialDurationSecs = 0,
    this.initialExerciseId,
    this.initialUnit,
    this.exercises = const [],
    this.showExerciseSelection = false,
    required this.isLoading,
    required this.submitLabel,
    this.submitIcon,
    this.onDirtyChanged,
    required this.onSubmit,
  });

  @override
  State<CardioGoalForm> createState() => _CardioGoalFormState();
}

class _CardioGoalFormState extends State<CardioGoalForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _quantityController;
  late CardioBaseMode _mode;
  late int _durationSecs;
  int? _selectedExerciseId;
  bool _isDirty = false;

  void _notifyDirtyIfChanged() {
    final initialQty = widget.initialQuantity > 0
        ? widget.initialQuantity.toString()
        : '';
    final isDirty =
        _nameController.text.trim() != (widget.initialName ?? '').trim() ||
        _quantityController.text != initialQty ||
        _mode != widget.initialMode ||
        _durationSecs != widget.initialDurationSecs ||
        _selectedExerciseId != widget.initialExerciseId;
    if (isDirty != _isDirty) {
      _isDirty = isDirty;
      widget.onDirtyChanged?.call(isDirty);
    }
  }

  @override
  void initState() {
    super.initState();
    _selectedExerciseId = widget.initialExerciseId;
    _mode = widget.initialMode;
    _durationSecs = widget.initialDurationSecs;
    _nameController = TextEditingController(text: widget.initialName ?? '');
    _quantityController = TextEditingController(
      text: widget.initialQuantity > 0 ? widget.initialQuantity.toString() : '',
    );
    _nameController.addListener(_notifyDirtyIfChanged);
    _quantityController.addListener(_notifyDirtyIfChanged);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _quantityController.dispose();
    super.dispose();
  }

  CardioExerciseDetails? _findSelectedCardioDetails() {
    if (_selectedExerciseId == null) return null;
    for (final exercise in widget.exercises) {
      if (exercise.id == _selectedExerciseId) {
        final details = exercise.details;
        if (details is CardioExerciseDetails) {
          return details;
        }
      }
    }
    return null;
  }

  String _resolvedUnitLabel() {
    final details = _findSelectedCardioDetails();
    if (details != null && details.unit.trim().isNotEmpty) {
      return details.unit.trim();
    }
    if (widget.initialUnit != null && widget.initialUnit!.trim().isNotEmpty) {
      return widget.initialUnit!.trim();
    }
    return 'units';
  }

  void _onExerciseChanged(int? exerciseId) {
    if (exerciseId == _selectedExerciseId) return;
    final hadPreviousExercise = _selectedExerciseId != null;
    setState(() {
      _selectedExerciseId = exerciseId;
      if (hadPreviousExercise) {
        _quantityController.clear();
        _durationSecs = 0;
      }
      final details = _findSelectedCardioDetails();
      if (details != null) {
        _mode = details.defaultMode;
      }
    });
    _notifyDirtyIfChanged();
  }

  void _handleSubmit() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final exerciseId = widget.showExerciseSelection
        ? _selectedExerciseId
        : widget.initialExerciseId;
    if (exerciseId == null) {
      return;
    }

    final trimmedName = _nameController.text.trim();
    final name = trimmedName.isEmpty ? null : trimmedName;
    final trimmedQuantity = _quantityController.text.trim();
    final targetQuantity = trimmedQuantity.isEmpty
        ? 0
        : (int.tryParse(trimmedQuantity) ?? 0);

    widget.onSubmit(
      name: name,
      mode: _mode,
      targetQuantity: targetQuantity,
      targetDurationSecs: _durationSecs,
      exerciseId: exerciseId,
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final unitLabel = _resolvedUnitLabel();
    final exerciseNamesById = {
      for (final exercise in widget.exercises) exercise.id: exercise.name,
    };

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.showExerciseSelection) ...[
            AppDropdown<int>(
              key: const ValueKey('cardio-goal-exercise-dropdown'),
              filled: true,
              isLoading: widget.isLoading,
              value: _selectedExerciseId,
              emptyLabel: 'Exercise',
              labelText: 'Exercise',
              items: widget.exercises.map((e) => e.id).toList(),
              labelBuilder: (id) => exerciseNamesById[id] ?? '$id',
              onChanged: _onExerciseChanged,
              onSaved: (value) {
                _selectedExerciseId = value;
              },
              validator: (value) =>
                  value == null ? 'Please select an exercise' : null,
            ),
            SizedBox(height: sizes.spacing),
          ],
          SizedBox(
            width: double.infinity,
            child: AppSegmentedButton<CardioBaseMode>(
              key: const ValueKey('cardio-goal-mode-toggle'),
              showSelectedIcon: false,
              enabled: !widget.isLoading,
              segments: [
                ButtonSegment<CardioBaseMode>(
                  value: CardioBaseMode.units,
                  icon: Icon(Icons.flag_outlined, size: sizes.iconXs),
                  label: Text(
                    EnumDisplayNames.getCardioBaseModeDisplayName(
                      CardioBaseMode.units,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: sizes.smallFontSize),
                  ),
                ),
                ButtonSegment<CardioBaseMode>(
                  value: CardioBaseMode.time,
                  icon: Icon(Icons.timer_outlined, size: sizes.iconXs),
                  label: Text(
                    EnumDisplayNames.getCardioBaseModeDisplayName(
                      CardioBaseMode.time,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: sizes.smallFontSize),
                  ),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: (selection) {
                if (selection.isEmpty) return;
                final nextMode = selection.first;
                if (nextMode != _mode) {
                  setState(() {
                    _mode = nextMode;
                  });
                  _notifyDirtyIfChanged();
                }
              },
            ),
          ),
          SizedBox(height: sizes.spacing),
          AppTextFormField(
            key: const ValueKey('cardio-goal-quantity-input'),
            filled: true,
            isLoading: widget.isLoading,
            controller: _quantityController,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            labelText: _mode == CardioBaseMode.units
                ? 'Target Quantity ($unitLabel)'
                : 'Min Quantity ($unitLabel, optional)',
            validator: (val) {
              final trimmed = val?.trim() ?? '';
              if (trimmed.isEmpty) {
                return _mode == CardioBaseMode.units ? 'Required' : null;
              }
              final parsed = int.tryParse(trimmed);
              if (parsed == null) {
                return 'Must be a whole number';
              }
              if (_mode == CardioBaseMode.units && parsed <= 0) {
                return 'Must be greater than 0';
              }
              if (parsed < 0) {
                return 'Cannot be negative';
              }
              return null;
            },
          ),
          SizedBox(height: sizes.spacing),
          CardioDurationInput(
            key: const ValueKey('cardio-goal-duration-input'),
            seconds: _durationSecs,
            allowHours: true,
            minSeconds: 0,
            enabled: !widget.isLoading,
            labelText: _mode == CardioBaseMode.time
                ? 'Target Duration'
                : 'Max Time (optional)',
            sheetTitle: 'Target Duration',
            validator: (_) {
              if (_mode == CardioBaseMode.time && _durationSecs <= 0) {
                return 'Duration must be greater than 0';
              }
              return null;
            },
            onChanged: (nextSecs) {
              setState(() {
                _durationSecs = nextSecs;
              });
              _notifyDirtyIfChanged();
            },
          ),
          SizedBox(height: sizes.spacing),
          AppTextFormField(
            key: const ValueKey('cardio-goal-name-input'),
            filled: true,
            isLoading: widget.isLoading,
            controller: _nameController,
            labelText: 'Goal Name (optional)',
          ),
          SizedBox(height: sizes.spacing),
          AppElevatedButton(
            key: const ValueKey('cardio-goal-submit-button'),
            isLoading: widget.isLoading,
            onPressed: _handleSubmit,
            label: widget.submitLabel,
            icon: widget.submitIcon ?? Icons.add,
          ),
        ],
      ),
    );
  }
}
