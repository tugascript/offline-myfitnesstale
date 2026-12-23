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

import '../../tokens/build_context_tokens.dart';
import '../buttons/app_icon_button.dart';
import '../buttons/app_outlined_button.dart';
import '../surfaces/app_card.dart';

/// Immutable date-range preset descriptor for [AppDateRangeFilterBar].
/// A `null` [range] represents the unbounded "All time" filter.
@immutable
final class AppDateRangePreset {
  final String label;
  final DateTimeRange? range;

  const AppDateRangePreset({required this.label, required this.range});
}

class AppDateRangeFilterBar extends StatelessWidget {
  final DateTimeRange? selectedRange;
  final String? formattedRange;
  final String placeholderLabel;
  final DateTime firstDate;
  final DateTime lastDate;
  final ValueChanged<DateTimeRange> onRangeSelected;
  final SelectableDayForRangePredicate? selectableDayPredicate;
  final VoidCallback? onClear;
  final bool enabled;
  final List<AppDateRangePreset> presets;
  final String? activePresetLabel;
  final ValueChanged<AppDateRangePreset>? onPresetSelected;

  const AppDateRangeFilterBar({
    super.key,
    required this.selectedRange,
    required this.onRangeSelected,
    required this.firstDate,
    required this.lastDate,
    this.selectableDayPredicate,
    this.formattedRange,
    this.placeholderLabel = 'Filter by date',
    this.onClear,
    this.enabled = true,
    this.presets = const [],
    this.activePresetLabel,
    this.onPresetSelected,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return AppCard(
      padding: EdgeInsets.symmetric(
        horizontal: sizes.padding,
        vertical: sizes.halfPadding,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (presets.isNotEmpty) ...[
            _PresetStrip(
              presets: presets,
              activePresetLabel: activePresetLabel,
              enabled: enabled,
              onPresetSelected: onPresetSelected,
            ),
            SizedBox(height: sizes.halfSpacing),
          ],
          Row(
            children: [
              Expanded(
                child: AppOutlinedButton(
                  label: formattedRange ?? placeholderLabel,
                  icon: Icons.date_range,
                  color: colors.textMuted,
                  isDense: true,
                  uppercase: false,
                  onPressed: enabled
                      ? () async {
                          final picked = await showDateRangePicker(
                            context: context,
                            firstDate: firstDate,
                            lastDate: lastDate,
                            initialDateRange: selectedRange,
                            selectableDayPredicate: selectableDayPredicate,
                          );
                          if (!context.mounted) return;
                          if (picked != null) {
                            onRangeSelected(picked);
                          }
                        }
                      : null,
                ),
              ),
              if (selectedRange != null && onClear != null) ...[
                SizedBox(width: sizes.quarterSpacing),
                AppIconButton(
                  icon: Icons.clear,
                  tooltip: 'Clear date filter',
                  onPressed: enabled ? onClear : null,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _PresetStrip extends StatelessWidget {
  final List<AppDateRangePreset> presets;
  final String? activePresetLabel;
  final bool enabled;
  final ValueChanged<AppDateRangePreset>? onPresetSelected;

  const _PresetStrip({
    required this.presets,
    required this.activePresetLabel,
    required this.enabled,
    required this.onPresetSelected,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final textScaler = MediaQuery.textScalerOf(context);
    final isInteractive = enabled && onPresetSelected != null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final minCellWidth =
            textScaler.scale(sizes.smallFontSize) * 3.6 + sizes.halfPadding;
        final fitsRow = constraints.maxWidth >= minCellWidth * presets.length;

        if (fitsRow) {
          return DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surface,
              border: Border.all(color: colors.border),
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < presets.length; i++) ...[
                    if (i > 0)
                      SizedBox(
                        width: 1,
                        child: ColoredBox(color: colors.borderSubtle),
                      ),
                    Expanded(
                      child: _PresetButton(
                        preset: presets[i],
                        isSelected: activePresetLabel == presets[i].label,
                        isInteractive: isInteractive,
                        onSelected: onPresetSelected,
                        showBorder: false,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        }

        return Wrap(
          spacing: sizes.quarterSpacing,
          runSpacing: sizes.quarterSpacing,
          children: [
            for (final preset in presets)
              _PresetButton(
                preset: preset,
                isSelected: activePresetLabel == preset.label,
                isInteractive: isInteractive,
                onSelected: onPresetSelected,
                showBorder: true,
              ),
          ],
        );
      },
    );
  }
}

class _PresetButton extends StatelessWidget {
  final AppDateRangePreset preset;
  final bool isSelected;
  final bool isInteractive;
  final ValueChanged<AppDateRangePreset>? onSelected;
  final bool showBorder;

  const _PresetButton({
    required this.preset,
    required this.isSelected,
    required this.isInteractive,
    required this.onSelected,
    required this.showBorder,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    final backgroundColor = isSelected
        ? (isInteractive ? colors.primary : colors.borderSubtle)
        : colors.surface;
    final foregroundColor = isSelected
        ? (isInteractive ? colors.onPrimary : colors.disabled)
        : (isInteractive ? colors.textMuted : colors.disabled);
    final fontWeight = isSelected ? FontWeight.w700 : FontWeight.w600;

    Widget content = Material(
      color: backgroundColor,
      child: InkWell(
        onTap: isInteractive ? () => onSelected?.call(preset) : null,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: sizes.buttonSize * 0.55),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: sizes.quarterPadding,
              vertical: sizes.quarterPadding,
            ),
            child: Center(
              child: Text(
                preset.label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: sizes.smallFontSize,
                  fontWeight: fontWeight,
                  color: foregroundColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    if (showBorder) {
      content = DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(
            color: isSelected ? colors.primary : colors.border,
          ),
        ),
        child: content,
      );
    }

    return Semantics(
      key: ValueKey('date-preset-${preset.label.toLowerCase()}'),
      button: true,
      selected: isSelected,
      enabled: isInteractive,
      child: content,
    );
  }
}
