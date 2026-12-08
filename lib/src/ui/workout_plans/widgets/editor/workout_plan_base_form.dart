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
import '../../../core/sizes/data_display_sizes.dart';
import '../../../core/widgets/layout/app_dropdown.dart';
import '../../../core/widgets/layout/app_elevated_button.dart';
import '../../../core/widgets/layout/app_text_form_field.dart';

class WorkoutPlanBaseForm extends StatefulWidget {
  final DataDisplaySizesList sizes;
  final bool isLoading;
  final String submitLabel;

  final String initialName;
  final bool initialIsFavorite;
  final Difficulty initialDifficulty;
  final WorkoutPlanScheduleType initialScheduleType;
  final bool canChangeScheduleType;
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
    required this.sizes,
    required this.isLoading,
    required this.submitLabel,
    required this.initialName,
    required this.initialIsFavorite,
    required this.initialDifficulty,
    this.initialScheduleType = WorkoutPlanScheduleType.fixed,
    this.canChangeScheduleType = true,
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

  void _submit() {
    if (_formKey.currentState!.validate()) {
      _formKey.currentState!.save();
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
                  labelText: "Name",
                  hintText: "Enter the name of the workout plan",
                  fontSize: widget.sizes.subtitleFontSize,
                  padding: widget.sizes.padding,
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return "Please enter the name of the workout plan";
                    }
                    return null;
                  },
                  onChanged: (value) {
                    setState(() {
                      _data.name = value;
                    });
                  },
                  onSaved: (value) {
                    if (value != null) {
                      _data.name = value;
                    }
                  },
                ),
              ),
              IconButton(
                icon: Icon(
                  _data.isFavorite ? Icons.favorite : Icons.favorite_border,
                  color: Theme.of(context).colorScheme.secondary,
                ),
                onPressed: () {
                  setState(() {
                    _data.isFavorite = !_data.isFavorite;
                  });
                },
                tooltip: _data.isFavorite
                    ? 'Remove from favorites'
                    : 'Add to favorites',
              ),
            ],
          ),
          SizedBox(height: widget.sizes.spacing),
          AppTextFormField(
            filled: true,
            isLoading: widget.isLoading,
            controller: _descriptionController,
            labelText: "Description",
            hintText: "Enter workout plan description",
            maxLines: 4,
            fontSize: widget.sizes.subtitleFontSize,
            padding: widget.sizes.padding,
            onChanged: (value) {
              setState(() {
                _data.description = value;
              });
            },
            onSaved: (value) {
              if (value != null) {
                _data.description = value;
              }
            },
          ),
          SizedBox(height: widget.sizes.spacing),
          AppDropdown<Difficulty>(
            isLoading: widget.isLoading,
            value: _data.difficulty,
            filled: true,
            labelText: 'Difficulty',
            emptyLabel: 'Difficulty',
            showEmptyValue: false,
            items: Difficulty.values,
            fontSize: widget.sizes.subtitleFontSize,
            padding: widget.sizes.padding,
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
          SizedBox(height: widget.sizes.spacing),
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
            fontSize: widget.sizes.subtitleFontSize,
            padding: widget.sizes.padding,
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
          SizedBox(height: widget.sizes.halfSpacing),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              _scheduleTypeHelperText,
              style: TextStyle(
                fontSize: widget.sizes.smallFontSize,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          SizedBox(height: widget.sizes.spacing),
          SizedBox(
            width: double.infinity,
            child: AppElevatedButton(
              isLoading: widget.isLoading,
              sizes: widget.sizes,
              onPressed: _submit,
              label: widget.submitLabel,
              icon: Icons.save,
            ),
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
