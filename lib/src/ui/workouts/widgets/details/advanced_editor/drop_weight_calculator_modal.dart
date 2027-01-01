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
import './complex_set_editor_rules.dart';

/// Modal calculator that derives rounded Working Set + Drop step target weights
/// from a working weight and per-drop reduction percentages.
class DropWeightCalculatorModal extends StatefulWidget {
  final int dropCount;
  final Units units;
  final int? initialWorkingWeightGrams;
  final bool hasPerSetOverrides;

  const DropWeightCalculatorModal({
    super.key,
    required this.dropCount,
    required this.units,
    this.initialWorkingWeightGrams,
    this.hasPerSetOverrides = false,
  });

  @override
  State<DropWeightCalculatorModal> createState() =>
      _DropWeightCalculatorModalState();
}

class _DropWeightCalculatorModalState extends State<DropWeightCalculatorModal> {
  static const double _maxMetricKg = 10000.0;
  static const double _maxImperialLbs = 22000.0;

  late final TextEditingController _workingController;
  late final List<TextEditingController> _percentControllers;
  bool _compounding = true;

  @override
  void initState() {
    super.initState();
    final initialGrams = widget.initialWorkingWeightGrams;
    final initialDisplay = (initialGrams != null && initialGrams > 0)
        ? Formatters.formatWeight(
            widget.units == Units.imperial
                ? Converters.gramsToLbs(initialGrams)
                : Converters.gramsToKg(initialGrams),
          )
        : '';
    _workingController = TextEditingController(text: initialDisplay);
    final defaults = defaultDropPercents(widget.dropCount);
    _percentControllers = [
      for (final pct in defaults)
        TextEditingController(text: Formatters.formatWeight(pct)),
    ];
  }

