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

const int _repsMin = 1;
const int _repsMax = 10;

class ExerciseRecordForm extends StatefulWidget {
  final Units units;
  final int exerciseId;

  final bool isLoading;
  final String submitLabel;
  final IconData? submitIcon;

  final DateTime initialDate;
  final int initialWeight;
  final int initialReps;

  final void Function({
    required int exerciseId,
    required int weight,
    required int reps,
    required DateTime date,
  })
  onSubmit;

  const ExerciseRecordForm({
    super.key,
    required this.units,
    required this.exerciseId,
    required this.isLoading,
    required this.submitLabel,
    this.submitIcon,
    required this.initialDate,
    required this.initialWeight,
    required this.initialReps,
    required this.onSubmit,
  });

  @override
  State<ExerciseRecordForm> createState() => _ExerciseRecordFormState();
}

class _ExerciseRecordFormState extends State<ExerciseRecordForm> {
  final _formKey = GlobalKey<FormState>();
  final _weightController = TextEditingController();
  late final _FormData _data;

  @override
  void initState() {
    super.initState();
    final double weight = widget.units == Units.imperial
        ? Converters.gramsToLbs(widget.initialWeight)
        : Converters.gramsToKg(widget.initialWeight);

    _data = _FormData(
      date: widget.initialDate,
      weight: weight,
      reps: widget.initialReps,
    );
    _weightController.text = weight.toStringAsFixed(2);
  }

  @override
  void dispose() {
    _weightController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final now = DateTime.now();

    return Form(
      key: _formKey,
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: AppWheelPickerField(
                  labelText: 'Reps',
                  displayValue: _data.reps.toString(),
                  sheetTitle: 'Reps',
                  prefixIcon: Icons.repeat_one,
                  isLoading: widget.isLoading,
                  filled: true,
                  columnsBuilder: () => [
                    AppWheelColumn(
                      minValue: _repsMin,
                      maxValue: _repsMax,
                      initialValue: _data.reps,
                    ),
                  ],
                  onSelected: (values) {
                    setState(() {
                      _data.reps = values.first;
                    });
                  },
                ),
              ),
              SizedBox(width: sizes.inputSpacing),
              Expanded(
                child: AppTextFormField(
                  filled: true,
                  maxLines: 1,
                  isLoading: widget.isLoading,
                  controller: _weightController,
                  labelText: "Weight",
                  hintText: "Enter the weight",
                  suffixIconConstraints: BoxConstraints(
                    minWidth: sizes.subtitleFontSize * 3,
                    minHeight: sizes.subtitleFontSize * 1.5,
                  ),
                  suffixIcon: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: sizes.halfPadding,
                    ),
                    child: Center(
                      widthFactor: 1,
                      child: Text(
                        widget.units == Units.imperial ? "LBS" : "KG",
                        style: TextStyle(fontSize: sizes.fontSize),
                      ),
                    ),
                  ),
                  prefixIcon: Icon(Icons.scale, size: sizes.iconSm),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return "Please enter the weight";
                    }

                    final weight = double.tryParse(value);
                    if (weight == null) {
                      return "Please enter a valid weight";
                    }

                    switch (widget.units) {
                      case Units.imperial:
                        if (weight < 0 || weight > 1367) {
                          return "Weight needs to be between 0 and 1367 lbs";
                        }
                        break;
                      case Units.metric:
                        if (weight < 0 || weight > 620) {
                          return "Weight needs to be between 0 and 620 kg";
                        }
                        break;
                    }

                    return null;
                  },
                  onChanged: (value) {
                    if (value == "") {
                      _weightController.text = "";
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
                    if (value == "") {
                      _weightController.text = "";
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
              ),
            ],
          ),
          SizedBox(height: sizes.inputSpacing),
          AppDatePickerField(
            labelText: 'Date',
            displayValue: Formatters.formatDate(widget.units, _data.date),
            initialDate: _data.date,
            firstDate:
                _data.date.isBefore(now.subtract(const Duration(days: 365)))
                ? _data.date
                : now.subtract(const Duration(days: 365)),
            lastDate: _data.date.isAfter(now) ? _data.date : now,
            prefixIcon: Icons.calendar_month,
            filled: true,
            isLoading: widget.isLoading,
            onDateSelected: (pickedDate) {
              setState(() {
                _data.date = pickedDate;
              });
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
                  exerciseId: widget.exerciseId,
                  weight: widget.units == Units.imperial
                      ? Converters.lbsToGrams(_data.weight)
                      : Converters.kgToGrams(_data.weight),
                  reps: _data.reps,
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
  double weight;
  int reps;

  _FormData({required this.date, required this.weight, required this.reps});
}
