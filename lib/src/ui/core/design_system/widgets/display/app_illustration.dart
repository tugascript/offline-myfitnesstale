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
import 'package:skeletonizer/skeletonizer.dart';

import '../../tokens/build_context_tokens.dart';
import 'themed_svg_loader.dart';

/// Renders a theme-adapted blueprint SVG asset via [ThemedSvgLoader].
///
/// Never renders an internal [Column] (including in placeholder/error builders)
/// so host layouts asserting single-column structures remain intact.
class AppIllustration extends StatelessWidget {
  final String assetPath;
  final double? width;
  final double? height;
  final Color? accentColor;
  final bool framed;
  final String? semanticsLabel;
  final bool excludeFromSemantics;
  final bool _isEmptyState;

  const AppIllustration.emblem({
    super.key,
    required this.assetPath,
    double? size,
    this.accentColor,
    this.framed = false,
    this.semanticsLabel,
    this.excludeFromSemantics = false,
  }) : width = size,
       height = size,
       _isEmptyState = false;

  const AppIllustration.emptyState({
    super.key,
    required this.assetPath,
    this.width,
    this.height,
    this.accentColor,
    this.semanticsLabel,
    this.excludeFromSemantics = false,
  }) : framed = false,
       _isEmptyState = true;

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    final resolvedWidth =
        width ??
        (_isEmptyState
            ? sizes.illustrationEmptyWidth
            : sizes.illustrationEmblemSize);
    final resolvedHeight =
        height ??
        (_isEmptyState
            ? sizes.illustrationEmptyHeight
            : sizes.illustrationEmblemSize);

    final loader = ThemedSvgLoader(
      assetName: assetPath,
      accentColor: accentColor ?? colors.primaryEmphasis,
      primaryStrokeColor: colors.textPrimary,
      subtleStrokeColor: colors.textSubtle,
      surfaceFillColor: colors.surfaceVariant,
    );

    Widget buildPlaceholder() => SizedBox(
      width: resolvedWidth,
      height: resolvedHeight,
      child: ColoredBox(color: colors.surfaceVariant),
    );

    final svg = SvgPicture(
      loader,
      key: ValueKey(loader),
      width: resolvedWidth,
      height: resolvedHeight,
      fit: BoxFit.contain,
      semanticsLabel: semanticsLabel,
      excludeFromSemantics: excludeFromSemantics || semanticsLabel == null,
      placeholderBuilder: (_) => buildPlaceholder(),
      errorBuilder: (_, exception, _) {
        debugPrint('Failed to load SVG illustration: $assetPath - $exception');
        return buildPlaceholder();
      },
    );

    final content = framed
        ? Container(
            width: resolvedWidth,
            height: resolvedHeight,
            padding: EdgeInsets.all(sizes.quarterPadding),
            decoration: BoxDecoration(
              color: colors.surfaceVariant,
              border: Border.all(color: colors.borderSubtle, width: 1),
            ),
            child: svg,
          )
        : svg;

    return Skeleton.replace(
      width: resolvedWidth,
      height: resolvedHeight,
      replacement: buildPlaceholder(),
      child: content,
    );
  }
}
