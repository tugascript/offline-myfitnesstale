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

class AppDetailNumber extends StatelessWidget {
  final int number;
  final bool large;

  const AppDetailNumber({super.key, required this.number, this.large = false});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final colors = context.appColors;
    final sizes = context.appSizes;
    final fontSize = large ? sizes.subtitleFontSize : sizes.fontSize;
    final minDim = MediaQuery.textScalerOf(context).scale(fontSize) * 1.75;

    return ConstrainedBox(
      constraints: BoxConstraints(minWidth: minDim, minHeight: minDim),
      child: ColoredBox(
        color: theme.primaryColor,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: sizes.quarterPadding),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Text(
              number.toString(),
              style: TextStyle(
                color: colors.onPrimary,
                fontWeight: FontWeight.bold,
                fontSize: fontSize,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
