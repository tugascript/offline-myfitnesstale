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

import '../../../../data/utils/display_names.dart';
import '../../../../data/utils/enums.dart';
import '../../../../utils/nullable.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/formatters.dart';

class CardioExerciseRecordForm extends StatefulWidget {
  final CardioBaseMode initialMode;
  final int initialQuantity;
  final int initialDurationSecs;
  final int? initialRpe;
  final DateTime initialRecordDate;
  final String unit;
  final Units units;
  final bool isLoading;
  final String submitLabel;
  final IconData? submitIcon;
  final ValueChanged<bool>? onDirtyChanged;
  final void Function({
    required CardioBaseMode mode,
    required int quantity,
    required int durationSecs,
    required Nullable<int> rpe,
    required DateTime recordDate,
  })
  onSubmit;

  const CardioExerciseRecordForm({
    super.key,
    required this.initialMode,
    this.initialQuantity = 0,
    this.initialDurationSecs = 0,
    this.initialRpe,
    required this.initialRecordDate,
    required this.unit,
    this.units = Units.metric,
    required this.isLoading,
    required this.submitLabel,
    this.submitIcon,
    this.onDirtyChanged,
    required this.onSubmit,
  });

  @override
  State<CardioExerciseRecordForm> createState() =>
      _CardioExerciseRecordFormState();
}

