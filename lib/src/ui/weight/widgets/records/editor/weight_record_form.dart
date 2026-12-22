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
import '../../../../core/design_system/design_system.dart';
import '../../../../core/utils/converters.dart';
import '../../../../core/utils/formatters.dart';

class WeightRecordForm extends StatefulWidget {
  final Units units;

  final bool isLoading;
  final String submitLabel;
  final IconData? submitIcon;

  final DateTime initialDate;
  final int? initialWeight;
  final int? initialBodyFatPercentage;

  final ValueChanged<bool>? onDirtyChanged;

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
    this.initialWeight,
    this.initialBodyFatPercentage,
    this.onDirtyChanged,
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
  late String _initialWeightText;
  late final String _initialBodyFatText;
  late final DateTime _initialDate;
  bool _hasUserEditedWeight = false;
  bool _isDirty = false;

  bool _isSameDay(DateTime a, DateTime b) {
    final al = a.toLocal();
    final bl = b.toLocal();
    return al.year == bl.year && al.month == bl.month && al.day == bl.day;
  }

  void _notifyDirty() {
    final dirty =
        _weightController.text != _initialWeightText ||
        _bodyFatController.text != _initialBodyFatText ||
        !_isSameDay(_data.date, _initialDate);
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
    final double? bodyFatPercentage = widget.initialBodyFatPercentage != null
        ? Converters.intPercentToDouble(widget.initialBodyFatPercentage!)
        : null;
    _data = _FormData(
      date: widget.initialDate,
      weight: weight,
      bodyFatPercentage: bodyFatPercentage,
    );
    _weightController.text = weight?.toStringAsFixed(2) ?? '';
    _bodyFatController.text = bodyFatPercentage?.toStringAsFixed(2) ?? '';
    _initialWeightText = _weightController.text;
    _initialBodyFatText = _bodyFatController.text;
    _initialDate = widget.initialDate;
    _dateController.text = Formatters.formatDate(
      widget.units,
      widget.initialDate.toLocal(),
    );
  }

  @override
  void didUpdateWidget(covariant WeightRecordForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_hasUserEditedWeight &&
        (oldWidget.initialWeight != widget.initialWeight ||
            oldWidget.units != widget.units)) {
      final initialWeight = widget.initialWeight;
      if (initialWeight != null && initialWeight > 0) {
        final double weight = widget.units == Units.imperial
            ? Converters.gramsToLbs(initialWeight)
            : Converters.gramsToKg(initialWeight);
        _data.weight = weight;
        _weightController.text = weight.toStringAsFixed(2);
        _initialWeightText = _weightController.text;
      }
    }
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
            onChanged: (_) {
              _hasUserEditedWeight = true;
              _notifyDirty();
            },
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
            controller: _bodyFatController,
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
              _data.bodyFatPercentage = trimmed.isEmpty
                  ? null
                  : double.tryParse(trimmed);
            },
          ),
          SizedBox(height: sizes.inputSpacing),
          AppDatePickerField(
            controller: _dateController,
            labelText: 'Date',
            displayValue: Formatters.formatDate(
              widget.units,
              _data.date.toLocal(),
            ),
            initialDate: _data.date.toLocal(),
            firstDate: _data.date.isBefore(oneYearAgo)
                ? _data.date.toLocal()
                : oneYearAgo,
            lastDate: _data.date.isAfter(now) ? _data.date.toLocal() : now,
            prefixIcon: Icons.calendar_month,
            isLoading: widget.isLoading,
            filled: true,
            onDateSelected: (pickedDate) {
              final nextDate = _isSameDay(pickedDate, _initialDate)
                  ? _initialDate
                  : pickedDate;
              setState(() {
                _data.date = nextDate;
              });
              _dateController.text = Formatters.formatDate(
                widget.units,
                nextDate.toLocal(),
              );
              _notifyDirty();
            },
          ),
          SizedBox(height: sizes.inputSpacing),
          AppElevatedButton(
            isLoading: widget.isLoading,
            fullWidth: true,
            onPressed: () {
              if (_formKey.currentState!.validate()) {
                _formKey.currentState!.save();
                final weight = _data.weight;
                if (weight == null) return;
                widget.onSubmit(
                  weight: widget.units == Units.imperial
                      ? Converters.lbsToGrams(weight)
                      : Converters.kgToGrams(weight),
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
}

final class _FormData {
  DateTime date;
  double? weight;
  double? bodyFatPercentage;

  _FormData({required this.date, this.weight, this.bodyFatPercentage});
}
