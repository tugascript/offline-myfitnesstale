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

import '../../tokens/build_context_tokens.dart';

class AppIcon extends StatelessWidget {
  final double? size;

  const AppIcon({super.key, this.size});

  @override
  Widget build(BuildContext context) {
    final resolvedSize = size ?? context.appBarTokens.iconSize;
    final theme = context.appTheme;
    final isLightTheme = theme.brightness == Brightness.light;
    final iconPath = 'assets/icons/icon_${isLightTheme ? 'light' : 'dark'}.svg';

    Widget buildFallback() {
      return Container(
        width: resolvedSize,
        height: resolvedSize,
        color: theme.primaryColor.withValues(alpha: 0.1),
        child: Icon(
          Icons.fitness_center,
          size: resolvedSize * 0.6,
          color: theme.primaryColor,
        ),
      );
    }

    return SvgPicture.asset(
      iconPath,
      height: resolvedSize,
      width: resolvedSize,
      fit: BoxFit.contain,
      placeholderBuilder: (_) => buildFallback(),
      errorBuilder: (_, exception, _) {
        debugPrint('Failed to load SVG icon: $iconPath - $exception');
        return buildFallback();
      },
    );
  }
}
