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

import '../../../../data/utils/display_names.dart';
import '../../../../data/utils/enums.dart';
import '../../../core/design_system/design_system.dart';

class WorkoutBaseForm extends StatefulWidget {
  final bool isLoading;
  final bool isEditing;
  final String submitLabel;

  final String initialName;
  final bool initialIsFavorite;
  final Difficulty initialDifficulty;
  final EditorType initialEditorType;
  final String? initialDescription;

  final void Function({
    required String name,
    required bool isFavorite,
    required Difficulty difficulty,
    required EditorType editorType,
    String? description,
  })
  onSubmit;

  const WorkoutBaseForm({
    super.key,
    required this.isLoading,
    this.isEditing = false,
    required this.submitLabel,
    required this.initialName,
    required this.initialIsFavorite,
    required this.initialDifficulty,
    required this.initialEditorType,
    required this.onSubmit,
    this.initialDescription,
  });

  @override
  State<WorkoutBaseForm> createState() => _WorkoutBaseFormState();
}

class _WorkoutBaseFormState extends State<WorkoutBaseForm> {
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
      editorType: widget.initialEditorType,
      description: widget.initialDescription,
    );
    _nameController.text = widget.initialName;
    _descriptionController.text = widget.initialDescription ?? '';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      _formKey.currentState!.save();
      widget.onSubmit(
        name: _data.name,
        isFavorite: _data.isFavorite,
        difficulty: _data.difficulty,
        editorType: _data.editorType,
        description: _data.description,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final sizes = context.appSizes;

    final bool isEditorTypeLocked =
        widget.isEditing && widget.initialEditorType != EditorType.basic;
    final List<EditorType> editorTypeItems = !widget.isEditing
        ? EditorType.values
        : widget.initialEditorType == EditorType.basic
        ? const [EditorType.basic, EditorType.advanced]
        : [widget.initialEditorType];
    final String lockedEditorMessage =
        widget.initialEditorType == EditorType.cardio
        ? 'Cardio workouts cannot be switched to strength editors.'
        : 'This workout already uses Advanced Editor and cannot be changed.';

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
                  hintText: "Enter the name of the workout",
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return "Please enter the name of the workout";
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
                      setState(() {
                        _data.name = value;
                      });
                    }
                  },
                ),
              ),
              AppIconButton(
                icon: _data.isFavorite ? Icons.favorite : Icons.favorite_border,
                color: theme.colorScheme.secondary,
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
          SizedBox(height: sizes.spacing),
          AppTextFormField(
            filled: true,
            isLoading: widget.isLoading,
            controller: _descriptionController,
            labelText: "Description",
            hintText: "Enter workout description",
            maxLines: 4,
            onChanged: (value) {
              setState(() {
                _data.description = value;
              });
            },
            onSaved: (value) {
              if (value != null) {
                setState(() {
                  _data.description = value;
                });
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
                setState(() {
                  _data.difficulty = value;
                });
              }
            },
          ),
          SizedBox(height: sizes.spacing),
          AppDropdown<EditorType>(
            key: const ValueKey('workout-form-editor-type'),
            isLoading: widget.isLoading,
            enabled: !isEditorTypeLocked,
            value: _data.editorType,
            filled: true,
            labelText: 'Editor Type',
            emptyLabel: 'Editor Type',
            showEmptyValue: false,
            items: editorTypeItems,
            labelBuilder: EnumDisplayNames.getEditorTypeDisplayName,
            onChanged: (value) {
              if (value == null || isEditorTypeLocked) return;
              setState(() {
                _data.editorType = value;
              });
            },
            onSaved: (value) {
              if (value == null || isEditorTypeLocked) return;
              setState(() {
                _data.editorType = value;
              });
            },
          ),
          if (isEditorTypeLocked) ...[
            SizedBox(height: sizes.halfSpacing),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                lockedEditorMessage,
                style: TextStyle(
                  fontSize: sizes.smallFontSize,
                  color: theme.colorScheme.secondary,
                ),
              ),
            ),
          ],
          SizedBox(height: sizes.betweenSpacing),
          AppElevatedButton(
            isLoading: widget.isLoading,
            onPressed: _submit,
            label: widget.submitLabel,
            icon: Icons.save,
            fullWidth: true,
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
  EditorType editorType;
  String? description;

  _FormData({
    required this.name,
    required this.isFavorite,
    required this.difficulty,
    required this.editorType,
    this.description,
  });
}
