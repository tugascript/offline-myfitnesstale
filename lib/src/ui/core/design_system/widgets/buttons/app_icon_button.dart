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

enum AppIconButtonSize { small, medium, large }

class AppIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool isLoading;
  final Color? color;
  final AppIconButtonSize size;
  final double? iconSize;
  final EdgeInsetsGeometry? padding;
  final BoxConstraints? constraints;

  const AppIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    this.onPressed,
    this.isLoading = false,
    this.color,
    this.size = AppIconButtonSize.medium,
    this.iconSize,
    this.padding,
    this.constraints,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final sizes = context.appSizes;
    final isDisabled = isLoading || onPressed == null;
    final resolvedColor = isDisabled
        ? colors.disabled
        : (color ?? colors.textMuted);

    final resolvedIconSize =
        iconSize ??
        switch (size) {
          AppIconButtonSize.small => sizes.subtitleIconSize,
          AppIconButtonSize.medium => sizes.iconMd,
          AppIconButtonSize.large => sizes.iconLg,
        };

    return IconButton(
      visualDensity: VisualDensity.compact,
      padding: padding,
      constraints: constraints,
      icon: Icon(icon, color: resolvedColor, size: resolvedIconSize),
      onPressed: isLoading ? null : onPressed,
      tooltip: tooltip,
    );
  }
}
