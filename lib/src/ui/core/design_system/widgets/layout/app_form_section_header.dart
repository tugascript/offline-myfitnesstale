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

/// Shared bold Title Case section header row with an optional bare monochrome
/// leading [icon] and optional [trailing] metadata or action widget.
class AppFormSectionHeader extends StatelessWidget {
  final String title;
  final IconData? icon;
  final Widget? trailing;

  const AppFormSectionHeader({
    super.key,
    required this.title,
    this.icon,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    Widget buildTitleRow({required bool boundedWidth}) {
      final heading = Semantics(
        header: true,
        child: Text(
          title,
          style: TextStyle(
            fontSize: sizes.sectionTitleFontSize,
            fontWeight: FontWeight.bold,
            color: colors.textPrimary,
          ),
        ),
      );
      return Row(
        mainAxisSize: boundedWidth ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: sizes.sectionTitleIconSize,
              color: colors.textPrimary,
            ),
            SizedBox(width: sizes.halfSpacing),
          ],
          if (boundedWidth) Expanded(child: heading) else heading,
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final hasBoundedWidth = constraints.hasBoundedWidth;
        final titleRow = buildTitleRow(boundedWidth: hasBoundedWidth);

        if (trailing == null) {
          return titleRow;
        }

        final shouldStack =
            textScale >= 1.5 || (hasBoundedWidth && constraints.maxWidth < 280);
        if (shouldStack) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              titleRow,
              SizedBox(height: sizes.quarterSpacing),
              trailing!,
            ],
          );
        }
        if (!hasBoundedWidth) {
          return Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              titleRow,
              SizedBox(width: sizes.halfSpacing),
              trailing!,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: titleRow),
            SizedBox(width: sizes.halfSpacing),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: constraints.maxWidth * 0.45,
              ),
              child: trailing!,
            ),
          ],
        );
      },
    );
  }
}
