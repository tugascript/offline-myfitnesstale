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

import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/workout_plans/utils/workout_plan_schedule_utils.dart';
import '../../../../data/utils/display_names.dart';
import '../../../../data/utils/enums.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';

class WorkoutPlanBaseForm extends StatefulWidget {
  final bool isLoading;
  final String submitLabel;

  final String initialName;
  final bool initialIsFavorite;
  final Difficulty initialDifficulty;
  final WorkoutPlanScheduleType initialScheduleType;
  final bool canChangeScheduleType;
  final bool initialAdvanced;
  final bool canChangeEditorMode;
  final bool showEditorMode;
  final ValueChanged<bool>? onAdvancedSubmitted;
  final String? initialDescription;

  final void Function({
    required String name,
    required bool isFavorite,
    required Difficulty difficulty,
    required WorkoutPlanScheduleType scheduleType,
    String? description,
  })
  onSubmit;

  const WorkoutPlanBaseForm({
    super.key,
    required this.isLoading,
    required this.submitLabel,
    required this.initialName,
    required this.initialIsFavorite,
    required this.initialDifficulty,
    this.initialScheduleType = WorkoutPlanScheduleType.fixed,
    this.canChangeScheduleType = true,
    this.initialAdvanced = false,
    this.canChangeEditorMode = true,
    this.showEditorMode = false,
    this.onAdvancedSubmitted,
    this.initialDescription,
    required this.onSubmit,
  });

  @override
  State<WorkoutPlanBaseForm> createState() => _WorkoutPlanBaseFormState();
}

