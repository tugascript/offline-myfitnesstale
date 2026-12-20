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

import 'package:flutter/services.dart';

import '../../../../../data/utils/enums.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../../core/utils/converters.dart';
import '../../../../core/utils/formatters.dart';
import './exercise_target_editor_data.dart';

class ExerciseTargetsInput extends StatelessWidget {
  final List<ExerciseTargetEditorData> targets;
  final int maxAllowedSets;
  final int minReps;
  final int? maxReps;
  final bool toMaxReps;
  final Units units;
  final bool isLoading;
  final bool initiallyExpanded;
  final ValueChanged<List<ExerciseTargetEditorData>>? onChanged;

  const ExerciseTargetsInput({
    super.key,
    required this.targets,
    required this.maxAllowedSets,
    required this.minReps,
    this.maxReps,
    required this.toMaxReps,
    required this.units,
    required this.isLoading,
    this.initiallyExpanded = false,
    this.onChanged,
  });

  String _buildTitle() {
    if (targets.isEmpty) {
      return 'Targets';
    }
    if (targets.length == 1) {
      final target = targets.first;
      final formatted = formatWeightTarget(
        target.targetWeight,
        target.targetReps,
        units,
      );
      if (target.setNumber == null) {
        return 'Target: $formatted';
      }
      return 'Set ${target.setNumber}: $formatted';
    }
    return '${targets.length} targets';
  }

  List<ExerciseTargetEditorData> _sortedTargets(
    List<ExerciseTargetEditorData> items,
  ) {
    final sorted = List<ExerciseTargetEditorData>.of(items);
    sorted.sort((a, b) {
      if (a.setNumber == null && b.setNumber == null) return 0;
      if (a.setNumber == null) return -1;
      if (b.setNumber == null) return 1;
      return a.setNumber!.compareTo(b.setNumber!);
    });
    return sorted;
  }

  void _emitTargets(List<ExerciseTargetEditorData> next) {
    onChanged?.call(_sortedTargets(next));
  }

  void _replaceTarget(ExerciseTargetEditorData updated) {
    _emitTargets([
      for (final item in targets)
        if (item.internalId == updated.internalId) updated else item,
    ]);
  }

  void _removeTarget(int internalId) {
    _emitTargets([
      for (final item in targets)
        if (item.internalId != internalId) item,
    ]);
  }

  int _defaultTargetReps() => minReps.clamp(1, 99);

