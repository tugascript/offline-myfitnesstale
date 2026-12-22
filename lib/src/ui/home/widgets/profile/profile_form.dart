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

import '../../../../data/utils/enums.dart';
import '../../../core/design_system/design_system.dart';
import './height_input.dart';

final class _FormData {
  String name;
  int height;
  Gender gender;

  _FormData({required this.name, required this.height, required this.gender});
}

final class ProfileForm extends StatefulWidget {
  final String initialName;
  final int initialHeight;
  final Gender initialGender;
  final Units units;
  final void Function({
    required String name,
    required int height,
    required Gender gender,
  })
  onSubmit;
  final void Function(Units unit) onUnitsChanged;
  final String submitButtonLabel;
  final bool isLoading;

  const ProfileForm({
    super.key,
    required this.initialName,
    required this.initialHeight,
    required this.initialGender,
    required this.units,
    required this.onUnitsChanged,
    required this.onSubmit,
    required this.submitButtonLabel,
    required this.isLoading,
  });

  @override
  State<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<ProfileForm> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  late final _FormData _data;

  @override
  void initState() {
    super.initState();
    _data = _FormData(
      name: widget.initialName,
      height: widget.initialHeight,
      gender: widget.initialGender,
    );
    _nameController.text = _data.name;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppFormSection(
            title: 'Profile',
            icon: Icons.person_outline,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppTextFormField(
                  filled: true,
                  controller: _nameController,
                  labelText: 'Name',
                  isLoading: widget.isLoading,
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter a name';
                    }
                    return null;
                  },
                  onChanged: (value) {
                    _data.name = value;
                  },
                  onSaved: (value) {
                    if (value != null) {
                      _data.name = value;
                    }
                  },
                ),
                SizedBox(height: sizes.spacing),
                AppDropdown<Gender>(
                  filled: true,
                  value: _data.gender,
                  labelText: 'Gender',
                  showEmptyValue: false,
                  isLoading: widget.isLoading,
                  items: Gender.values,
                  labelBuilder: (gender) => gender.value,
                  onChanged: (Gender? newValue) {
                    if (widget.isLoading) return;

                    if (newValue != null) {
                      setState(() {
                        _data.gender = newValue;
                      });
                    }
                  },
                ),
                SizedBox(height: sizes.spacing),
                AppSwitchTile(
                  title: 'Use Metric Units',
                  value: widget.units == Units.metric,
                  enabled: !widget.isLoading,
                  onChanged: (bool value) {
                    if (widget.isLoading) return;

                    widget.onUnitsChanged(
                      value ? Units.metric : Units.imperial,
                    );
                  },
                ),
                SizedBox(height: sizes.spacing),
                HeightInput(
                  isLoading: widget.isLoading,
                  initialHeight: _data.height,
                  isMetric: widget.units == Units.metric,
                  onChanged: (int cm) {
                    if (widget.isLoading) return;

                    _data.height = cm;
                  },
                  onSaved: (int cm) {
                    _data.height = cm;
                  },
                ),
              ],
            ),
          ),
          SizedBox(height: sizes.betweenSpacing),
          AppElevatedButton(
            isLoading: widget.isLoading,
            label: widget.submitButtonLabel,
            onPressed: () {
              if (widget.isLoading) return;

              if (_formKey.currentState == null) return;

              if (_formKey.currentState!.validate()) {
                _formKey.currentState!.save();
                widget.onSubmit(
                  name: _data.name,
                  height: _data.height,
                  gender: _data.gender,
                );
              }
            },
          ),
        ],
      ),
    );
  }
}
