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

import '../../../data/utils/enums.dart';
import '../../core/design_system/design_system.dart';
import '../badges/muscle_badge.dart';

class MusclesWrap extends StatelessWidget {
  final Widget? leading;
  final String title;
  final Set<Muscle> muscles;

  const MusclesWrap({
    super.key,
    this.leading,
    required this.title,
    required this.muscles,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (leading != null) ...[
              leading!,
              SizedBox(width: sizes.quarterSpacing),
            ],
            Flexible(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: sizes.subtitleFontSize,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: sizes.halfSpacing),
        Wrap(
          spacing: sizes.halfSpacing,
          runSpacing: sizes.halfSpacing,
          children: muscles.map((m) => MuscleBadge(muscle: m)).toList(),
        ),
      ],
    );
  }
}
