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

/// Standard sharp-cornered surface card.
///
/// Replaces raw [Card], `ListCard`, and `BaseDetailsHeader`.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  final double borderWidth;
  final double? elevation;
  final bool fullWidth;
  final Color? splashColor;
  final bool _useListItemMargin;

  const AppCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.onTap,
    this.color,
    this.borderColor,
    this.borderWidth = 1.0,
    this.elevation,
    this.fullWidth = false,
    this.splashColor,
  }) : _useListItemMargin = false;

  const AppCard._listItem({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.onTap,
    this.borderColor,
  }) : color = null,
       borderWidth = 1.0,
       elevation = null,
       fullWidth = false,
       splashColor = null,
       _useListItemMargin = true;

  /// Convenience constructor matching list item cards
  /// (defaults to `EdgeInsets.symmetric(vertical: sizes.margins / 2)`).
  factory AppCard.listItem({
    Key? key,
    required List<Widget> children,
    VoidCallback? onTap,
    CrossAxisAlignment crossAxisAlignment = CrossAxisAlignment.start,
    Color? borderColor,
    EdgeInsetsGeometry? padding,
    EdgeInsetsGeometry? margin,
  }) {
    return AppCard._listItem(
      key: key,
      onTap: onTap,
      borderColor: borderColor,
      padding: padding,
      margin: margin,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: crossAxisAlignment,
        children: children,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final resolvedPadding = padding ?? EdgeInsets.all(sizes.padding);
    final resolvedMargin =
        margin ??
        (_useListItemMargin
            ? EdgeInsets.symmetric(vertical: sizes.margins / 2)
            : EdgeInsets.zero);

    Widget content = Padding(padding: resolvedPadding, child: child);
    if (fullWidth) {
      content = SizedBox(width: double.infinity, child: content);
    }

    final shape = borderColor != null
        ? BeveledRectangleBorder(
            side: BorderSide(color: borderColor!, width: borderWidth),
          )
        : const BeveledRectangleBorder();

    return Card(
      color: color,
      elevation: elevation,
      margin: resolvedMargin,
      clipBehavior: Clip.antiAlias,
      shape: shape,
      child: onTap != null
          ? InkWell(
              onTap: onTap,
              overlayColor: splashColor != null
                  ? WidgetStatePropertyAll(splashColor)
                  : null,
              child: content,
            )
          : content,
    );
  }
}
