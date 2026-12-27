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

import '../../common/common.dart';
import '../../core/design_system/design_system.dart';
import '../utils/macro_entry_helpers.dart';

/// Neutral callout displaying live-calculated calories and P/C/F macro preview.
class MacroPreviewCallout extends StatelessWidget {
  final MacroPreviewData? preview;
  final String emptyMessage;

  const MacroPreviewCallout({
    super.key,
    required this.preview,
    this.emptyMessage = 'Enter a valid quantity to preview nutrition.',
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final data = preview;

    return AppCallout(
      tone: AppCalloutTone.neutral,
      padding: EdgeInsets.all(sizes.padding),
      child: data == null
          ? Text(
              emptyMessage,
              style: TextStyle(
                fontSize: sizes.smallFontSize,
                color: colors.textSubtle,
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: sizes.halfSpacing,
                  runSpacing: sizes.quarterSpacing,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '${data.calories} kcal',
                      style: TextStyle(
                        fontSize: sizes.subtitleFontSize,
                        fontWeight: FontWeight.bold,
                        color: colors.primaryEmphasis,
                      ),
                    ),
                    Text(
                      '(${data.detail})',
                      style: TextStyle(
                        fontSize: sizes.smallFontSize,
                        color: colors.textSubtle,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: sizes.halfSpacing),
                Wrap(
                  spacing: sizes.spacing,
                  runSpacing: sizes.quarterSpacing,
                  children: [
                    Text(
                      'Protein: ${data.protein}g',
                      style: TextStyle(
                        fontSize: sizes.smallFontSize,
                        color: MacroColors.protein(colors),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'Carbs: ${data.carbs}g',
                      style: TextStyle(
                        fontSize: sizes.smallFontSize,
                        color: MacroColors.carbs(colors),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'Fat: ${data.fat}g',
                      style: TextStyle(
                        fontSize: sizes.smallFontSize,
                        color: MacroColors.fat(colors),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}