class _CardioExerciseRecordFormState extends State<CardioExerciseRecordForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _quantityController;
  late CardioBaseMode _mode;
  late int _durationSecs;
  int? _rpe;
  late DateTime _initialRecordDate;
  late DateTime _recordDate;
  bool _hasUserEditedMode = false;
  bool _hasUserEditedQuantity = false;
  bool _hasUserEditedDuration = false;
  bool _hasUserEditedRpe = false;
  bool _hasUserEditedDate = false;
  bool _isDirty = false;

  void _notifyDirtyIfChanged() {
    final initialQty = widget.initialQuantity > 0
        ? widget.initialQuantity.toString()
        : '';
    final isDirty =
        _mode != widget.initialMode ||
        _quantityController.text.trim() != initialQty ||
        _durationSecs != widget.initialDurationSecs ||
        _rpe != widget.initialRpe ||
        !DateUtils.isSameDay(_recordDate, _initialRecordDate);
    if (isDirty != _isDirty) {
      _isDirty = isDirty;
      widget.onDirtyChanged?.call(isDirty);
    }
  }

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
    _durationSecs = widget.initialDurationSecs;
    _rpe = widget.initialRpe;
    _initialRecordDate = widget.initialRecordDate;
    _recordDate = _initialRecordDate;
    _quantityController = TextEditingController(
      text: widget.initialQuantity > 0 ? widget.initialQuantity.toString() : '',
    );
    _quantityController.addListener(_notifyDirtyIfChanged);
  }

  @override
  void didUpdateWidget(covariant CardioExerciseRecordForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_hasUserEditedMode && oldWidget.initialMode != widget.initialMode) {
      _mode = widget.initialMode;
    }
    if (!_hasUserEditedQuantity &&
        oldWidget.initialQuantity != widget.initialQuantity) {
      _quantityController.text = widget.initialQuantity > 0
          ? widget.initialQuantity.toString()
          : '';
    }
    if (!_hasUserEditedDuration &&
        oldWidget.initialDurationSecs != widget.initialDurationSecs) {
      _durationSecs = widget.initialDurationSecs;
    }
    if (!_hasUserEditedRpe && oldWidget.initialRpe != widget.initialRpe) {
      _rpe = widget.initialRpe;
    }
    if (!_hasUserEditedDate &&
        !DateUtils.isSameDay(
          oldWidget.initialRecordDate,
          widget.initialRecordDate,
        )) {
      _initialRecordDate = widget.initialRecordDate;
      _recordDate = _initialRecordDate;
    }
  }

  @override
  void dispose() {
    _quantityController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final parsedQty = int.tryParse(_quantityController.text.trim()) ?? 0;
    widget.onSubmit(
      mode: _mode,
      quantity: parsedQty,
      durationSecs: _durationSecs,
      rpe: Nullable<int>(_rpe),
      recordDate: _recordDate,
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final unitLabel = widget.unit.trim().isEmpty ? 'units' : widget.unit.trim();

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: double.infinity,
            child: AppSegmentedButton<CardioBaseMode>(
              key: const ValueKey('cardio-record-mode-toggle'),
              showSelectedIcon: false,
              enabled: !widget.isLoading,
              segments: [
                ButtonSegment<CardioBaseMode>(
                  value: CardioBaseMode.units,
                  icon: Icon(Icons.flag_outlined, size: sizes.iconXs),
                  label: Text(
                    EnumDisplayNames.getCardioBaseModeDisplayName(
                      CardioBaseMode.units,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: sizes.smallFontSize),
                  ),
                ),
                ButtonSegment<CardioBaseMode>(
                  value: CardioBaseMode.time,
                  icon: Icon(Icons.timer_outlined, size: sizes.iconXs),
                  label: Text(
                    EnumDisplayNames.getCardioBaseModeDisplayName(
                      CardioBaseMode.time,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: sizes.smallFontSize),
                  ),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: (selection) {
                if (selection.isEmpty) return;
                final nextMode = selection.first;
                if (nextMode != _mode) {
                  _hasUserEditedMode = true;
                  setState(() => _mode = nextMode);
                  _notifyDirtyIfChanged();
                }
              },
            ),
          ),
          SizedBox(height: sizes.spacing),
          AppTextFormField(
            key: const ValueKey('cardio-record-quantity-input'),
            filled: true,
            isLoading: widget.isLoading,
            controller: _quantityController,
            onChanged: (_) => _hasUserEditedQuantity = true,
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
              if (parsed == null) return 'Must be a whole number';
              if (_mode == CardioBaseMode.units && parsed <= 0) {
                return 'Must be greater than 0';
              }
              if (parsed < 0) return 'Cannot be negative';
              return null;
            },
          ),
          SizedBox(height: sizes.spacing),
          CardioDurationInput(
            key: const ValueKey('cardio-record-duration-input'),
            seconds: _durationSecs,
            allowHours: true,
            minSeconds: 0,
            enabled: !widget.isLoading,
            labelText: _mode == CardioBaseMode.time
                ? 'Duration (required)'
                : 'Duration (optional)',
            sheetTitle: 'Select Duration',
            validator: (_) {
              if (_mode == CardioBaseMode.time && _durationSecs <= 0) {
                return 'Duration must be greater than 0 for time mode';
              }
              return null;
            },
            onChanged: (secs) {
              _hasUserEditedDuration = true;
              setState(() => _durationSecs = secs);
              _notifyDirtyIfChanged();
            },
          ),
          SizedBox(height: sizes.spacing),
          AppDropdown<int>(
            key: const ValueKey('cardio-record-rpe-dropdown'),
            filled: true,
            isLoading: widget.isLoading,
            value: _rpe,
            emptyLabel: 'None',
            labelText: 'RPE (1–10, optional)',
            items: const [1, 2, 3, 4, 5, 6, 7, 8, 9, 10],
            labelBuilder: (value) => '$value / 10',
            onChanged: (value) {
              _hasUserEditedRpe = true;
              setState(() => _rpe = value);
              _notifyDirtyIfChanged();
            },
          ),
          SizedBox(height: sizes.spacing),
          AppDatePickerField(
            key: const ValueKey('cardio-record-date-field'),
            labelText: 'Record Date',
            displayValue: Formatters.formatDate(widget.units, _recordDate),
            initialDate: _recordDate,
            enabled: !widget.isLoading,
            firstDate: _recordDate.isBefore(DateTime(2000))
                ? _recordDate
                : DateTime(2000),
            lastDate: _recordDate.isAfter(DateTime.now())
                ? _recordDate
                : DateTime.now(),
            onDateSelected: (picked) {
              _hasUserEditedDate = true;
              setState(
                () => _recordDate =
                    DateUtils.isSameDay(picked, _initialRecordDate)
                    ? _initialRecordDate
                    : picked,
              );
              _notifyDirtyIfChanged();
            },
          ),
          SizedBox(height: sizes.betweenSpacing),
          AppElevatedButton(
            key: const ValueKey('cardio-record-submit-button'),
            fullWidth: true,
            isLoading: widget.isLoading,
            label: widget.submitLabel,
            icon: widget.submitIcon,
            onPressed: widget.isLoading ? null : _submit,
          ),
        ],
      ),
    );
  }
}