  @override
  void dispose() {
    _workingController.dispose();
    for (final controller in _percentControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  String get _unitLabel => widget.units == Units.imperial ? 'LB' : 'KG';

  ({int? grams, String? error}) _validateWorkingWeight() {
    final text = _workingController.text.trim();
    if (text.isEmpty) return (grams: null, error: null);
    final parsed = double.tryParse(text);
    if (parsed == null || !parsed.isFinite || parsed <= 0) {
      return (grams: null, error: 'Enter a weight above 0');
    }
    final isImperial = widget.units == Units.imperial;
    final maxDisplay = isImperial ? _maxImperialLbs : _maxMetricKg;
    if (parsed > maxDisplay) {
      return (
        grams: null,
        error: isImperial
            ? 'Enter a weight up to 22,000 lb'
            : 'Enter a weight up to 10,000 kg',
      );
    }
    final rawGrams = isImperial ? parsed * 453.592 : parsed * 1000.0;
    if (!rawGrams.isFinite || rawGrams <= 0) {
      return (grams: null, error: 'Enter a valid weight');
    }
    final grams = isImperial
        ? Converters.lbsToGrams(parsed)
        : Converters.kgToGrams(parsed);
    return (grams: grams, error: null);
  }

  ({double? value, String? error}) _validatePercent(
    TextEditingController controller,
  ) {
    final text = controller.text.trim();
    if (text.isEmpty) return (value: null, error: 'Required');
    final parsed = double.tryParse(text);
    if (parsed == null || !parsed.isFinite || parsed < 0 || parsed > 100) {
      return (value: null, error: '0–100%');
    }
    return (value: parsed, error: null);
  }

  String _formatGrams(int grams) {
    final display = widget.units == Units.imperial
        ? Converters.gramsToLbs(grams)
        : Converters.gramsToKg(grams);
    return '${Formatters.formatWeight(display)} ${_unitLabel.toLowerCase()}';
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    final workingResult = _validateWorkingWeight();
    final workingGrams = workingResult.grams;
    final percentResults = [
      for (final c in _percentControllers) _validatePercent(c),
    ];
    final allPercentsValid = percentResults.every((r) => r.value != null);
    final canApply = workingGrams != null && allPercentsValid;
    final previewWeights = canApply
        ? computeDropWeightsGrams(
            workingWeightGrams: workingGrams,
            dropPercents: [for (final r in percentResults) r.value!],
            units: widget.units,
            compounding: _compounding,
          )
        : const <int>[];
    final workingError = workingResult.error;

    return AppModal(
      title: 'Weight Drops (%)',
      icon: Icons.percent,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.hasPerSetOverrides) ...[
            const AppCallout(
              tone: AppCalloutTone.warning,
              icon: Icons.warning_amber_outlined,
              message: 'Existing per-set target overrides on these steps will be replaced.',
            ),
            SizedBox(height: sizes.halfSpacing),
          ],
          AppTextFormField(
            key: const ValueKey('drop-calc-working-weight'),
            controller: _workingController,
            labelText: 'Working weight ($_unitLabel)',
            hintText: '0',
            filled: true,
            autovalidateMode: AutovalidateMode.always,
            validator: (_) => workingError,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [Formatters.weightDecimalInputFormatter],
            prefixIcon: Icon(Icons.scale, size: sizes.iconSm),
            onChanged: (_) => setState(() {}),
          ),
          SizedBox(height: sizes.halfSpacing),
          AppResponsiveFields(
            children: [
              for (final (index, controller) in _percentControllers.indexed)
                AppTextFormField(
                  key: ValueKey('drop-calc-pct-$index'),
                  controller: controller,
                  labelText: 'Drop ${index + 1} %',
                  hintText: '0–100',
                  filled: true,
                  autovalidateMode: AutovalidateMode.always,
                  validator: (_) => percentResults[index].error,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [Formatters.weightDecimalInputFormatter],
                  prefixIcon: Icon(Icons.percent, size: sizes.iconSm),
                  onChanged: (_) => setState(() {}),
                ),
            ],
          ),
          SizedBox(height: sizes.halfSpacing),
          AppSwitchTile(
            key: const ValueKey('drop-calc-compounding'),
            title: 'Step-by-step reduction',
            subtitle: _compounding
                ? 'Each drop reduces the previous step weight'
                : 'Percentages accumulate off the working weight',
            value: _compounding,
            onChanged: (value) => setState(() => _compounding = value),
          ),
          if (previewWeights.isNotEmpty) ...[
            SizedBox(height: sizes.halfSpacing),
            AppCard(
              fullWidth: true,
              borderColor: colors.borderSubtle,
              padding: EdgeInsets.all(sizes.halfPadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Preview',
                    style: TextStyle(
                      fontSize: sizes.smallFontSize,
                      fontWeight: FontWeight.w600,
                      color: colors.textMuted,
                    ),
                  ),
                  SizedBox(height: sizes.quarterSpacing),
                  for (final (index, grams) in previewWeights.indexed)
                    Padding(
                      padding: EdgeInsets.symmetric(
                        vertical: sizes.eighthPadding,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              index == 0 ? 'Working Set' : 'Drop $index',
                              style: TextStyle(
                                fontSize: sizes.smallFontSize,
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                          SizedBox(width: sizes.quarterSpacing),
                          Flexible(
                            child: Text(
                              _formatGrams(grams),
                              textAlign: TextAlign.end,
                              style: TextStyle(
                                fontSize: sizes.smallFontSize,
                                fontWeight: FontWeight.w600,
                                color: index == 0
                                    ? colors.textPrimary
                                    : colors.primaryEmphasis,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
          SizedBox(height: sizes.spacing),
          AppButtonRow(
            children: [
              AppOutlinedButton(
                label: 'Cancel',
                isDense: true,
                onPressed: () {
                  if (ModalRoute.of(context)?.isCurrent == true) {
                    Navigator.of(context).pop();
                  }
                },
              ),
              AppElevatedButton(
                key: const ValueKey('drop-calc-apply'),
                label: 'Apply',
                icon: Icons.check,
                isDense: true,
                onPressed: canApply
                    ? () {
                        if (ModalRoute.of(context)?.isCurrent == true) {
                          Navigator.of(context).pop(previewWeights);
                        }
                      }
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