  Widget _buildPerSetTargetButtons(
    BuildContext context, {
    required Set<int> usedSetNumbers,
    required ExerciseTargetEditorData? defaultTarget,
  }) {
    final remainingSetNumbers = [
      for (int i = 1; i <= maxAllowedSets; i++)
        if (!usedSetNumbers.contains(i)) i,
    ];
    if (remainingSetNumbers.isEmpty) {
      return const SizedBox.shrink();
    }

    final sizes = context.appSizes;
    final colors = context.appColors;
    final canEdit = !isLoading && onChanged != null;

    void addOverride(int setNum) {
      _emitTargets([
        ...targets,
        ExerciseTargetEditorData(
          setNumber: setNum,
          targetReps: defaultTarget?.targetReps ?? _defaultTargetReps(),
          targetWeight: defaultTarget?.targetWeight ?? 0,
        ),
      ]);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: sizes.halfSpacing),
        Text(
          'Per-set targets',
          style: TextStyle(
            fontSize: sizes.smallFontSize,
            fontWeight: FontWeight.w500,
            color: colors.textSubtle,
          ),
        ),
        SizedBox(height: sizes.quarterSpacing),
        if (remainingSetNumbers.length <= 8)
          Wrap(
            spacing: sizes.halfSpacing,
            runSpacing: sizes.halfSpacing,
            children: [
              for (final setNum in remainingSetNumbers)
                AppOutlinedButton(
                  label: 'Add Set $setNum',
                  icon: Icons.add,
                  isDense: true,
                  uppercase: false,
                  filled: true,
                  isLoading: isLoading,
                  onPressed: canEdit ? () => addOverride(setNum) : null,
                ),
            ],
          )
        else
          AppOutlinedButton(
            label: 'Add Set ${remainingSetNumbers.first} Target',
            icon: Icons.add,
            isDense: true,
            fullWidth: true,
            filled: true,
            isLoading: isLoading,
            onPressed: canEdit
                ? () => addOverride(remainingSetNumbers.first)
                : null,
          ),
      ],
    );
  }

  Widget _buildCopyFirstToAllButton(
    BuildContext context,
    ExerciseTargetEditorData first,
  ) {
    return AppTextButton(
      label: 'Copy first set to all',
      icon: Icons.copy_all,
      isDense: true,
      uppercase: false,
      onPressed: (isLoading || onChanged == null)
          ? null
          : () async {
              final confirmed = await showAppConfirmationDialog(
                context: context,
                title: 'Replace individual targets?',
                content: 'Use the first set target for all sets.',
                confirmLabel: 'Replace',
              );
              if (confirmed == true && context.mounted) {
                _emitTargets([
                  ExerciseTargetEditorData(
                    targetReps: first.targetReps,
                    targetWeight: first.targetWeight,
                  ),
                ]);
              }
            },
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    ExerciseTargetEditorData? defaultTarget;
    ExerciseTargetEditorData? setOneTarget;
    final overrideTargets = <ExerciseTargetEditorData>[];
    var needsSort = false;
    int? prevSetNumber;
    for (final target in targets) {
      if (target.setNumber == null && defaultTarget == null) {
        defaultTarget = target;
      } else if (target.setNumber != null) {
        if (prevSetNumber != null && target.setNumber! < prevSetNumber) {
          needsSort = true;
        }
        prevSetNumber = target.setNumber!;
        overrideTargets.add(target);
        if (target.setNumber == 1) {
          setOneTarget ??= target;
        }
      }
    }
    if (needsSort) {
      overrideTargets.sort((a, b) => a.setNumber!.compareTo(b.setNumber!));
    }

    final usedSetNumbers = {
      for (final target in overrideTargets) target.setNumber!,
    };
    final first = setOneTarget ?? defaultTarget;
    return AppExpandingSection(
      icon: Icons.track_changes,
      title: _buildTitle(),
      titleFontSize: sizes.fontSize,
      titleFontWeight: FontWeight.w300,
      contentPadding: EdgeInsets.all(sizes.halfSpacing),
      dense: true,
      initiallyExpanded: initiallyExpanded,
      children: [
        if (targets.isEmpty)
          AppOutlinedButton(
            label: 'Add Target',
            icon: Icons.add,
            isDense: true,
            fullWidth: true,
            filled: true,
            isLoading: isLoading,
            onPressed: onChanged == null
                ? null
                : () {
                    _emitTargets([
                      ExerciseTargetEditorData(
                        setNumber: null,
                        targetReps: _defaultTargetReps(),
                        targetWeight: 0,
                      ),
                    ]);
                  },
          )
        else ...[
          if (defaultTarget != null) ...[
            if (overrideTargets.isNotEmpty) ...[
              Text(
                'All sets',
                style: TextStyle(
                  fontSize: sizes.smallFontSize,
                  fontWeight: FontWeight.w500,
                  color: colors.textSubtle,
                ),
              ),
              SizedBox(height: sizes.quarterSpacing),
            ],
            _TargetRowEditor(
              key: ValueKey(defaultTarget.internalId),
              target: defaultTarget,
              minReps: minReps,
              maxReps: maxReps,
              toMaxReps: toMaxReps,
              units: units,
              isLoading: isLoading,
              onChanged: _replaceTarget,
              onRemove: () => _removeTarget(defaultTarget!.internalId),
            ),
          ] else
            AppOutlinedButton(
              label: 'Add Default Target',
              icon: Icons.add,
              isDense: true,
              fullWidth: true,
              filled: true,
              isLoading: isLoading,
              onPressed: onChanged == null
                  ? null
                  : () {
                      _emitTargets([
                        ...targets,
                        ExerciseTargetEditorData(
                          setNumber: null,
                          targetReps: _defaultTargetReps(),
                          targetWeight: 0,
                        ),
                      ]);
                    },
            ),
          for (final overrideTarget in overrideTargets) ...[
            SizedBox(height: sizes.halfSpacing),
            AppDropdown<int>(
              key: ValueKey((
                'target-set',
                overrideTarget.internalId,
                overrideTarget.setNumber,
              )),
              filled: true,
              isLoading: isLoading,
              value: overrideTarget.setNumber,
              labelText: 'Set',
              emptyLabel: 'Set',
              showEmptyValue: false,
              items: [
                for (int i = 1; i <= maxAllowedSets; i++)
                  if (i == overrideTarget.setNumber ||
                      !usedSetNumbers.contains(i))
                    i,
              ],
              labelBuilder: (setNum) => 'Set $setNum',
              onChanged: onChanged == null
                  ? null
                  : (selectedSet) {
                      if (selectedSet == null ||
                          selectedSet == overrideTarget.setNumber) {
                        return;
                      }
                      final updated = overrideTarget.copy()
                        ..setNumber = selectedSet;
                      _replaceTarget(updated);
                    },
            ),
            SizedBox(height: sizes.quarterSpacing),
            _TargetRowEditor(
              key: ValueKey(overrideTarget.internalId),
              target: overrideTarget,
              minReps: minReps,
              maxReps: maxReps,
              toMaxReps: toMaxReps,
              units: units,
              isLoading: isLoading,
              onChanged: _replaceTarget,
              onRemove: () => _removeTarget(overrideTarget.internalId),
            ),
          ],
        ],
        if (maxAllowedSets > 1) ...[
          _buildPerSetTargetButtons(
            context,
            usedSetNumbers: usedSetNumbers,
            defaultTarget: defaultTarget,
          ),
          if (first != null && overrideTargets.isNotEmpty) ...[
            SizedBox(height: sizes.halfSpacing),
            _buildCopyFirstToAllButton(context, first),
          ],
        ],
      ],
    );
  }
}

