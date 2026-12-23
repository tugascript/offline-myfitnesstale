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
import '../display/app_chip.dart';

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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (presets.isNotEmpty) ...[
          Wrap(
            spacing: sizes.quarterSpacing,
            runSpacing: sizes.quarterSpacing,
            children: [
              for (final preset in presets)
                AppChip(
                  key: ValueKey('date-preset-${preset.label.toLowerCase()}'),
                  label: preset.label,
                  isCompact: true,
                  showCheckmark: false,
                  selected: activePresetLabel == preset.label,
                  onSelected: enabled && onPresetSelected != null
                      ? (_) => onPresetSelected!(preset)
                      : null,
                ),
            ],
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
    );
  }
}
