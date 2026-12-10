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

import '../../../../data/repositories/profile/dtos/profile_dto.dart';
import '../../../../data/repositories/profile/dtos/system_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../core/design_system/design_system.dart';
import 'height_input.dart';

class ProfileEditForm extends StatefulWidget {
  final ProfileDto profile;
  final SystemDto system;
  final bool isLoading;
  final VoidCallback onCancel;
  final void Function({
    required String name,
    required int height,
    required Gender gender,
    required DateTime birthdate,
  })
  onSave;

  const ProfileEditForm({
    super.key,
    required this.profile,
    required this.system,
    required this.isLoading,
    required this.onCancel,
    required this.onSave,
  });

  @override
  State<ProfileEditForm> createState() => _ProfileEditFormState();
}

class _ProfileEditFormState extends State<ProfileEditForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _birthdateController;
  late int _height;
  late Gender _selectedGender;
  late DateTime _birthdate;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.profile.name);
    _height = widget.profile.height;
    _selectedGender = widget.profile.gender;
    _birthdate = widget.profile.birthdate;
    _birthdateController = TextEditingController(
      text: "${_birthdate.day}/${_birthdate.month}/${_birthdate.year}",
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _birthdateController.dispose();
    super.dispose();
  }

  void _save() {
    if (_formKey.currentState!.validate()) {
      widget.onSave(
        name: _nameController.text,
        height: _height,
        gender: _selectedGender,
        birthdate: _birthdate,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppTextFormField(
            controller: _nameController,
            isLoading: widget.isLoading,
            labelText: "Name",
            prefixIcon: Icon(Icons.person_outline, size: sizes.bodyIconSize),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return "Please enter your name";
              }
              return null;
            },
          ),
          SizedBox(height: sizes.spacing),
          HeightInput(
            isLoading: widget.isLoading,
            initialHeight: widget.profile.height,
            isMetric: widget.system.units == Units.metric,
            onChanged: (int cm) {
              setState(() {
                _height = cm;
              });
            },
            onSaved: (int cm) {
              setState(() {
                _height = cm;
              });
            },
          ),
          SizedBox(height: sizes.spacing),
          AppDropdown<Gender>(
            isLoading: widget.isLoading,
            value: _selectedGender,
            labelText: "Gender",
            showEmptyValue: false,
            prefixIcon: Icon(Icons.people_outline, size: sizes.bodyIconSize),
            items: Gender.values,
            labelBuilder: (gender) => gender.name,
            onChanged: (value) {
              if (value != null) {
                setState(() {
                  _selectedGender = value;
                });
              }
            },
          ),
          SizedBox(height: sizes.spacing),
          AppDatePickerField(
            controller: _birthdateController,
            labelText: "Birthdate",
            displayValue: _birthdateController.text,
            prefixIcon: Icons.cake_outlined,
            isLoading: widget.isLoading,
            initialDate: _birthdate,
            firstDate: DateTime.now().subtract(
              Duration(days: (365.25 * 125).floor()),
            ),
            lastDate: DateTime.now().subtract(
              Duration(days: (365.25 * 16).floor()),
            ),
            onDateSelected: (picked) {
              if (picked != _birthdate) {
                setState(() {
                  _birthdate = picked;
                  _birthdateController.text =
                      "${picked.day}/${picked.month}/${picked.year}";
                });
              }
            },
          ),
          SizedBox(height: sizes.spacing * 1.5),
          LayoutBuilder(
            builder: (context, constraints) {
              final cancel = AppOutlinedButton(
                onPressed: widget.onCancel,
                isLoading: widget.isLoading,
                label: "Cancel",
                icon: Icons.close,
              );
              final save = AppElevatedButton(
                onPressed: _save,
                isLoading: widget.isLoading,
                label: "Save",
                icon: Icons.save,
              );
              if (constraints.maxWidth < 360) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    cancel,
                    SizedBox(height: sizes.halfSpacing),
                    save,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: cancel),
                  SizedBox(width: sizes.spacing),
                  Expanded(child: save),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
