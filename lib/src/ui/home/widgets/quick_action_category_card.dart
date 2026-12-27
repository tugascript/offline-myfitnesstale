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

import '../../core/design_system/design_system.dart';
import './quick_action_category.dart';

class QuickActionCategoryCard extends StatelessWidget {
  final QuickActionCategory category;
  final VoidCallback onTap;

  const QuickActionCategoryCard({
    super.key,
    required this.category,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final color = context.appColors.primaryEmphasis;

    return AppCard(
      borderColor: color,
      borderWidth: 1,
      onTap: onTap,
      splashColor: color.withValues(alpha: 0.2),
      child: Column(
        children: [
          AppIllustration.emblem(
            assetPath: category.svgAssetPath,
            excludeFromSemantics: true,
          ),
          SizedBox(height: sizes.halfSpacing),
          Text(
            category.title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: sizes.subtitleFontSize,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
          SizedBox(height: sizes.spacing / 6),
          Text(
            category.subtitle,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: sizes.fontSize, color: color),
          ),
        ],
      ),
    );
  }
}
