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

/// Auto-wrapping responsive multi-column form field grid reacting to available
/// width and OS text scaling.
class AppResponsiveFields extends StatelessWidget {
  final List<Widget> children;
  final Widget? trailing;

  const AppResponsiveFields({super.key, required this.children, this.trailing});

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    if (children.isEmpty && trailing == null) return const SizedBox.shrink();

    final fields = LayoutBuilder(
      builder: (context, constraints) {
        if (children.isEmpty) return const SizedBox.shrink();
        final fieldWidth = MediaQuery.textScalerOf(context)
            .scale(sizes.formFieldMinWidth);
        final columns =
            ((constraints.maxWidth + sizes.spacing) /
                    (fieldWidth + sizes.spacing))
                .floor()
                .clamp(1, children.length);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var start = 0; start < children.length; start += columns) ...[
              if (start > 0) SizedBox(height: sizes.inputSpacing),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (
                    var index = start;
                    index < start + columns && index < children.length;
                    index++
                  ) ...[
                    if (index > start) SizedBox(width: sizes.spacing),
                    Expanded(child: children[index]),
                  ],
                ],
              ),
            ],
          ],
        );
      },
    );

    if (trailing == null) return fields;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: fields),
        trailing!,
      ],
    );
  }
}
