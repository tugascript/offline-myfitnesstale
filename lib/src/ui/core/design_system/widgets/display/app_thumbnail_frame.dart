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

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../../tokens/build_context_tokens.dart';

/// Square bordered thumbnail container (`BorderRadius.zero`) for list cards
/// and compact media slots. Automatically compacts when OS text scale >= 1.5x.
class AppThumbnailFrame extends StatelessWidget {
  final Widget child;
  final bool compact;
  final double? size;
  final Color? backgroundColor;
  final Color? borderColor;

  const AppThumbnailFrame({
    super.key,
    required this.child,
    this.compact = false,
    this.size,
    this.backgroundColor,
    this.borderColor,
  });

  /// Resolves the outer square dimension of [AppThumbnailFrame] for [context].
  static double resolveSize(
    BuildContext context, {
    bool compact = false,
    double? size,
  }) {
    if (size != null) return size;
    final sizes = context.appSizes;
    final useCompact =
        compact || MediaQuery.textScalerOf(context).scale(1) >= 1.5;
    return useCompact ? sizes.compactThumbnailSize : sizes.thumbnailSize;
  }

  /// Resolves the inner usable square dimension inside the 1px border and
  /// optional [padding] without requiring a `LayoutBuilder`.
  static double resolveInnerSize(
    BuildContext context, {
    bool compact = false,
    double? size,
    double padding = 0,
  }) {
    final resolved = resolveSize(context, compact: compact, size: size);
    return math.max(0.0, resolved - 2.0 - (padding * 2.0));
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final resolvedSize = resolveSize(context, compact: compact, size: size);
    final resolvedBg = backgroundColor ?? colors.surfaceVariant;
    final resolvedBorder = borderColor ?? colors.border;

    return Skeleton.replace(
      width: resolvedSize,
      height: resolvedSize,
      replacement: SizedBox(
        width: resolvedSize,
        height: resolvedSize,
        child: ColoredBox(color: colors.surfaceVariant),
      ),
      child: SizedBox.square(
        dimension: resolvedSize,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: resolvedBg,
            border: Border.all(color: resolvedBorder, width: 1),
          ),
          child: ClipRect(child: child),
        ),
      ),
    );
  }
}
