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

import '../../../data/utils/display_names.dart';
import '../../../data/utils/enums.dart';
import '../../core/design_system/design_system.dart';
import '../controls/favorite_checkbox.dart';

class ModalSearchForm extends StatefulWidget {
  final bool isLoading;
  final String initialName;
  final MuscleGroup? initialMuscleGroup;
  final bool initialIsFavorite;
  final bool showMuscleGroup;
  final Widget? extraFilter;
  final String hintText;
  final ValueChanged<String>? onNameChanged;
  final ValueChanged<bool>? onIsFavoriteChanged;
  final void Function({
    required String name,
    required MuscleGroup? muscleGroup,
    required bool isFavorite,
  })
  onSubmit;

  const ModalSearchForm({
    super.key,
    required this.isLoading,
    required this.initialName,
    required this.initialMuscleGroup,
    required this.initialIsFavorite,
    this.showMuscleGroup = true,
    this.extraFilter,
    this.hintText = 'Search...',
    this.onNameChanged,
    this.onIsFavoriteChanged,
    required this.onSubmit,
  });

  @override
  State<ModalSearchForm> createState() => _ModalSearchFormState();
}

class _ModalSearchFormState extends State<ModalSearchForm> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  late String _name;
  MuscleGroup? _muscleGroup;
  late bool _isFavorite;

  @override
  void initState() {
    super.initState();
    _name = widget.initialName;
    _muscleGroup = widget.showMuscleGroup ? widget.initialMuscleGroup : null;
    _isFavorite = widget.initialIsFavorite;
    _nameController.text = _name;
  }

  @override
  void didUpdateWidget(covariant ModalSearchForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.showMuscleGroup && !widget.showMuscleGroup) {
      _muscleGroup = null;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _submit() {
    if (widget.isLoading) return;
    if (_formKey.currentState != null && _formKey.currentState!.validate()) {
      _formKey.currentState!.save();
      widget.onSubmit(
        name: _name,
        muscleGroup: widget.showMuscleGroup ? _muscleGroup : null,
        isFavorite: _isFavorite,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return Form(
      key: _formKey,
      child: Column(
        children: [
          AppTextFormField(
            isLoading: widget.isLoading,
            controller: _nameController,
            hintText: widget.hintText,
            maxLines: 1,
            keyboardType: TextInputType.text,
            textInputAction: TextInputAction.search,
            showClearButton: _name.isNotEmpty,
            onClear: () {
              setState(() => _name = '');
              _nameController.clear();
              widget.onNameChanged?.call('');
            },
            onChanged: (value) {
              final wasEmpty = _name.isEmpty;
              _name = value;
              if (wasEmpty != value.isEmpty) {
                setState(() {});
              }
              widget.onNameChanged?.call(value);
            },
            onSaved: (value) {
              if (value != null) _name = value;
            },
            onFieldSubmitted: (_) => _submit(),
            prefixIcon: Icon(Icons.search, size: sizes.bodyIconSize),
          ),
          SizedBox(height: sizes.halfSpacing),
          Row(
            children: [
              FavoriteCheckbox(
                value: _isFavorite,
                onChanged: (value) {
                  setState(() => _isFavorite = value);
                  widget.onIsFavoriteChanged?.call(value);
                },
              ),
              SizedBox(width: sizes.halfSpacing),
              if (widget.showMuscleGroup)
                Expanded(
                  child: AppDropdown<MuscleGroup>(
                    isLoading: widget.isLoading,
                    value: _muscleGroup,
                    emptyLabel: 'All Muscle Groups',
                    items: MuscleGroup.values,
                    labelBuilder: EnumDisplayNames.getMuscleGroupDisplayName,
                    onChanged: (value) => setState(() => _muscleGroup = value),
                    onSaved: (value) => _muscleGroup = value,
                  ),
                )
              else if (widget.extraFilter != null)
                Expanded(child: widget.extraFilter!)
              else
                const Spacer(),
              SizedBox(width: sizes.halfSpacing),
              AppSearchButton(
                isLoading: widget.isLoading,
                compact: true,
                onPressed: _submit,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
