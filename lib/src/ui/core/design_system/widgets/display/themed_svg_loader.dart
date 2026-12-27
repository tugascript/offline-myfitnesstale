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

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// [SvgAssetLoader] that dynamically substitutes the 4 fixed blueprint SVG
/// placeholder hex tokens (`#FF6B00`, `#111111`, `#777777`, `#E5E5E5`) with
/// runtime colors via [ColorMapper].
///
/// Stores primitive [Color] values (never `AppColorsExtension`) and implements
/// value equality on both the loader and its [_ThemedColorMapper] so
/// `flutter_svg`'s cache isolates Light/Dark themes and accent overrides.
@immutable
class ThemedSvgLoader extends SvgAssetLoader {
  static const int accentTokenRgb = 0xFF6B00;
  static const int primaryStrokeTokenRgb = 0x111111;
  static const int subtleStrokeTokenRgb = 0x777777;
  static const int surfaceFillTokenRgb = 0xE5E5E5;

  final Color accentColor;
  final Color primaryStrokeColor;
  final Color subtleStrokeColor;
  final Color surfaceFillColor;

  ThemedSvgLoader({
    required String assetName,
    required this.accentColor,
    required this.primaryStrokeColor,
    required this.subtleStrokeColor,
    required this.surfaceFillColor,
    AssetBundle? assetBundle,
    String? packageName,
  }) : super(
         assetName,
         assetBundle: assetBundle,
         packageName: packageName,
         colorMapper: _ThemedColorMapper(
           accentColor: accentColor,
           primaryStrokeColor: primaryStrokeColor,
           subtleStrokeColor: subtleStrokeColor,
           surfaceFillColor: surfaceFillColor,
         ),
       );

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ThemedSvgLoader &&
        other.assetName == assetName &&
        other.packageName == packageName &&
        other.assetBundle == assetBundle &&
        other.accentColor == accentColor &&
        other.primaryStrokeColor == primaryStrokeColor &&
        other.subtleStrokeColor == subtleStrokeColor &&
        other.surfaceFillColor == surfaceFillColor;
  }

  @override
  int get hashCode => Object.hash(
    assetName,
    packageName,
    assetBundle,
    accentColor,
    primaryStrokeColor,
    subtleStrokeColor,
    surfaceFillColor,
  );
}

@immutable
final class _ThemedColorMapper extends ColorMapper {
  final Color accentColor;
  final Color primaryStrokeColor;
  final Color subtleStrokeColor;
  final Color surfaceFillColor;

  const _ThemedColorMapper({
    required this.accentColor,
    required this.primaryStrokeColor,
    required this.subtleStrokeColor,
    required this.surfaceFillColor,
  });

  @override
  Color substitute(
    String? id,
    String elementName,
    String attributeName,
    Color color,
  ) {
    final rgb = color.toARGB32() & 0x00FFFFFF;
    final replacement = switch (rgb) {
      ThemedSvgLoader.accentTokenRgb => accentColor,
      ThemedSvgLoader.primaryStrokeTokenRgb => primaryStrokeColor,
      ThemedSvgLoader.subtleStrokeTokenRgb => subtleStrokeColor,
      ThemedSvgLoader.surfaceFillTokenRgb => surfaceFillColor,
      _ => null,
    };
    if (replacement == null) return color;
    return replacement.withValues(alpha: color.a);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is _ThemedColorMapper &&
        other.accentColor == accentColor &&
        other.primaryStrokeColor == primaryStrokeColor &&
        other.subtleStrokeColor == subtleStrokeColor &&
        other.surfaceFillColor == surfaceFillColor;
  }

  @override
  int get hashCode => Object.hash(
    accentColor,
    primaryStrokeColor,
    subtleStrokeColor,
    surfaceFillColor,
  );
}
