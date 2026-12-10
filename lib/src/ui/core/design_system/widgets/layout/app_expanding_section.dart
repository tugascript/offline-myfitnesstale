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

class AppExpandingSection extends StatelessWidget {
  final ExpansibleController? controller;
  final IconData? icon;
  final String title;
  final double? titleFontSize;
  final FontWeight titleFontWeight;
  final String? subtitle;
  final double? subtitleFontSize;
  final EdgeInsetsGeometry? contentPadding;
  final bool initiallyExpanded;
  final bool dense;
  final List<Widget> children;

  const AppExpandingSection({
    super.key,
    this.controller,
    this.icon,
    required this.title,
    this.subtitle,
    required this.children,
    this.titleFontSize,
    this.subtitleFontSize,
    this.contentPadding,
    this.initiallyExpanded = false,
    this.dense = false,
    this.titleFontWeight = FontWeight.bold,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final resolvedTitleSize = titleFontSize ?? sizes.subtitleFontSize;
    final resolvedSubtitleSize = subtitleFontSize ?? sizes.smallFontSize;

    return ExpansionTile(
      controller: controller,
      dense: dense,
      leading: icon != null ? Icon(icon, size: resolvedTitleSize * 1.2) : null,
      maintainState: true,
      initiallyExpanded: initiallyExpanded,
      title: Text(
        title,
        style: TextStyle(
          fontSize: resolvedTitleSize,
          fontWeight: titleFontWeight,
        ),
      ),
      subtitle: subtitle != null
          ? Text(subtitle!, style: TextStyle(fontSize: resolvedSubtitleSize))
          : null,
      children: [
        Padding(
          padding: contentPadding ?? EdgeInsets.all(sizes.padding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ],
    );
  }
}
