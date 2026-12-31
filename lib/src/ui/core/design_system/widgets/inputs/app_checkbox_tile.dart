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
import 'app_checkbox.dart';

class AppCheckboxTile extends StatelessWidget {
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool?>? onChanged;
  final bool enabled;
  final EdgeInsetsGeometry? contentPadding;
  final ListTileControlAffinity controlAffinity;

  const AppCheckboxTile({
    super.key,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
    this.enabled = true,
    this.contentPadding,
    this.controlAffinity = ListTileControlAffinity.leading,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final isInteractive = enabled && onChanged != null;
    final checkbox = ExcludeSemantics(
      child: ExcludeFocus(
        child: IgnorePointer(
          child: AppCheckbox(
            value: value,
            enabled: enabled,
            onChanged: onChanged,
          ),
        ),
      ),
    );
    final isTrailing = controlAffinity == ListTileControlAffinity.trailing;

    return Semantics(
      checked: value,
      enabled: isInteractive,
      child: InkWell(
        onTap: isInteractive ? () => onChanged!(!value) : null,
        child: Padding(
          padding: contentPadding ?? EdgeInsets.zero,
          child: Row(
            children: [
              if (!isTrailing) ...[
                checkbox,
                SizedBox(width: sizes.quarterSpacing),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: sizes.fontSize,
                        color: isInteractive ? null : colors.disabled,
                      ),
                    ),
                    if (subtitle != null) ...[
                      SizedBox(height: sizes.quarterSpacing),
                      Text(
                        subtitle!,
                        style: TextStyle(
                          fontSize: sizes.smallFontSize,
                          color: isInteractive
                              ? colors.textSubtle
                              : colors.disabled,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (isTrailing) ...[
                SizedBox(width: sizes.quarterSpacing),
                checkbox,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
