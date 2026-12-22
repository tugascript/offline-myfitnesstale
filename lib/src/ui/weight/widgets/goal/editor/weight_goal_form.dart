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

import '../../../../../data/utils/enums.dart';
import '../../../../common/common.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../../core/utils/converters.dart';
import '../../../../core/utils/formatters.dart';

class WeightGoalForm extends StatefulWidget {
  final Units units;
  final bool isLoading;
  final String submitLabel;
  final IconData? submitIcon;

  final WeightGoalPhase initialPhase;
  final int? initialWeight;
  final int? initialFatPercentage;

  final ValueChanged<bool>? onDirtyChanged;

  final void Function({
    required int weight,
    required WeightGoalPhase phase,
    int? fatPercentage,
  })
  onSubmit;

  const WeightGoalForm({
    super.key,
    required this.units,
    required this.isLoading,
    required this.submitLabel,
    this.initialWeight,
    required this.initialPhase,
    required this.onSubmit,
    this.initialFatPercentage,
    this.submitIcon,
    this.onDirtyChanged,
  });

  @override
  State<WeightGoalForm> createState() => _WeightGoalFormState();
}

class _WeightGoalFormState extends State<WeightGoalForm> {
  final _formKey = GlobalKey<FormState>();
  final _weightController = TextEditingController();
  final _fatPercentageController = TextEditingController();
  late final _FormData _data;
  late final WeightGoalPhase _initialPhase;
  late final String _initialWeightText;
  late final String _initialFatPercentageText;
  bool _isDirty = false;

  void _notifyDirty() {
    final dirty =
        _data.phase != _initialPhase ||
        _weightController.text != _initialWeightText ||
        _fatPercentageController.text != _initialFatPercentageText;
    if (dirty != _isDirty) {
      _isDirty = dirty;
      widget.onDirtyChanged?.call(dirty);
    }
  }

  @override
  void initState() {
    super.initState();
    final initialWeight = widget.initialWeight;
    final double? weight = (initialWeight != null && initialWeight > 0)
        ? (widget.units == Units.imperial
              ? Converters.gramsToLbs(initialWeight)
              : Converters.gramsToKg(initialWeight))
        : null;
    final double? fatPercentage = widget.initialFatPercentage != null
        ? Converters.intPercentToDouble(widget.initialFatPercentage!)
        : null;
    _data = _FormData(
      weight: weight,
      phase: widget.initialPhase,
      fatPercentage: fatPercentage,
    );
    _weightController.text = weight?.toStringAsFixed(2) ?? '';
    _fatPercentageController.text = fatPercentage?.toStringAsFixed(2) ?? '';
    _initialPhase = widget.initialPhase;
    _initialWeightText = _weightController.text;
    _initialFatPercentageText = _fatPercentageController.text;
  }

  @override
  void dispose() {
    _weightController.dispose();
    _fatPercentageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final brightness = context.appTheme.brightness;

    return Form(
      key: _formKey,
      child: Column(
        children: [
          AppDropdown<WeightGoalPhase>(
            isLoading: widget.isLoading,
            value: _data.phase,
            emptyLabel: 'Phase',
            labelText: 'Phase',
            showEmptyValue: false,
            items: WeightGoalPhase.values,
            prefixIcon: Icon(
              WeightGoalPhasePresentation.fromPhase(
                _data.phase,
                brightness,
              ).icon,
              size: sizes.iconSm,
            ),
            labelBuilder: (p) => Converters.capitalizeString(p.name),
            onChanged: (phase) {
              if (widget.isLoading || phase == null) {
                return;
              }
              setState(() {
                _data.phase = phase;
              });
              _notifyDirty();
            },
            onSaved: (phase) {
              if (widget.isLoading || phase == null) {
                return;
              }
              _data.phase = phase;
            },
            filled: true,
          ),
          SizedBox(height: sizes.inputSpacing),
          AppTextFormField(
            filled: true,
            maxLines: 1,
            isLoading: widget.isLoading,
            controller: _weightController,
            labelText: 'Weight',
            hintText: 'Enter the weight',
            suffixText: widget.units == Units.imperial ? 'LBS' : 'KG',
            prefixIcon: Icon(Icons.monitor_weight, size: sizes.iconSm),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [Formatters.weightDecimalInputFormatter],
            validator: (value) {
              final trimmed = value?.trim() ?? '';
              if (trimmed.isEmpty) {
                return 'Please enter the weight';
              }

              final weight = double.tryParse(trimmed);
              if (weight == null) {
                return 'Please enter a valid weight';
              }

              switch (widget.units) {
                case Units.imperial:
                  if (weight < 44 || weight > 661) {
                    return 'Weight needs to be between 44 and 661 lbs';
                  }
                  break;
                case Units.metric:
                  if (weight < 20 || weight > 300) {
                    return 'Weight needs to be between 20 and 300 kg';
                  }
                  break;
              }

              return null;
            },
            onChanged: (_) => _notifyDirty(),
            onSaved: (value) {
              final trimmed = value?.trim() ?? '';
              _data.weight = trimmed.isEmpty ? null : double.tryParse(trimmed);
            },
          ),
          SizedBox(height: sizes.inputSpacing),
          AppTextFormField(
            filled: true,
            maxLines: 1,
            isLoading: widget.isLoading,
            controller: _fatPercentageController,
            labelText: 'Body Fat Percentage',
            hintText: 'Enter the body fat percentage',
            prefixIcon: Icon(Icons.water_drop_outlined, size: sizes.iconSm),
            suffixIcon: Icon(Icons.percent, size: sizes.iconSm),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [Formatters.weightDecimalInputFormatter],
            validator: (value) {
              final trimmed = value?.trim() ?? '';
              if (trimmed.isEmpty) {
                return null;
              }

              final bodyFatPercentage = double.tryParse(trimmed);
              if (bodyFatPercentage == null) {
                return 'Please enter a valid body fat percentage';
              }

              if (bodyFatPercentage < 3 || bodyFatPercentage > 50) {
                return 'Body fat percentage needs to be between 3 and 50';
              }

              return null;
            },
            onChanged: (_) => _notifyDirty(),
            onSaved: (value) {
              final trimmed = value?.trim() ?? '';
              _data.fatPercentage = trimmed.isEmpty
                  ? null
                  : double.tryParse(trimmed);
            },
          ),
          SizedBox(height: sizes.inputSpacing),
          AppElevatedButton(
            isLoading: widget.isLoading,
            fullWidth: true,
            onPressed: () {
              if (_formKey.currentState?.validate() ?? false) {
                _formKey.currentState?.save();
                final weight = _data.weight;
                if (weight == null) return;
                widget.onSubmit(
                  weight: widget.units == Units.imperial
                      ? Converters.lbsToGrams(weight)
                      : Converters.kgToGrams(weight),
                  phase: _data.phase,
                  fatPercentage: _data.fatPercentage != null
                      ? Converters.doublePercentToInt(_data.fatPercentage!)
                      : null,
                );
              }
            },
            label: widget.submitLabel,
            icon: widget.submitIcon ?? Icons.add,
          ),
        ],
      ),
    );
  }
}

final class _FormData {
  WeightGoalPhase phase;
  double? weight;
  double? fatPercentage;

  _FormData({required this.phase, this.weight, this.fatPercentage});
}
