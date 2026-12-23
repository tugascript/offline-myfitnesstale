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

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/design_system.dart';
import '../../utils/macro_entry_helpers.dart';
import '../../view_models/macro_tracking_cubit.dart';

enum WaterIntakeMode { add, setTotal }

/// Modal dialog for adding custom water amounts or setting the daily water
/// intake total directly.
class WaterIntakeModal extends StatefulWidget {
  final int currentWaterMl;
  final int targetWaterMl;
  final DateTime selectedDate;

  const WaterIntakeModal({
    super.key,
    required this.currentWaterMl,
    required this.targetWaterMl,
    required this.selectedDate,
  });

  static Future<bool?> show(
    BuildContext context, {
    required int currentWaterMl,
    required int targetWaterMl,
    required DateTime selectedDate,
  }) {
    return showAppModal<bool>(
      context: context,
      builder: (_) => WaterIntakeModal(
        currentWaterMl: currentWaterMl,
        targetWaterMl: targetWaterMl,
        selectedDate: selectedDate,
      ),
    );
  }

  @override
  State<WaterIntakeModal> createState() => _WaterIntakeModalState();
}

class _WaterIntakeModalState extends State<WaterIntakeModal> {
  static const int _minWaterMl = 0;
  static const int _maxWaterMl = 100000;
  static const List<int> _addPresets = [50, 100, 250, 500];

