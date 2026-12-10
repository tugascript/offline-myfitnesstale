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

import '../../core/design_system/design_system.dart';

/// Shared history section shell combining a header, optional chart/list toggle,
/// optional date-range filter bar, and content body.
class RecordHistorySection extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;
  final Widget? filterBar;
  final bool? showChart;
  final ValueChanged<bool>? onShowChartChanged;
  final bool wrapInCard;

  const RecordHistorySection({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
    this.filterBar,
    this.showChart,
    this.onShowChartChanged,
    this.wrapInCard = false,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: sizes.titleFontSize,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (showChart != null && onShowChartChanged != null)
              AppIconsSwitch(
                offIcon: Icons.list,
                onIcon: Icons.show_chart,
                offTooltip: 'List view',
                onTooltip: 'Chart view',
                switchOn: showChart!,
                onChanged: onShowChartChanged!,
              ),
            ?trailing,
          ],
        ),
        if (filterBar != null) ...[SizedBox(height: sizes.spacing), filterBar!],
        SizedBox(height: sizes.spacing),
        child,
      ],
    );

    if (wrapInCard) {
      return AppCard(fullWidth: true, child: content);
    }
    return content;
  }
}