class _WorkoutPlanBaseFormState extends State<WorkoutPlanBaseForm> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  late final _FormData _data;
  late bool _advanced;

  @override
  void initState() {
    super.initState();
    _data = _FormData(
      name: widget.initialName,
      isFavorite: widget.initialIsFavorite,
      difficulty: widget.initialDifficulty,
      scheduleType: widget.initialScheduleType,
      description: widget.initialDescription,
    );
    _advanced = widget.initialAdvanced || !widget.canChangeEditorMode;
    _nameController.text = widget.initialName;
    _descriptionController.text = widget.initialDescription ?? '';
  }

  @override
  void didUpdateWidget(covariant WorkoutPlanBaseForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialScheduleType != oldWidget.initialScheduleType ||
        (!widget.canChangeScheduleType && oldWidget.canChangeScheduleType)) {
      _data.scheduleType = widget.initialScheduleType;
    }
    if (widget.initialAdvanced != oldWidget.initialAdvanced ||
        (!widget.canChangeEditorMode && oldWidget.canChangeEditorMode)) {
      _advanced = widget.initialAdvanced || !widget.canChangeEditorMode;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  String get _scheduleTypeHelperText {
    if (!widget.canChangeScheduleType) {
      return 'Schedule type is locked once weeks have been added.';
    }
    if (_data.scheduleType.isMoving) {
      return 'Cycle days repeat continuously across weeks (up to ${WorkoutPlanScheduleUtils.maxMovingCycleDays} days per block).';
    }
    return 'Workouts stay on the same days each week (up to ${WorkoutPlanScheduleUtils.maxFixedDaysPerWeek} days per week).';
  }

  String get _editorModeHelperText {
    if (_data.scheduleType.isMoving) {
      return 'Advanced mode is required for moving-day cycles.';
    }
    if (!widget.canChangeEditorMode) {
      return 'Advanced mode is required by the current schedule (multiple workouts per day or per-workout optionality).';
    }
    if (_advanced) {
      return 'Up to 3 workouts per day with per-workout optionality in a full-page editor.';
    }
    return '1 workout per day in a compact bottom sheet.';
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      _formKey.currentState!.save();
      final effectiveAdvanced =
          _advanced ||
          !widget.canChangeEditorMode ||
          _data.scheduleType.isMoving;
      widget.onAdvancedSubmitted?.call(effectiveAdvanced);
      widget.onSubmit(
        name: _data.name,
        isFavorite: _data.isFavorite,
        difficulty: _data.difficulty,
        scheduleType: _data.scheduleType,
        description: _data.description,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final modeLocked =
        !widget.canChangeEditorMode || _data.scheduleType.isMoving;
    final effectiveAdvanced = _advanced || modeLocked;

    return Form(
      key: _formKey,
      child: Column(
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
                  labelText: 'Name',
                  hintText: 'Enter the name of the workout plan',
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter the name of the workout plan';
                    }
                    return null;
                  },
                  onSaved: (value) {
                    if (value != null) {
                      _data.name = value.trim();
                    }
                  },
                ),
              ),
              FavoriteIconButton(
                isFavorite: _data.isFavorite,
                isLoading: widget.isLoading,
                onFavoriteToggle: () {
                  setState(() {
                    _data.isFavorite = !_data.isFavorite;
                  });
                },
              ),
            ],
          ),
          SizedBox(height: sizes.spacing),
          AppTextFormField(
            filled: true,
            isLoading: widget.isLoading,
            controller: _descriptionController,
            labelText: 'Description',
            hintText: 'Enter workout plan description',
            maxLines: 4,
            onSaved: (value) {
              if (value != null) {
                _data.description = value;
              }
            },
          ),
          SizedBox(height: sizes.spacing),
          AppDropdown<Difficulty>(
            isLoading: widget.isLoading,
            value: _data.difficulty,
            filled: true,
            labelText: 'Difficulty',
            emptyLabel: 'Difficulty',
            showEmptyValue: false,
            items: Difficulty.values,
            labelBuilder: EnumDisplayNames.getDifficultyDisplayName,
            onChanged: (value) {
              if (value != null) {
                setState(() {
                  _data.difficulty = value;
                });
              }
            },
            onSaved: (value) {
              if (value != null) {
                _data.difficulty = value;
              }
            },
          ),
          SizedBox(height: sizes.spacing),
          AppDropdown<WorkoutPlanScheduleType>(
            key: ValueKey((
              widget.canChangeScheduleType,
              widget.initialScheduleType,
            )),
            isLoading: widget.isLoading,
            enabled: widget.canChangeScheduleType,
            value: _data.scheduleType,
            filled: true,
            labelText: 'Schedule Type',
            emptyLabel: 'Schedule Type',
            showEmptyValue: false,
            items: WorkoutPlanScheduleType.values,
            labelBuilder:
                EnumDisplayNames.getWorkoutPlanScheduleTypeDisplayName,
            onChanged: (value) {
              if (value != null) {
                setState(() {
                  _data.scheduleType = value;
                });
              }
            },
            onSaved: (value) {
              if (widget.canChangeScheduleType && value != null) {
                _data.scheduleType = value;
              }
            },
          ),
          SizedBox(height: sizes.halfSpacing),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              _scheduleTypeHelperText,
              style: TextStyle(
                fontSize: sizes.smallFontSize,
                color: colors.textSubtle,
              ),
            ),
          ),
          if (widget.showEditorMode) ...[
            SizedBox(height: sizes.spacing),
            AppDropdown<bool>(
              key: const ValueKey('workout-plan-form-editor-mode'),
              isLoading: widget.isLoading,
              enabled: !modeLocked,
              value: effectiveAdvanced,
              filled: true,
              labelText: 'Editor Mode',
              emptyLabel: 'Editor Mode',
              showEmptyValue: false,
              items: const [false, true],
              labelBuilder: (isAdvanced) => isAdvanced ? 'Advanced' : 'Basic',
              onChanged: (value) {
                if (value != null && !modeLocked) {
                  setState(() => _advanced = value);
                }
              },
            ),
            SizedBox(height: sizes.halfSpacing),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _editorModeHelperText,
                style: TextStyle(
                  fontSize: sizes.smallFontSize,
                  color: modeLocked
                      ? colors.primaryEmphasis
                      : colors.textSubtle,
                ),
              ),
            ),
          ],
          SizedBox(height: sizes.spacing),
          AppElevatedButton(
            isLoading: widget.isLoading,
            fullWidth: true,
            onPressed: _submit,
            label: widget.submitLabel,
            icon: Icons.save,
          ),
        ],
      ),
    );
  }
}

final class _FormData {
  String name;
  bool isFavorite;
  Difficulty difficulty;
  WorkoutPlanScheduleType scheduleType;
  String? description;

  _FormData({
    required this.name,
    required this.isFavorite,
    required this.difficulty,
    required this.scheduleType,
    this.description,
  });
}