  final _formKey = GlobalKey<FormState>();
  WaterIntakeMode _mode = WaterIntakeMode.add;
  late final TextEditingController _amountController;
  late final TextEditingController _totalController;
  bool _isSubmitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(text: '250')
      ..addListener(_clearErrorIfNeeded);
    _totalController = TextEditingController(
      text: widget.currentWaterMl.clamp(_minWaterMl, _maxWaterMl).toString(),
    )..addListener(_clearErrorIfNeeded);
  }

  @override
  void dispose() {
    _amountController.dispose();
    _totalController.dispose();
    super.dispose();
  }

  void _clearErrorIfNeeded() {
    if (_error != null && mounted) {
      setState(() => _error = null);
    }
  }

  int? _previewNewTotal(String rawText) {
    if (_mode == WaterIntakeMode.add) {
      final delta = int.tryParse(rawText.trim());
      if (delta == null || delta <= 0) return null;
      final current = widget.currentWaterMl.clamp(_minWaterMl, _maxWaterMl);
      final remaining = _maxWaterMl - current;
      return current + (delta > remaining ? remaining : delta);
    }

    final total = int.tryParse(rawText.trim());
    if (total == null || total < _minWaterMl || total > _maxWaterMl) {
      return null;
    }
    return total;
  }

  String? _validateTotalAmount(String? value) {
    final number = int.tryParse((value ?? '').trim());
    if (number == null || number < _minWaterMl || number > _maxWaterMl) {
      return 'Enter a whole number between $_minWaterMl and $_maxWaterMl';
    }
    return null;
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final raw = _mode == WaterIntakeMode.add
        ? _amountController.text
        : _totalController.text;
    final nextTotal = _previewNewTotal(raw);
    if (nextTotal == null) return;

    final cubit = context.read<MacroTrackingCubit>();
    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    final success = _mode == WaterIntakeMode.add
        ? await cubit.adjustWaterIntake(
            int.parse(_amountController.text.trim()),
            date: widget.selectedDate,
          )
        : await cubit.updateWaterIntake(nextTotal, date: widget.selectedDate);
    if (!mounted) return;

    if (success) {
      Navigator.of(context).pop(true);
      return;
    }

    setState(() {
      _isSubmitting = false;
      _error =
          cubit.state.error?.description ??
          'Could not update water intake. Please try again.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final activeController = _mode == WaterIntakeMode.add
        ? _amountController
        : _totalController;

    return PopScope(
      canPop: !_isSubmitting,
      child: AppModal(
        title: 'Water Intake',
        icon: Icons.water_drop,
        canClose: !_isSubmitting,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppSegmentedButton<WaterIntakeMode>(
                enabled: !_isSubmitting,
                selected: {_mode},
                onSelectionChanged: (selection) {
                  if (selection.isEmpty) return;
                  setState(() {
                    _mode = selection.first;
                    _error = null;
                  });
                },
                segments: const [
                  ButtonSegment(value: WaterIntakeMode.add, label: Text('Add')),
                  ButtonSegment(
                    value: WaterIntakeMode.setTotal,
                    label: Text('Set Total'),
                  ),
                ],
              ),
              SizedBox(height: sizes.spacing),
              if (_mode == WaterIntakeMode.add) ...[
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _amountController,
                  builder: (context, value, _) {
                    final selectedPreset = int.tryParse(value.text.trim());
                    return LayoutBuilder(
                      builder: (context, constraints) {
                        final textScaler = MediaQuery.textScalerOf(context);
                        final minTileWidth =
                            textScaler.scale(sizes.smallFontSize * 5.2) +
                            sizes.padding;
                        final spacing = sizes.halfSpacing;
                        final columns =
                            (constraints.maxWidth - spacing * 3) / 4 >=
                                minTileWidth
                            ? 4
                            : (constraints.maxWidth - spacing) / 2 >=
                                  minTileWidth
                            ? 2
                            : 1;
                        final itemWidth =
                            (constraints.maxWidth - spacing * (columns - 1)) /
                            columns;

                        return Wrap(
                          spacing: spacing,
                          runSpacing: spacing,
                          children: [
                            for (final preset in _addPresets)
                              SizedBox(
                                width: itemWidth,
                                child: AppChip(
                                  key: ValueKey('water-intake-preset-$preset'),
                                  label: '+$preset ml',
                                  color: colors.water,
                                  isCompact: columns == 4,
                                  showCheckmark: false,
                                  expand: true,
                                  selected: selectedPreset == preset,
                                  onSelected: _isSubmitting
                                      ? null
                                      : (_) => _amountController.text = preset
                                            .toString(),
                                ),
                              ),
                          ],
                        );
                      },
                    );
                  },
                ),
                SizedBox(height: sizes.spacing),
                AppTextFormField(
                  key: const ValueKey('water-intake-amount-input'),
                  filled: true,
                  isLoading: _isSubmitting,
                  controller: _amountController,
                  keyboardType: TextInputType.number,
                  labelText: 'Amount to add (ml)',
                  validator: validatePositiveWholeNumber,
                ),
              ] else ...[
                AppTextFormField(
                  key: const ValueKey('water-intake-total-input'),
                  filled: true,
                  isLoading: _isSubmitting,
                  controller: _totalController,
                  keyboardType: TextInputType.number,
                  labelText: 'Daily total (ml)',
                  validator: _validateTotalAmount,
                ),
              ],
              SizedBox(height: sizes.spacing),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: activeController,
                builder: (_, value, _) {
                  final previewTotal = _previewNewTotal(value.text);
                  return AppCallout(
                    key: const ValueKey('water-intake-preview'),
                    tone: AppCalloutTone.neutral,
                    padding: EdgeInsets.all(sizes.padding),
                    child: Text(
                      previewTotal == null
                          ? 'Current: ${widget.currentWaterMl} / '
                                '${widget.targetWaterMl} ml'
                          : '${widget.currentWaterMl} → $previewTotal / '
                                '${widget.targetWaterMl} ml',
                      style: TextStyle(
                        fontSize: sizes.fontSize,
                        fontWeight: FontWeight.w600,
                        color: colors.water,
                      ),
                    ),
                  );
                },
              ),
              if (_error != null) ...[
                SizedBox(height: sizes.halfSpacing),
                AppCallout(
                  key: const ValueKey('water-intake-error'),
                  tone: AppCalloutTone.danger,
                  icon: Icons.error_outline,
                  message: _error!,
                ),
              ],
              SizedBox(height: sizes.inputSpacing),
              AppElevatedButton(
                key: const ValueKey('water-intake-save-btn'),
                isLoading: _isSubmitting,
                onPressed: _submit,
                label: _mode == WaterIntakeMode.add
                    ? 'Add Water'
                    : 'Save Total',
                icon: Icons.check,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
