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

class CreateProfileCard extends StatelessWidget {
  final VoidCallback onTap;

  const CreateProfileCard({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final theme = context.appTheme;

    return AppCard(
      elevation: sizes.elevation,
      margin: EdgeInsets.all(sizes.padding * 1.25),
      padding: EdgeInsets.all(sizes.padding * 1.75),
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            "Your Fitness Tale starts here",
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
              fontSize: sizes.titleFontSize,
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: sizes.halfSpacing),
          Text(
            "Please create your profile",
            style: theme.textTheme.bodyLarge?.copyWith(
              fontSize: sizes.subtitleFontSize,
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: sizes.spacing * 0.75),
          Icon(
            Icons.add,
            size: sizes.subtitleFontSize * 2.5,
            color: theme.primaryColorLight,
          ),
        ],
      ),
    );
  }
}
