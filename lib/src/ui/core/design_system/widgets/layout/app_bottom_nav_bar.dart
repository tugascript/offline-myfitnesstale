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

import '../../tokens/build_context_tokens.dart';
import '../display/app_illustration.dart';

/// Item descriptor for [AppBottomNavBar].
@immutable
final class AppBottomNavItem {
  final String label;
  final String? svgAssetPath;
  final IconData? icon;
  final IconData? activeIcon;

  const AppBottomNavItem.svg({required this.label, required this.svgAssetPath})
    : icon = null,
      activeIcon = null;

  const AppBottomNavItem.icon({
    required this.label,
    required this.icon,
    this.activeIcon,
  }) : svgAssetPath = null;
}

/// Design-system bottom navigation bar wrapping Flutter's [BottomNavigationBar]
/// with a sharp square top active indicator bar and 2-state blueprint SVGs.
///
/// The optional [barKey] is forwarded directly to the inner
/// [BottomNavigationBar] so existing host and integration tests can keep
/// querying and casting the underlying widget by key.
class AppBottomNavBar extends StatelessWidget {
  final Key? barKey;
  final List<AppBottomNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  static const Duration _indicatorDuration = Duration(milliseconds: 220);

  const AppBottomNavBar({
    super.key,
    this.barKey,
    required this.items,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const SizedBox.shrink();
    }

    final sizes = context.appSizes;
    final colors = context.appColors;
    final textDirection = Directionality.of(context);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final safeIndex = currentIndex.clamp(0, items.length - 1);

    Widget buildIndicator(double animatedIndex) {
      return SizedBox(
        width: double.infinity,
        height: sizes.navIndicatorHeight,
        child: CustomPaint(
          painter: _NavIndicatorPainter(
            animatedIndex: animatedIndex,
            itemCount: items.length,
            indicatorColor: colors.primaryEmphasis,
            trackColor: colors.borderSubtle,
            textDirection: textDirection,
          ),
        ),
      );
    }

    final indicator = disableAnimations
        ? buildIndicator(safeIndex.toDouble())
        : TweenAnimationBuilder<double>(
            tween: Tween<double>(end: safeIndex.toDouble()),
            duration: _indicatorDuration,
            curve: Curves.easeOutCubic,
            builder: (_, animatedIndex, _) => buildIndicator(animatedIndex),
          );

    final navItems = [
      for (final item in items)
        BottomNavigationBarItem(
          label: item.label,
          icon: item.svgAssetPath != null
              ? AppIllustration.emblem(
                  assetPath: item.svgAssetPath!,
                  size: sizes.navIconSize,
                  accentColor: colors.textSubtle,
                  primaryStrokeColor: colors.textSubtle,
                  subtleStrokeColor: colors.textSubtle.withValues(alpha: 0.65),
                  excludeFromSemantics: true,
                )
              : Icon(item.icon, size: sizes.navIconSize),
          activeIcon: item.svgAssetPath != null
              ? AppIllustration.emblem(
                  assetPath: item.svgAssetPath!,
                  size: sizes.navIconSize,
                  accentColor: colors.primaryEmphasis,
                  primaryStrokeColor: colors.primaryEmphasis,
                  subtleStrokeColor: colors.primaryEmphasis.withValues(
                    alpha: 0.75,
                  ),
                  excludeFromSemantics: true,
                )
              : Icon(item.activeIcon ?? item.icon, size: sizes.navIconSize),
        ),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        indicator,
        BottomNavigationBar(
          key: barKey,
          currentIndex: safeIndex,
          onTap: onTap,
          type: BottomNavigationBarType.fixed,
          elevation: 0,
          backgroundColor: colors.surface,
          selectedItemColor: colors.primaryEmphasis,
          unselectedItemColor: colors.textSubtle,
          selectedFontSize: sizes.smallFontSize,
          unselectedFontSize: sizes.smallFontSize,
          items: navItems,
        ),
      ],
    );
  }
}

final class _NavIndicatorPainter extends CustomPainter {
  final double animatedIndex;
  final int itemCount;
  final Color indicatorColor;
  final Color trackColor;
  final TextDirection textDirection;

  const _NavIndicatorPainter({
    required this.animatedIndex,
    required this.itemCount,
    required this.indicatorColor,
    required this.trackColor,
    required this.textDirection,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0 || itemCount <= 0) return;

    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..color = trackColor,
    );

    final segmentWidth = size.width / itemCount;
    final left = textDirection == TextDirection.rtl
        ? size.width - (animatedIndex + 1) * segmentWidth
        : animatedIndex * segmentWidth;

    canvas.drawRect(
      Rect.fromLTWH(left, 0, segmentWidth, size.height),
      Paint()..color = indicatorColor,
    );
  }

  @override
  bool shouldRepaint(_NavIndicatorPainter oldDelegate) =>
      oldDelegate.animatedIndex != animatedIndex ||
      oldDelegate.itemCount != itemCount ||
      oldDelegate.indicatorColor != indicatorColor ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.textDirection != textDirection;
}
