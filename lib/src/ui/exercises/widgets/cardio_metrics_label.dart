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

import '../../../data/utils/enums.dart';
import '../../core/design_system/design_system.dart';
import '../../core/utils/converters.dart';

class CardioMetricsLabel extends StatelessWidget {
  final CardioBaseMode mode;
  final int quantity;
  final int durationSecs;
  final String? unit;

  const CardioMetricsLabel({
    super.key,
    required this.mode,
    required this.quantity,
    required this.durationSecs,
    this.unit,
  });

  Widget _buildMetricItem({
    required AppSizes sizes,
    required IconData icon,
    required String text,
    required FontWeight fontWeight,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: sizes.iconXs),
        SizedBox(width: sizes.quarterSpacing),
        Flexible(
          child: Text(
            text,
            style: TextStyle(fontSize: sizes.fontSize, fontWeight: fontWeight),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final resolvedUnit = (unit != null && unit!.trim().isNotEmpty)
        ? unit!.trim()
        : 'units';
    final quantityLabel = '$quantity $resolvedUnit';
    final durationLabel = Converters.formatDuration(
      durationSecs < 0 ? 0 : durationSecs,
    );

    final items = switch (mode) {
      CardioBaseMode.units => [
        _buildMetricItem(
          sizes: sizes,
          icon: Icons.flag_outlined,
          text: quantityLabel,
          fontWeight: FontWeight.w600,
        ),
        if (durationSecs > 0)
          _buildMetricItem(
            sizes: sizes,
            icon: Icons.timer_outlined,
            text: durationLabel,
            fontWeight: FontWeight.w500,
          ),
      ],
      CardioBaseMode.time => [
        _buildMetricItem(
          sizes: sizes,
          icon: Icons.timer_outlined,
          text: durationLabel,
          fontWeight: FontWeight.w600,
        ),
        if (quantity > 0)
          _buildMetricItem(
            sizes: sizes,
            icon: Icons.flag_outlined,
            text: quantityLabel,
            fontWeight: FontWeight.w500,
          ),
      ],
    };

    return Wrap(
      spacing: sizes.spacing,
      runSpacing: sizes.halfSpacing,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: items,
    );
  }
}
