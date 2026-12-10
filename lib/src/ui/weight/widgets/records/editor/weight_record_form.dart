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

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../data/utils/enums.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../../core/utils/converters.dart';

class WeightRecordForm extends StatefulWidget {
  final Units units;

  final bool isLoading;
  final String submitLabel;
  final IconData? submitIcon;

  final DateTime initialDate;
  final int initialWeight;
  final int? initialBodyFatPercentage;

  final void Function({
    required int weight,
    int? bodyFat,
    required DateTime date,
  })
  onSubmit;

  const WeightRecordForm({
    super.key,
    required this.units,
    required this.isLoading,
    required this.submitLabel,
    this.submitIcon,
    required this.initialDate,
    required this.initialWeight,
    this.initialBodyFatPercentage,
    required this.onSubmit,
  });

  @override
  State<WeightRecordForm> createState() => _WeightRecordFormState();
}

class _WeightRecordFormState extends State<WeightRecordForm> {
  final _formKey = GlobalKey<FormState>();
  final _weightController = TextEditingController();
  final _bodyFatController = TextEditingController();
  final _dateController = TextEditingController();
  late final _FormData _data;

  @override
  void initState() {
    super.initState();
    final double weight = widget.units == Units.imperial
        ? Converters.gramsToLbs(widget.initialWeight)
        : Converters.gramsToKg(widget.initialWeight);
    final double? bodyFatPercentage = widget.initialBodyFatPercentage != null
        ? Converters.intPercentToDouble(widget.initialBodyFatPercentage!)
        : null;
    _data = _FormData(
      date: widget.initialDate,
      weight: weight,
      bodyFatPercentage: bodyFatPercentage,
    );
    _weightController.text = weight.toStringAsFixed(2);
    _bodyFatController.text = bodyFatPercentage?.toStringAsFixed(2) ?? '';
    _dateController.text = _formatDate(widget.units, widget.initialDate);
  }

  @override
  void dispose() {
    _weightController.dispose();
    _bodyFatController.dispose();
    _dateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final now = DateTime.now();
    final oneYearAgo = now.subtract(const Duration(days: 365));

    return Form(
      key: _formKey,
      child: Column(
        children: [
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
            controller: _bodyFatController,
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
                _bodyFatController.text = '';
                setState(() {
                  _data.bodyFatPercentage = null;
                });
                return;
              }

              final parsed = double.tryParse(value);
              if (parsed == null) {
                _bodyFatController.text =
                    _data.bodyFatPercentage?.toString() ?? '';
                return;
              }

              setState(() {
                _data.bodyFatPercentage = parsed;
              });
            },
            onSaved: (value) {
              if (value == null) {
                return;
              }
              if (value.isEmpty) {
                _bodyFatController.text = '';
                setState(() {
                  _data.bodyFatPercentage = null;
                });
                return;
              }

              final parsed = double.tryParse(value);
              if (parsed == null) {
                return;
              }

              setState(() {
                _data.bodyFatPercentage = parsed;
              });
            },
          ),
          SizedBox(height: sizes.inputSpacing),
          AppDatePickerField(
            controller: _dateController,
            labelText: 'Date',
            displayValue: _formatDate(widget.units, _data.date),
            initialDate: _data.date,
            firstDate: _data.date.isBefore(oneYearAgo)
                ? _data.date
                : oneYearAgo,
            lastDate: _data.date.isAfter(now) ? _data.date : now,
            prefixIcon: Icons.calendar_month,
            isLoading: widget.isLoading,
            filled: true,
            onDateSelected: (pickedDate) {
              setState(() {
                _data.date = pickedDate;
              });
              _dateController.text = _formatDate(widget.units, pickedDate);
            },
          ),
          SizedBox(height: sizes.inputSpacing),
          AppElevatedButton(
            isLoading: widget.isLoading,
            fullWidth: true,
            onPressed: () {
              if (_formKey.currentState!.validate()) {
                _formKey.currentState!.save();
                widget.onSubmit(
                  weight: widget.units == Units.imperial
                      ? Converters.lbsToGrams(_data.weight)
                      : Converters.kgToGrams(_data.weight),
                  bodyFat: _data.bodyFatPercentage == null
                      ? null
                      : Converters.doublePercentToInt(_data.bodyFatPercentage!),
                  date: _data.date,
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

  String _formatDate(Units unit, DateTime date) {
    switch (unit) {
      case Units.metric:
        return DateFormat('dd/MM/yyyy').format(date);
      case Units.imperial:
        return DateFormat('MM/dd/yyyy').format(date);
    }
  }
}

final class _FormData {
  DateTime date;
  double weight;
  double? bodyFatPercentage;

  _FormData({required this.date, required this.weight, this.bodyFatPercentage});
}
