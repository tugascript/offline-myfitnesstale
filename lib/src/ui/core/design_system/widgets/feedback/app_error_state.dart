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
import '../buttons/app_elevated_button.dart';

/// Standardized error or not-found content block with optional primary action.
class AppErrorState extends StatelessWidget {
  final String title;
  final String? description;
  final IconData icon;
  final Color? iconColor;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;
  final Key? actionButtonKey;

  const AppErrorState({
    super.key,
    required this.title,
    this.description,
    this.icon = Icons.error_outline,
    this.iconColor,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
    this.actionButtonKey,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return Center(
      child: Padding(
        padding: EdgeInsets.all(sizes.padding),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: sizes.iconXl, color: iconColor ?? colors.danger),
            SizedBox(height: sizes.spacing),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: sizes.subtitleFontSize,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (description != null) ...[
              SizedBox(height: sizes.halfSpacing),
              Text(
                description!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: sizes.fontSize,
                  color: colors.textSubtle,
                ),
              ),
            ],
            if (onAction != null && actionLabel != null) ...[
              SizedBox(height: sizes.spacing),
              AppElevatedButton(
                key: actionButtonKey,
                label: actionLabel!,
                icon: actionIcon,
                onPressed: onAction,
                isDense: true,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
