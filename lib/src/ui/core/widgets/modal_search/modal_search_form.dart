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
import '../../sizes/data_display_sizes.dart';
import '../favourite_checkbox.dart';
import '../layout/app_dropdown.dart';
import '../layout/app_text_form_field.dart';

class ModalSearchForm extends StatefulWidget {
  final ThemeData theme;
  final DataDisplaySizesList sizes;

  final bool isLoading;
  final String initialName;
  final MuscleGroup? initialMuscleGroup;
  final bool initialIsFavorite;
  final bool showMuscleGroup;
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
    required this.theme,
    required this.sizes,
    required this.isLoading,
    required this.initialName,
    required this.initialMuscleGroup,
    required this.initialIsFavorite,
    this.showMuscleGroup = true,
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
  late final _FormData _data;

  @override
  void initState() {
    super.initState();
    _data = _FormData(
      name: widget.initialName,
      muscleGroup: widget.showMuscleGroup ? widget.initialMuscleGroup : null,
      isFavorite: widget.initialIsFavorite,
    );
    _nameController.text = _data.name;
  }

  @override
  void didUpdateWidget(covariant ModalSearchForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.showMuscleGroup && !widget.showMuscleGroup) {
      _data.muscleGroup = null;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final padding = widget.sizes.padding / 2;
    final spacing = widget.sizes.spacing / 2;

    return Form(
      key: _formKey,
      child: Column(
        children: [
          AppTextFormField(
            theme: widget.theme,
            isLoading: widget.isLoading,
            controller: _nameController,
            hintText: 'Search Workouts...',
            fontSize: widget.sizes.fontSize,
            maxLines: 1,
            keyboardType: TextInputType.text,
            textInputAction: TextInputAction.next,
            padding: padding,
            onChanged: (value) {
              setState(() {
                _data.name = value;
              });
              widget.onNameChanged?.call(value);
            },
            onSaved: (value) {
              if (value != null) {
                setState(() {
                  _data.name = value;
                });
              }
            },
            prefixIcon: Padding(
              padding: EdgeInsets.symmetric(horizontal: padding),
              child: Icon(Icons.search, size: widget.sizes.fontSize),
            ),
            suffixIcon: _data.name.isNotEmpty
                ? IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    icon: Icon(Icons.clear, size: widget.sizes.smallFontSize),
                    onPressed: () {
                      setState(() {
                        _data.name = '';
                      });
                      _nameController.clear();
                      widget.onNameChanged?.call('');
                    },
                  )
                : null,
          ),
          SizedBox(height: widget.sizes.spacing / 2),
          Row(
            children: [
              HeartCheckbox(
                value: _data.isFavorite,
                size: widget.sizes.fontSize * 2,
                onChanged: (value) {
                  setState(() {
                    _data.isFavorite = value;
                  });
                  widget.onIsFavoriteChanged?.call(value);
                },
              ),
              SizedBox(width: spacing),
              if (widget.showMuscleGroup)
                Expanded(
                  child: AppDropdown<MuscleGroup>(
                    theme: widget.theme,
                    isLoading: widget.isLoading,
                    value: _data.muscleGroup,
                    emptyLabel: 'All Muscle Groups',
                    items: MuscleGroup.values,
                    fontSize: widget.sizes.fontSize,
                    padding: padding / 5,
                    labelBuilder: (d) {
                      return EnumDisplayNames.getMuscleGroupDisplayName(d);
                    },
                    onChanged: (value) {
                      setState(() {
                        _data.muscleGroup = value;
                      });
                    },
                    onSaved: (value) {
                      setState(() {
                        _data.muscleGroup = value;
                      });
                    },
                  ),
                )
              else
                const Spacer(),
              SizedBox(width: spacing),
              _SmallSearchButton(
                widget: widget,
                formKey: _formKey,
                data: _data,
                padding: padding,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SmallSearchButton extends StatelessWidget {
  const _SmallSearchButton({
    required this.widget,
    required this._formKey,
    required this._data,
    required this.padding,
  });

  final ModalSearchForm widget;
  final GlobalKey<FormState> _formKey;
  final _FormData _data;
  final double padding;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(double.infinity),
      onTap: () {
        if (widget.isLoading) {
          return;
        }

        if (_formKey.currentState != null &&
            _formKey.currentState!.validate()) {
          _formKey.currentState!.save();
          widget.onSubmit(
            name: _data.name,
            muscleGroup: widget.showMuscleGroup ? _data.muscleGroup : null,
            isFavorite: _data.isFavorite,
          );
        }
      },
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: padding,
          vertical: padding / 2,
        ),
        child: widget.isLoading
            ? SizedBox(
                width: widget.sizes.fontSize * 2,
                height: widget.sizes.fontSize * 2,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    widget.theme.primaryColor,
                  ),
                ),
              )
            : Icon(
                Icons.search,
                size: widget.sizes.fontSize * 2,
                color: widget.theme.primaryColor,
              ),
      ),
    );
  }
}

class _FormData {
  String name;
  MuscleGroup? muscleGroup;
  bool isFavorite;

  _FormData({
    required this.name,
    required this.muscleGroup,
    required this.isFavorite,
  });
}
