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
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../../tokens/build_context_tokens.dart';
import 'themed_svg_loader.dart';

enum _IllustrationVariant { emblem, emptyState, compactEmptyState }

/// Renders a theme-adapted blueprint SVG asset via [ThemedSvgLoader].
///
/// Never renders an internal [Column] (including in placeholder/error builders)
/// so host layouts asserting single-column structures remain intact.
class AppIllustration extends StatelessWidget {
  final String assetPath;
  final double? width;
  final double? height;
  final Color? accentColor;
  final Color? primaryStrokeColor;
  final Color? subtleStrokeColor;
  final String? semanticsLabel;
  final bool excludeFromSemantics;
  final bool enableSkeletonReplace;
  final _IllustrationVariant _variant;

  const AppIllustration.emblem({
    super.key,
    required this.assetPath,
    double? size,
    this.accentColor,
    this.primaryStrokeColor,
    this.subtleStrokeColor,
    this.semanticsLabel,
    this.excludeFromSemantics = false,
    this.enableSkeletonReplace = true,
  }) : width = size,
       height = size,
       _variant = _IllustrationVariant.emblem;

  const AppIllustration.emptyState({
    super.key,
    required this.assetPath,
    this.width,
    this.height,
    this.accentColor,
    this.primaryStrokeColor,
    this.subtleStrokeColor,
    this.semanticsLabel,
    this.excludeFromSemantics = false,
    this.enableSkeletonReplace = true,
  }) : _variant = _IllustrationVariant.emptyState;

  const AppIllustration.compactEmptyState({
    super.key,
    required this.assetPath,
    this.width,
    this.height,
    this.accentColor,
    this.primaryStrokeColor,
    this.subtleStrokeColor,
    this.semanticsLabel,
    this.excludeFromSemantics = false,
    this.enableSkeletonReplace = true,
  }) : _variant = _IllustrationVariant.compactEmptyState;

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    final resolvedWidth =
        width ??
        switch (_variant) {
          _IllustrationVariant.emblem => sizes.illustrationEmblemSize,
          _IllustrationVariant.emptyState => sizes.illustrationEmptyWidth,
          _IllustrationVariant.compactEmptyState =>
            sizes.illustrationCompactEmptyWidth,
        };
    final resolvedHeight =
        height ??
        switch (_variant) {
          _IllustrationVariant.emblem => sizes.illustrationEmblemSize,
          _IllustrationVariant.emptyState => sizes.illustrationEmptyHeight,
          _IllustrationVariant.compactEmptyState =>
            sizes.illustrationCompactEmptyHeight,
        };

    final isCompact = _variant == _IllustrationVariant.compactEmptyState;
    final loader = ThemedSvgLoader(
      assetName: assetPath,
      accentColor:
          accentColor ??
          (isCompact ? colors.textSubtle : colors.primaryEmphasis),
      primaryStrokeColor:
          primaryStrokeColor ??
          (isCompact ? colors.textSubtle : colors.textPrimary),
      subtleStrokeColor:
          subtleStrokeColor ??
          (isCompact
              ? colors.textSubtle.withValues(alpha: 0.55)
              : colors.textSubtle),
      surfaceFillColor: colors.surfaceVariant,
    );

    Widget buildPlaceholder() => SizedBox(
      width: resolvedWidth,
      height: resolvedHeight,
      child: ColoredBox(color: colors.surfaceVariant),
    );

    final svg = SvgPicture(
      loader,
      width: resolvedWidth,
      height: resolvedHeight,
      fit: BoxFit.contain,
      semanticsLabel: semanticsLabel,
      excludeFromSemantics: excludeFromSemantics || semanticsLabel == null,
      placeholderBuilder: (_) => buildPlaceholder(),
      errorBuilder: (_, exception, stackTrace) {
        Logger('AppIllustration').warning(
          'Failed to load SVG illustration: $assetPath',
          exception,
          stackTrace,
        );
        return buildPlaceholder();
      },
    );

    if (!enableSkeletonReplace) return svg;

    return Skeleton.replace(
      width: resolvedWidth,
      height: resolvedHeight,
      replacement: buildPlaceholder(),
      child: svg,
    );
  }
}
