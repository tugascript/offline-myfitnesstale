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

import '../../../../data/utils/enums.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';

class ExerciseSkeletonPlaceholder extends StatelessWidget {
  const ExerciseSkeletonPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return Padding(
      padding: EdgeInsets.all(sizes.viewPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            fullWidth: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Row(
                  children: [
                    Expanded(
                      child: DifficultyBadge(difficulty: Difficulty.beginner),
                    ),
                    FavoriteIconButton(
                      isFavorite: false,
                      onFavoriteToggle: null,
                    ),
                  ],
                ),
                SizedBox(height: sizes.spacing),
                Text(
                  'Loading Exercise Summary',
                  style: TextStyle(
                    fontSize: sizes.subtitleFontSize,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: sizes.halfSpacing),
                Text(
                  'Loading exercise details placeholder...',
                  style: TextStyle(fontSize: sizes.fontSize),
                ),
                SizedBox(height: sizes.spacing),
                Text(
                  'Description',
                  style: TextStyle(
                    fontSize: sizes.subtitleFontSize,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: sizes.halfSpacing),
                Text(
                  'Loading exercise description placeholder...',
                  style: TextStyle(fontSize: sizes.fontSize),
                ),
              ],
            ),
          ),
          SizedBox(height: sizes.doubleSpacing),
        ],
      ),
    );
  }
}
