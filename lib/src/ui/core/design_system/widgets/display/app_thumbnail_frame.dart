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
import 'package:skeletonizer/skeletonizer.dart';

import '../../tokens/build_context_tokens.dart';

/// Square bordered thumbnail container (`BorderRadius.zero`) for list cards
/// and compact media slots. Automatically compacts when OS text scale >= 1.5x.
class AppThumbnailFrame extends StatelessWidget {
  final Widget child;
  final bool compact;
  final double? size;

  const AppThumbnailFrame({
    super.key,
    required this.child,
    this.compact = false,
    this.size,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final useCompact =
        compact || MediaQuery.textScalerOf(context).scale(1) >= 1.5;
    final resolvedSize =
        size ?? (useCompact ? sizes.compactThumbnailSize : sizes.thumbnailSize);

    return Skeleton.replace(
      width: resolvedSize,
      height: resolvedSize,
      replacement: SizedBox(
        width: resolvedSize,
        height: resolvedSize,
        child: ColoredBox(color: colors.surfaceVariant),
      ),
      child: Container(
        width: resolvedSize,
        height: resolvedSize,
        clipBehavior: Clip.hardEdge,
        decoration: BoxDecoration(
          color: colors.surfaceVariant,
          border: Border.all(color: colors.borderSubtle, width: 1),
        ),
        child: child,
      ),
    );
  }
}
