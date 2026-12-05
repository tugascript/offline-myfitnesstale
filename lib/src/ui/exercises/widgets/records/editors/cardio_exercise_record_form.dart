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

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../data/utils/display_names.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../core/sizes/data_display_sizes.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/layout/app_elevated_button.dart';
import '../../../../core/widgets/layout/app_text_form_field.dart';
import '../../../../core/widgets/layout/cardio_duration_input.dart';

class CardioExerciseRecordForm extends StatefulWidget {
  final ThemeData theme;
  final DataDisplaySizesList sizes;
  final Units units;
  final int exerciseId;
  final String unit;
  final bool isLoading;
  final String submitLabel;
  final IconData? submitIcon;
  final DateTime initialDate;
  final CardioBaseMode initialMode;
  final int initialQuantity;
  final int initialDurationSecs;
  final void Function({
    required int exerciseId,
    required CardioBaseMode mode,
    required int quantity,
    required int durationSecs,
    required DateTime date,
  })
  onSubmit;

  const CardioExerciseRecordForm({
    super.key,
    required this.theme,
    required this.sizes,
    required this.units,
    required this.exerciseId,
    required this.unit,
    required this.isLoading,
    required this.submitLabel,
    this.submitIcon,
    required this.initialDate,
    required this.initialMode,
    required this.initialQuantity,
    required this.initialDurationSecs,
    required this.onSubmit,
  });

  @override
  State<CardioExerciseRecordForm> createState() =>
      _CardioExerciseRecordFormState();
}

class _CardioExerciseRecordFormState extends State<CardioExerciseRecordForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _quantityController;
  late final TextEditingController _dateController;
  late CardioBaseMode _mode;
  late int _durationSecs;
  late DateTime _date;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
    _durationSecs = widget.initialDurationSecs;
    _date = widget.initialDate;
    _quantityController = TextEditingController(
      text: widget.initialQuantity > 0 ? widget.initialQuantity.toString() : '',
    );
    _dateController = TextEditingController(
      text: Formatters.formatDate(widget.units, _date),
    );
  }

  @override
  void dispose() {
    _quantityController.dispose();
    _dateController.dispose();
    super.dispose();
  }

  String get _resolvedUnit =>
      widget.unit.trim().isNotEmpty ? widget.unit.trim() : 'units';

  void _handleSubmit() {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    final trimmedQuantity = _quantityController.text.trim();
    final quantity = trimmedQuantity.isEmpty
        ? 0
        : (int.tryParse(trimmedQuantity) ?? 0);
    widget.onSubmit(
      exerciseId: widget.exerciseId,
      mode: _mode,
      quantity: quantity,
      durationSecs: _durationSecs,
      date: _date,
    );
  }

  @override
  Widget build(BuildContext context) {
    final unitLabel = _resolvedUnit;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<CardioBaseMode>(
              key: const ValueKey('cardio-record-mode-toggle'),
              showSelectedIcon: false,
              style: const ButtonStyle(
                shape: WidgetStatePropertyAll(BeveledRectangleBorder()),
              ),
              segments: [
                ButtonSegment<CardioBaseMode>(
                  value: CardioBaseMode.units,
                  icon: Icon(
                    Icons.flag_outlined,
                    size: widget.sizes.iconSmallSize,
                  ),
                  label: Text(
                    EnumDisplayNames.getCardioBaseModeDisplayName(
                      CardioBaseMode.units,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: widget.sizes.smallFontSize),
                  ),
                ),
                ButtonSegment<CardioBaseMode>(
                  value: CardioBaseMode.time,
                  icon: Icon(
                    Icons.timer_outlined,
                    size: widget.sizes.iconSmallSize,
                  ),
                  label: Text(
                    EnumDisplayNames.getCardioBaseModeDisplayName(
                      CardioBaseMode.time,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: widget.sizes.smallFontSize),
                  ),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: widget.isLoading
                  ? null
                  : (selection) {
                      if (selection.isEmpty) return;
                      final nextMode = selection.first;
                      if (nextMode != _mode) {
                        setState(() {
                          _mode = nextMode;
                        });
                      }
                    },
            ),
          ),
          SizedBox(height: widget.sizes.inputSpacing),
          AppTextFormField(
            key: const ValueKey('cardio-record-quantity-input'),
            filled: true,
            theme: widget.theme,
            fontSize: widget.sizes.subtitleFontSize,
            padding: widget.sizes.padding * 2,
            isLoading: widget.isLoading,
            controller: _quantityController,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            labelText: _mode == CardioBaseMode.units
                ? 'Quantity ($unitLabel)'
                : 'Quantity ($unitLabel, optional)',
            validator: (val) {
              final trimmed = val?.trim() ?? '';
              if (trimmed.isEmpty) {
                return _mode == CardioBaseMode.units ? 'Required' : null;
              }
              final parsed = int.tryParse(trimmed);
              if (parsed == null) {
                return 'Must be a whole number';
              }
              if (_mode == CardioBaseMode.units && parsed <= 0) {
                return 'Must be greater than 0';
              }
              if (parsed < 0) {
                return 'Cannot be negative';
              }
              return null;
            },
          ),
          SizedBox(height: widget.sizes.inputSpacing),
          CardioDurationInput(
            key: const ValueKey('cardio-record-duration-input'),
            theme: widget.theme,
            sizes: widget.sizes,
            seconds: _durationSecs,
            allowHours: true,
            minSeconds: 0,
            enabled: !widget.isLoading,
            fontSize: widget.sizes.subtitleFontSize,
            labelText: _mode == CardioBaseMode.time
                ? 'Duration'
                : 'Duration (optional)',
            sheetTitle: 'Duration',
            validator: (_) {
              if (_mode == CardioBaseMode.time && _durationSecs <= 0) {
                return 'Duration must be greater than 0';
              }
              return null;
            },
            onChanged: (nextSecs) {
              setState(() {
                _durationSecs = nextSecs;
              });
            },
          ),
          SizedBox(height: widget.sizes.inputSpacing),
          AppTextFormField(
            key: const ValueKey('cardio-record-date-input'),
            theme: widget.theme,
            fontSize: widget.sizes.subtitleFontSize,
            padding: widget.sizes.padding * 2,
            filled: true,
            controller: _dateController,
            isLoading: widget.isLoading,
            labelText: 'Date',
            hintText: 'Enter the date',
            readOnly: true,
            onTap: () async {
              final now = DateTime.now();
              final firstDate = now.subtract(const Duration(days: 365));
              final clampedInitial = _date.isBefore(firstDate)
                  ? firstDate
                  : (_date.isAfter(now) ? now : _date);
              final pickedDate = await showDatePicker(
                context: context,
                initialDate: clampedInitial,
                firstDate: firstDate,
                lastDate: now,
              );
              if (pickedDate != null) {
                setState(() {
                  _date = pickedDate;
                });
                _dateController.text = Formatters.formatDate(
                  widget.units,
                  pickedDate,
                );
              }
            },
            prefixIcon: Icon(
              Icons.calendar_month,
              size: widget.sizes.subtitleFontSize * 1.2,
            ),
            keyboardType: TextInputType.datetime,
          ),
          SizedBox(height: widget.sizes.inputSpacing),
          SizedBox(
            width: double.infinity,
            child: AppElevatedButton(
              key: const ValueKey('cardio-record-submit-button'),
              theme: widget.theme,
              isLoading: widget.isLoading,
              sizes: widget.sizes,
              onPressed: _handleSubmit,
              label: widget.submitLabel,
              icon: widget.submitIcon ?? Icons.add,
            ),
          ),
        ],
      ),
    );
  }
}