class _TargetRowEditor extends StatefulWidget {
  final ExerciseTargetEditorData target;
  final int minReps;
  final int? maxReps;
  final bool toMaxReps;
  final Units units;
  final bool isLoading;
  final ValueChanged<ExerciseTargetEditorData> onChanged;
  final VoidCallback onRemove;

  const _TargetRowEditor({
    super.key,
    required this.target,
    required this.minReps,
    this.maxReps,
    required this.toMaxReps,
    required this.units,
    required this.isLoading,
    required this.onChanged,
    required this.onRemove,
  });

  @override
  State<_TargetRowEditor> createState() => _TargetRowEditorState();
}

class _TargetRowEditorState extends State<_TargetRowEditor> {
  late final TextEditingController _weightController;

  @override
  void initState() {
    super.initState();
    _weightController = TextEditingController(
      text: _formatGramsForInput(widget.target.targetWeight),
    );
  }

  @override
  void didUpdateWidget(covariant _TargetRowEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.units != widget.units) {
      _weightController.text = _formatGramsForInput(widget.target.targetWeight);
    } else if (oldWidget.target.targetWeight != widget.target.targetWeight) {
      final parsedCurrent = _weightToGrams(
        double.tryParse(_weightController.text) ?? 0.0,
      );
      if (parsedCurrent != widget.target.targetWeight) {
        _weightController.text = _formatGramsForInput(
          widget.target.targetWeight,
        );
      }
    }
  }

  @override
  void dispose() {
    _weightController.dispose();
    super.dispose();
  }

  int _weightToGrams(double displayWeight) {
    if (displayWeight <= 0) return 0;
    return widget.units == Units.imperial
        ? Converters.lbsToGrams(displayWeight)
        : Converters.kgToGrams(displayWeight);
  }

  String _formatGramsForInput(int grams) {
    final double displayWeight = widget.units == Units.imperial
        ? Converters.gramsToLbs(grams)
        : Converters.gramsToKg(grams);
    return Formatters.formatWeight(displayWeight);
  }

  String? _repsHelperText() {
    final reps = widget.target.targetReps;
    if (reps <= 0) {
      return null;
    }
    if (widget.toMaxReps) {
      if (reps < widget.minReps) {
        return 'Below ${widget.minReps}+ rep range';
      }
      return null;
    }
    final upper = (widget.maxReps != null && widget.maxReps! >= widget.minReps)
        ? widget.maxReps!
        : widget.minReps;
    if (reps < widget.minReps || reps > upper) {
      return upper == widget.minReps
          ? 'Outside ${widget.minReps} rep target'
          : 'Outside ${widget.minReps}–$upper rep range';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return AppResponsiveFields(
      trailing: AppDeleteIconButton(
        onDelete: widget.isLoading ? null : widget.onRemove,
        tooltip: 'Remove target',
      ),
      children: [
        AppTextFormField(
          key: ValueKey(('target-weight', widget.target.internalId)),
          controller: _weightController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [Formatters.weightDecimalInputFormatter],
          isLoading: widget.isLoading,
          filled: true,
          labelText: 'Weight',
          hintText: '0',
          prefixIcon: Icon(Icons.scale, size: sizes.iconSm),
          suffixIcon: Center(
            widthFactor: 1,
            child: Padding(
              padding: EdgeInsets.only(right: sizes.halfSpacing),
              child: Text(
                widget.units == Units.imperial ? 'LB' : 'KG',
                style: TextStyle(
                  fontSize: sizes.fontSize,
                  fontWeight: FontWeight.w600,
                  color: colors.textSubtle,
                ),
              ),
            ),
          ),
          onChanged: (value) {
            final parsed = double.tryParse(value) ?? 0.0;
            final grams = _weightToGrams(parsed);
            final updated = widget.target.copy()..targetWeight = grams;
            widget.onChanged(updated);
          },
        ),
        AppTextFormField(
          key: ValueKey(('target-reps', widget.target.internalId)),
          initialValue: widget.target.targetReps.toString(),
          labelText: 'Reps',
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(2),
          ],
          filled: true,
          isLoading: widget.isLoading,
          helperText: widget.target.targetReps <= 0
              ? 'Must be > 0'
              : _repsHelperText(),
          onChanged: (value) => widget.onChanged(
            widget.target.copy()..targetReps = int.tryParse(value) ?? 0,
          ),
        ),
      ],
    );
  }
}
