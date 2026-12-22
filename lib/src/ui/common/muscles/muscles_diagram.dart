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

import '../../../data/utils/display_names.dart';
import '../../../data/utils/json_data.dart';
import '../../core/design_system/design_system.dart';
import 'muscles_svg_loader.dart';

class MusclesDiagram extends StatelessWidget {
  static const String assetPath = MusclesSvgLoader.defaultAssetPath;
  static const String frontBackAssetPath = MusclesSvgLoader.frontBackAssetPath;
  static const Color defaultPrimaryColor = MusclesSvgLoader.defaultPrimaryColor;
  static const Color defaultSecondaryColor =
      MusclesSvgLoader.defaultSecondaryColor;

  final TargetMuscles muscles;
  final Color primaryColor;
  final Color secondaryColor;
  final bool pixelated;
  final String primaryLegendLabel;
  final String secondaryLegendLabel;
  final String? semanticsLabel;

  const MusclesDiagram({
    super.key,
    required this.muscles,
    this.primaryColor = defaultPrimaryColor,
    this.secondaryColor = defaultSecondaryColor,
    this.pixelated = false,
    this.primaryLegendLabel = 'Primary',
    this.secondaryLegendLabel = 'Secondary',
    this.semanticsLabel,
  });

  String _buildDefaultSemanticsLabel() {
    final primaryList =
        muscles.primary.map(EnumDisplayNames.getMuscleDisplayName).toList()
          ..sort();
    final effectiveSecondary = muscles.secondary.difference(muscles.primary);
    final secondaryList =
        effectiveSecondary.map(EnumDisplayNames.getMuscleDisplayName).toList()
          ..sort();

    if (primaryList.isEmpty && secondaryList.isEmpty) {
      return 'Anatomical muscle diagram with no muscles highlighted';
    }
    final primaryText =
        '${primaryList.length} primary'
        '${primaryList.isNotEmpty ? ' (${primaryList.join(', ')})' : ''}';
    final secondaryText =
        '${secondaryList.length} secondary'
        '${secondaryList.isNotEmpty ? ' (${secondaryList.join(', ')})' : ''}';
    return 'Anatomical muscle diagram highlighting '
        '$primaryText and $secondaryText '
        '${primaryList.length + secondaryList.length == 1 ? 'muscle' : 'muscles'}';
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final loader = MusclesSvgLoader(
      muscles: muscles,
      primaryColor: primaryColor,
      secondaryColor: secondaryColor,
      assetName: pixelated ? assetPath : frontBackAssetPath,
      assetBundle: DefaultAssetBundle.of(context),
    );

    return Semantics(
      container: true,
      image: true,
      excludeSemantics: true,
      label: semanticsLabel ?? _buildDefaultSemanticsLabel(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: sizes.mediaMaxHeight),
            child: AspectRatio(
              aspectRatio: 200 / 170,
              child: SvgPicture(
                loader,
                key: ValueKey(loader),
                fit: BoxFit.contain,
                semanticsLabel: 'Target muscles diagram',
              ),
            ),
          ),
          SizedBox(height: sizes.halfSpacing),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: sizes.spacing,
            runSpacing: sizes.quarterSpacing,
            children: [
              _LegendItem(color: primaryColor, label: primaryLegendLabel),
              _LegendItem(color: secondaryColor, label: secondaryLegendLabel),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendItem({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final sizes = context.appSizes;
    final indicatorSize = sizes.smallFontSize;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: indicatorSize,
          height: indicatorSize,
          decoration: BoxDecoration(
            color: color,
            border: Border.all(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
            ),
          ),
        ),
        SizedBox(width: sizes.thirdPadding),
        Text(label, style: TextStyle(fontSize: sizes.smallFontSize)),
      ],
    );
  }
}
