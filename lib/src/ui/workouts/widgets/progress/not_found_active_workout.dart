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

import '../../../core/design_system/design_system.dart';

class NotFoundActiveWorkout extends StatelessWidget {
  const NotFoundActiveWorkout({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final sizes = context.appSizes;
    final height = MediaQuery.sizeOf(context).height / 6.75;

    return AppCard(
      fullWidth: true,
      child: SizedBox(
        height: height,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(
              Icons.sentiment_neutral,
              size: sizes.subtitleFontSize * 3,
              color: colors.disabled,
            ),
            SizedBox(height: sizes.spacing),
            Text(
              'No workout found',
              style: TextStyle(
                fontSize: sizes.subtitleFontSize,
                color: colors.textSubtle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
