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

class WeightGoalForm extends StatefulWidget {
  final Units units;
  final bool isLoading;
  final String submitLabel;
  final IconData? submitIcon;

  final WeightGoalPhase initialPhase;
  final int initialWeight;
  final int? initialFatPercentage;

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
    required this.initialWeight,
    required this.initialPhase,
    required this.onSubmit,
    this.initialFatPercentage,
    this.submitIcon,
  });

  @override
  State<WeightGoalForm> createState() => _WeightGoalFormState();
}

class _WeightGoalFormState extends State<WeightGoalForm> {
  final _formKey = GlobalKey<FormState>();
  final _weightController = TextEditingController();
  final _fatPercentageController = TextEditingController();
  late final _FormData _data;

  @override
  void initState() {
    super.initState();
    final double weight = widget.units == Units.imperial
        ? Converters.gramsToLbs(widget.initialWeight)
        : Converters.gramsToKg(widget.initialWeight);
    final double? fatPercentage = widget.initialFatPercentage != null
        ? Converters.intPercentToDouble(widget.initialFatPercentage!)
        : null;
    _data = _FormData(
      weight: weight,
      phase: widget.initialPhase,
      fatPercentage: fatPercentage,
    );
    _weightController.text = weight.toStringAsFixed(2);
    _fatPercentageController.text = fatPercentage?.toStringAsFixed(2) ?? '';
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
            },
            onSaved: (phase) {
              if (widget.isLoading || phase == null) {
                return;
              }
              setState(() {
                _data.phase = phase;
              });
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
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Please enter the weight';
              }

              final weight = double.tryParse(value);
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
            onChanged: (value) {
              if (value.isEmpty) {
                _weightController.text = '';
                setState(() {
                  _data.weight = 0;
                });
                return;
              }

              final parsed = double.tryParse(value);
              if (parsed == null) {
                _weightController.text = _data.weight.toString();
                return;
              }

              setState(() {
                _data.weight = parsed;
              });
            },
            onSaved: (value) {
              if (value == null) {
                return;
              }
              if (value.isEmpty) {
                _weightController.text = '';
                setState(() {
                  _data.weight = 0;
                });
                return;
              }

              final parsed = double.tryParse(value);
              if (parsed == null) {
                _weightController.text = _data.weight.toString();
                return;
              }

              setState(() {
                _data.weight = parsed;
              });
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
            validator: (value) {
              if (value == null || value.isEmpty) {
                return null;
              }

              final bodyFatPercentage = double.tryParse(value);
              if (bodyFatPercentage == null) {
                return 'Please enter a valid body fat percentage';
              }

              if (bodyFatPercentage < 3 || bodyFatPercentage > 50) {
                return 'Body fat percentage needs to be between 3 and 50';
              }

              return null;
            },
            onChanged: (value) {
              if (value.isEmpty) {
                _fatPercentageController.text = '';
                setState(() {
                  _data.fatPercentage = null;
                });
                return;
              }

              final parsed = double.tryParse(value);
              if (parsed == null) {
                _fatPercentageController.text =
                    _data.fatPercentage?.toString() ?? '';
                return;
              }

              setState(() {
                _data.fatPercentage = parsed;
              });
            },
            onSaved: (value) {
              if (value == null) {
                return;
              }
              if (value.isEmpty) {
                _fatPercentageController.text = '';
                setState(() {
                  _data.fatPercentage = null;
                });
                return;
              }

              final parsed = double.tryParse(value);
              if (parsed == null) {
                return;
              }

              setState(() {
                _data.fatPercentage = parsed;
              });
            },
          ),
          SizedBox(height: sizes.inputSpacing),
          AppElevatedButton(
            isLoading: widget.isLoading,
            fullWidth: true,
            onPressed: () {
              if (_formKey.currentState?.validate() ?? false) {
                _formKey.currentState?.save();
                widget.onSubmit(
                  weight: widget.units == Units.imperial
                      ? Converters.lbsToGrams(_data.weight)
                      : Converters.kgToGrams(_data.weight),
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
  double weight;
  double? fatPercentage;

  _FormData({required this.phase, required this.weight, this.fatPercentage});
}
