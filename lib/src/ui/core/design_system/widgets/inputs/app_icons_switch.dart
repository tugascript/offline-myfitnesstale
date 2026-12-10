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
import 'app_switch.dart';

class AppIconsSwitch extends StatelessWidget {
  final IconData offIcon;
  final IconData onIcon;
  final bool switchOn;
  final ValueChanged<bool> onChanged;
  final String? offTooltip;
  final String? onTooltip;

  const AppIconsSwitch({
    super.key,
    required this.offIcon,
    required this.onIcon,
    required this.switchOn,
    required this.onChanged,
    this.offTooltip,
    this.onTooltip,
  });

  Widget _buildIconTarget(
    BuildContext context, {
    required IconData icon,
    required bool selected,
    required String label,
    required VoidCallback onTap,
  }) {
    final theme = context.appTheme;
    final sizes = context.appSizes;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: sizes.minTapTarget,
            minHeight: sizes.minTapTarget,
          ),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Icon(
              icon,
              size: sizes.iconMd,
              color: selected
                  ? theme.colorScheme.primary
                  : theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildIconTarget(
          context,
          icon: offIcon,
          selected: !switchOn,
          label: offTooltip ?? 'Switch off',
          onTap: () => onChanged(false),
        ),
        SizedBox(width: sizes.quarterSpacing),
        AppSwitch(
          value: switchOn,
          onChanged: onChanged,
          thumbSize: sizes.fontSize * 1.25,
        ),
        SizedBox(width: sizes.quarterSpacing),
        _buildIconTarget(
          context,
          icon: onIcon,
          selected: switchOn,
          label: onTooltip ?? 'Switch on',
          onTap: () => onChanged(true),
        ),
      ],
    );
  }
}
