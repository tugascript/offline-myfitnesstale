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

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/utils/json_data.dart';
import '../../core/design_system/design_system.dart';
import '../muscles/muscles_svg_loader.dart';

/// Compact, legend-free anatomy thumbnail rendering `muscles-front-back.svg`
/// with theme-aware semantic muscle tokens.
///
/// Set [framed] to `false` when passing this widget inside
/// `EntityThumbnail.errorFallbackBuilder` to avoid nested [AppThumbnailFrame]s.
class MiniMusclesThumbnail extends StatelessWidget {
  final TargetMuscles muscles;
  final bool framed;

  const MiniMusclesThumbnail({
    super.key,
    required this.muscles,
    this.framed = true,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    final loader = MusclesSvgLoader(
      assetName: MusclesSvgLoader.frontBackAssetPath,
      muscles: muscles,
      primaryColor: colors.musclePrimary,
      secondaryColor: colors.muscleSecondary,
      neutralMuscleColor: colors.muscleNeutral,
      outlineColor: colors.muscleOutline,
      assetBundle: DefaultAssetBundle.of(context),
    );

    final padded = Padding(
      padding: EdgeInsets.all(sizes.eighthPadding),
      child: SvgPicture(
        loader,
        fit: BoxFit.contain,
        excludeFromSemantics: true,
        placeholderBuilder: (_) => ColoredBox(color: colors.surface),
        errorBuilder: (_, _, _) => ColoredBox(color: colors.surface),
      ),
    );

    if (!framed) return padded;

    return AppThumbnailFrame(backgroundColor: colors.surface, child: padded);
  }
}
