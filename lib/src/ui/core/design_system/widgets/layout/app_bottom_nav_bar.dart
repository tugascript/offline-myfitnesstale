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

import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../tokens/app_colors.dart';
import '../../tokens/build_context_tokens.dart';
import '../display/app_illustration.dart';
import '../display/themed_svg_loader.dart';

/// Item descriptor for [AppBottomNavBar].
@immutable
final class AppBottomNavItem {
  final String label;
  final String svgAssetPath;

  const AppBottomNavItem.svg({required this.label, required this.svgAssetPath});
}

/// Design-system bottom navigation bar wrapping Flutter's [BottomNavigationBar]
/// with a sharp square top active indicator bar and 2-state blueprint SVGs.
///
/// The optional [barKey] is forwarded directly to the inner
/// [BottomNavigationBar] so existing host and integration tests can keep
/// querying and casting the underlying widget by key.
class AppBottomNavBar extends StatefulWidget {
  final Key? barKey;
  final List<AppBottomNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  static const Duration _indicatorDuration = Duration(milliseconds: 220);
  static const double _inactiveSubtleAlpha = 0.65;
  static const double _activeSubtleAlpha = 0.75;

  const AppBottomNavBar({
    super.key,
    this.barKey,
    required this.items,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  State<AppBottomNavBar> createState() => _AppBottomNavBarState();
}

class _AppBottomNavBarState extends State<AppBottomNavBar> {
  String _itemsKey = '';
  (Color, Color, Color, String)? _lastWarmSignature;
  bool _warmScheduled = false;

  String _computeItemsKey(List<AppBottomNavItem> items) =>
      items.map((item) => item.svgAssetPath).join('|');

  (Color, Color, Color, String) _warmSignature(AppColorsExtension colors) => (
    colors.primaryEmphasis,
    colors.textSubtle,
    colors.surfaceVariant,
    _itemsKey,
  );

  void _preWarmIcon(
    String assetPath, {
    required Color color,
    required double subtleAlpha,
    required Color surfaceFillColor,
  }) {
    final loader = ThemedSvgLoader(
      assetName: assetPath,
      accentColor: color,
      primaryStrokeColor: color,
      subtleStrokeColor: color.withValues(alpha: subtleAlpha),
      surfaceFillColor: surfaceFillColor,
    );
    unawaited(
      loader
          .loadBytes(context)
          .catchError((Object _, StackTrace _) => ByteData(0)),
    );
  }

  void _schedulePreWarm() {
    if (widget.items.length < 2) return;
    final signature = _warmSignature(context.appColors);
    if (_lastWarmSignature == signature || _warmScheduled) return;
    _warmScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _warmScheduled = false;
      if (!mounted || widget.items.length < 2) return;
      final latestColors = context.appColors;
      _lastWarmSignature = _warmSignature(latestColors);
      final safeIndex = widget.currentIndex.clamp(0, widget.items.length - 1);
      for (var i = 0; i < widget.items.length; i++) {
        final assetPath = widget.items[i].svgAssetPath;
        if (i == safeIndex) {
          _preWarmIcon(
            assetPath,
            color: latestColors.textSubtle,
            subtleAlpha: AppBottomNavBar._inactiveSubtleAlpha,
            surfaceFillColor: latestColors.surfaceVariant,
          );
        } else {
          _preWarmIcon(
            assetPath,
            color: latestColors.primaryEmphasis,
            subtleAlpha: AppBottomNavBar._activeSubtleAlpha,
            surfaceFillColor: latestColors.surfaceVariant,
          );
        }
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _itemsKey = _computeItemsKey(widget.items);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _schedulePreWarm();
  }

  @override
  void didUpdateWidget(AppBottomNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.items, widget.items)) {
      _itemsKey = _computeItemsKey(widget.items);
      _schedulePreWarm();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.length < 2) {
      return const SizedBox.shrink();
    }

    final sizes = context.appSizes;
    final colors = context.appColors;
    final textDirection = Directionality.of(context);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final safeIndex = widget.currentIndex.clamp(0, widget.items.length - 1);

    Widget buildIndicator(double animatedIndex) {
      return RepaintBoundary(
        child: SizedBox(
          width: double.infinity,
          height: sizes.navIndicatorHeight,
          child: CustomPaint(
            painter: _NavIndicatorPainter(
              animatedIndex: animatedIndex,
              itemCount: widget.items.length,
              indicatorColor: colors.primaryEmphasis,
              trackColor: colors.borderSubtle,
              textDirection: textDirection,
            ),
          ),
        ),
      );
    }

    Widget buildSvgIcon(
      String assetPath, {
      required Color color,
      required double subtleAlpha,
    }) {
      return AppIllustration.emblem(
        assetPath: assetPath,
        size: sizes.navIconSize,
        accentColor: color,
        primaryStrokeColor: color,
        subtleStrokeColor: color.withValues(alpha: subtleAlpha),
        excludeFromSemantics: true,
        enableSkeletonReplace: false,
      );
    }

    final indicator = disableAnimations
        ? buildIndicator(safeIndex.toDouble())
        : TweenAnimationBuilder<double>(
            tween: Tween<double>(end: safeIndex.toDouble()),
            duration: AppBottomNavBar._indicatorDuration,
            curve: Curves.easeOutCubic,
            builder: (_, animatedIndex, _) => buildIndicator(animatedIndex),
          );

    final navItems = [
      for (final item in widget.items)
        BottomNavigationBarItem(
          label: item.label,
          icon: buildSvgIcon(
            item.svgAssetPath,
            color: colors.textSubtle,
            subtleAlpha: AppBottomNavBar._inactiveSubtleAlpha,
          ),
          activeIcon: buildSvgIcon(
            item.svgAssetPath,
            color: colors.primaryEmphasis,
            subtleAlpha: AppBottomNavBar._activeSubtleAlpha,
          ),
        ),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        indicator,
        BottomNavigationBar(
          key: widget.barKey,
          currentIndex: safeIndex,
          onTap: widget.onTap,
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
