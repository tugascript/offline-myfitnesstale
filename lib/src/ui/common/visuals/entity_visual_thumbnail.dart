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

import '../../../data/repositories/core/dtos/picture_dto.dart';
import '../../core/design_system/design_system.dart';
import '../media/app_picture.dart';
import '../media/entity_thumbnail.dart';

/// Internal shared wrapper unifying offline-photo [EntityThumbnail] and
/// framed blueprint SVG fallbacks across domain list-card thumbnails.
///
/// Defers fallback widget and resolver evaluation on photo-backed cards via
/// [EntityThumbnail.errorFallbackBuilder] and avoids duplicate
/// `Skeleton.replace` / `ColoredBox` / `MediaQuery.textScalerOf` lookups.
class EntityVisualThumbnail extends StatelessWidget {
  final PictureDto? picture;
  final WidgetBuilder? fallbackBuilder;
  final String Function()? resolveAssetPath;
  final Color? accentColor;

  const EntityVisualThumbnail({
    super.key,
    this.picture,
    required this.fallbackBuilder,
  }) : resolveAssetPath = null,
       accentColor = null;

  const EntityVisualThumbnail.emblem({
    super.key,
    this.picture,
    required this.resolveAssetPath,
    this.accentColor,
  }) : fallbackBuilder = null;

  static String _constPath(String path) => path;

  factory EntityVisualThumbnail.asset({
    Key? key,
    PictureDto? picture,
    required String assetPath,
    Color? accentColor,
  }) => EntityVisualThumbnail.emblem(
    key: key,
    picture: picture,
    resolveAssetPath: () => _constPath(assetPath),
    accentColor: accentColor,
  );

  @override
  Widget build(BuildContext context) {
    if (AppPicture.hasOfflinePicture(picture)) {
      return EntityThumbnail(
        picture: picture!,
        errorFallbackBuilder: (ctx) => ColoredBox(
          color: ctx.appColors.surface,
          child:
              fallbackBuilder?.call(ctx) ??
              _buildEmblem(ctx, AppThumbnailFrame.resolveSize(ctx)),
        ),
      );
    }

    final frameSize = AppThumbnailFrame.resolveSize(context);
    return AppThumbnailFrame(
      size: frameSize,
      backgroundColor: context.appColors.surface,
      child: fallbackBuilder?.call(context) ?? _buildEmblem(context, frameSize),
    );
  }

  Widget _buildEmblem(BuildContext context, double frameSize) {
    final padding = context.appSizes.eighthPadding;
    final innerSize = math.max(0.0, frameSize - 2.0 - (padding * 2.0));
    return Padding(
      padding: EdgeInsets.all(padding),
      child: AppIllustration.emblem(
        assetPath: resolveAssetPath!(),
        size: innerSize,
        accentColor: accentColor,
        excludeFromSemantics: true,
        enableSkeletonReplace: false,
      ),
    );
  }
}
