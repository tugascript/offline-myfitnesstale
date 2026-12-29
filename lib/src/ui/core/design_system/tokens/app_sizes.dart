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

import 'package:flutter/widgets.dart';

enum AppScreenSize {
  xl(1536),
  lg(1200),
  md(900),
  sm(600),
  xs(0);

  final int minWidth;

  const AppScreenSize(this.minWidth);

  static AppScreenSize fromWidth(double width) {
    if (width >= xl.minWidth) return xl;
    if (width >= lg.minWidth) return lg;
    if (width >= md.minWidth) return md;
    if (width >= sm.minWidth) return sm;
    return xs;
  }
}

@immutable
final class AppBreakPoint {
  final double width;
  final double height;

  const AppBreakPoint(this.width, this.height);

  factory AppBreakPoint.fromContext(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return AppBreakPoint(size.width, size.height);
  }

  bool get isAtLeastSm => width >= AppScreenSize.sm.minWidth;
  bool get isAtLeastMd => width >= AppScreenSize.md.minWidth;
  bool get isAtLeastLg => width >= AppScreenSize.lg.minWidth;
  bool get isAtLeastXl => width >= AppScreenSize.xl.minWidth;

  AppScreenSize get screenSize => AppScreenSize.fromWidth(width);
}

/// Responsive layout, spacing, typography, and icon scale tokens.
///
/// Access through `context.appSizes`. Resolves automatically from
/// [AppSizesScope] if present, or falls back to [AppBreakPoint.fromContext].
@immutable
final class AppSizes {
  final double padding;
  final double viewPadding;
  final double spacing;
  final double margins;
  final double titleFontSize;
  final double subtitleFontSize;
  final double fontSize;
  final double smallFontSize;
  final double inputSpacing;
  final double buttonSize;
  final double buttonIconSize;
  final double elevation;

  const AppSizes({
    required this.padding,
    required this.viewPadding,
    required this.spacing,
    required this.margins,
    required this.titleFontSize,
    required this.subtitleFontSize,
    required this.fontSize,
    required this.smallFontSize,
    required this.inputSpacing,
    required this.buttonSize,
    required this.buttonIconSize,
    required this.elevation,
  });

  static const double _basePadding = 16;
  static const double _baseViewPadding = 10;
  static const double _baseSpacing = 14;
  static const double _baseMargins = 10;
  static const double _baseTitleFontSize = 26;
  static const double _baseSubtitleFontSize = 18;
  static const double _baseFontSize = 16;
  static const double _baseSmallFontSize = 13;
  static const double _baseInputSpacing = 15;
  static const double _baseButtonSize = 65;
  static const double _baseButtonIconSize = 25;
  static const double _baseElevation = 2;

  static const AppSizes xs = AppSizes._byRatio(0.8);
  static const AppSizes sm = AppSizes._byRatio(0.9);
  static const AppSizes md = AppSizes._byRatio(1.0);
  static const AppSizes lg = AppSizes._byRatio(1.1);
  static const AppSizes xl = AppSizes._byRatio(1.2);

  const AppSizes._byRatio(double ratio)
    : padding = _basePadding * ratio,
      viewPadding = _baseViewPadding * ratio,
      spacing = _baseSpacing * ratio,
      margins = _baseMargins * ratio,
      titleFontSize = _baseTitleFontSize * ratio,
      subtitleFontSize = _baseSubtitleFontSize * ratio,
      fontSize = _baseFontSize * ratio,
      smallFontSize = _baseSmallFontSize * ratio,
      inputSpacing = _baseInputSpacing * ratio,
      buttonSize = _baseButtonSize * ratio,
      buttonIconSize = _baseButtonIconSize * ratio,
      elevation = _baseElevation * ratio;

  static AppSizes forScreenSize(AppScreenSize screenSize) {
    return switch (screenSize) {
      AppScreenSize.xl => xl,
      AppScreenSize.lg => lg,
      AppScreenSize.md => md,
      AppScreenSize.sm => sm,
      AppScreenSize.xs => xs,
    };
  }

  static AppSizes forWidth(double width) =>
      forScreenSize(AppScreenSize.fromWidth(width));

  static AppSizes of(BuildContext context) {
    final scoped = context
        .dependOnInheritedWidgetOfExactType<AppSizesScope>()
        ?.sizes;
    if (scoped != null) {
      return scoped;
    }
    return forWidth(MediaQuery.sizeOf(context).width);
  }

  // Padding scale
  double get eighthPadding => padding / 8;
  double get quarterPadding => padding / 4;
  double get thirdPadding => padding / 3;
  double get halfPadding => padding / 2;
  double get doublePadding => padding * 2;

  // Spacing scale
  double get quarterSpacing => spacing / 4;
  double get halfSpacing => spacing / 2;
  double get betweenSpacing => spacing * 1.25;
  double get doubleSpacing => spacing * 2;

  // Typography scale
  double get mediumSmallFontSize => smallFontSize * 1.2;
  double get sectionTitleFontSize => fontSize * 1.3125;
  double get mainTitleFontSize => titleFontSize * 1.25;
  double get doubleTitleFontSize => titleFontSize * 2;

  // Canonical 6-step semantic icon scale
  double get iconXs => smallFontSize * 1.15;
  double get iconSm => fontSize * 1.2;
  double get iconMd => buttonIconSize;
  double get iconLg => buttonIconSize * 1.2;
  double get iconXl => buttonIconSize * 2.5;
  double get iconHero => buttonIconSize * 4;

  // Complementary text-paired icon sizes (preserve exact visual proportions)
  double get titleIconSize => titleFontSize * 1.15;
  double get sectionTitleIconSize => sectionTitleFontSize * 1.15;
  double get subtitleIconSize => subtitleFontSize * 1.15;
  double get bodyIconSize => fontSize * 1.15;
  double get compactIconSize => buttonIconSize * 0.75;

  // Layout constraints
  double get formFieldMinWidth => fontSize * 12;
  double get modalMaxWidth => buttonSize * 8;
  double get mediaMaxHeight => buttonSize * 5;
  double get progressBarHeight => spacing * 0.45;
  double get switchThumbSize => fontSize * 1.5;
  double get settingsLabelWidth => subtitleFontSize * 9.5;
  double get chartAxisNameSize => padding * 1.75;
  double get chartBottomReservedSize => padding * 2;
  double get chartLeftReservedSize => padding * 2.5;
  double get thumbnailSize => buttonSize * 0.85;
  double get compactThumbnailSize => buttonSize * 0.72;
  double get illustrationEmblemSize => buttonIconSize * 2.0;
  double get illustrationEmptyWidth => buttonSize * 2.4;
  double get illustrationEmptyHeight => illustrationEmptyWidth * 0.625;
  double get illustrationCompactEmptyWidth => buttonSize * 1.4;
  double get illustrationCompactEmptyHeight =>
      illustrationCompactEmptyWidth * 0.625;
  double get navIconSize => buttonIconSize * 1.04;
  double get navIndicatorHeight => padding * 0.125;
  double get segmentedGaugeHeight => spacing * 0.75;
  double get ratioBarHeight => spacing * 0.5;
  double get waterGaugeHeight => spacing * 1.6;
  double get accentBarWidth => padding * 0.2;
  double get gaugeGap => spacing * 0.14;
  double get gaugeBorderWidth => padding * 0.0625;
  double get legendSwatchSize => smallFontSize * 0.65;

  double get minTapTarget {
    final scaled = buttonSize * 0.75;
    return scaled < 48 ? 48 : scaled;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppSizes &&
        other.padding == padding &&
        other.viewPadding == viewPadding &&
        other.spacing == spacing &&
        other.margins == margins &&
        other.titleFontSize == titleFontSize &&
        other.subtitleFontSize == subtitleFontSize &&
        other.fontSize == fontSize &&
        other.smallFontSize == smallFontSize &&
        other.inputSpacing == inputSpacing &&
        other.buttonSize == buttonSize &&
        other.buttonIconSize == buttonIconSize &&
        other.elevation == elevation;
  }

  @override
  int get hashCode => Object.hash(
    padding,
    viewPadding,
    spacing,
    margins,
    titleFontSize,
    subtitleFontSize,
    fontSize,
    smallFontSize,
    inputSpacing,
    buttonSize,
    buttonIconSize,
    elevation,
  );
}

@immutable
final class AppBarTokens {
  final double height;
  final double titleFontSize;
  final double iconSize;
  final double backButtonSize;

  const AppBarTokens({
    required this.height,
    required this.titleFontSize,
    required this.iconSize,
    required this.backButtonSize,
  });

  const AppBarTokens._byRatio(double ratio)
    : height = 65.0 * ratio,
      titleFontSize = 25.0 * ratio,
      iconSize = 50.0 * ratio,
      backButtonSize = 24.0 * ratio;

  static const AppBarTokens xs = AppBarTokens._byRatio(0.75);
  static const AppBarTokens sm = AppBarTokens._byRatio(0.9);
  static const AppBarTokens md = AppBarTokens._byRatio(1.0);
  static const AppBarTokens lg = AppBarTokens._byRatio(1.15);
  static const AppBarTokens xl = AppBarTokens._byRatio(1.3);

  static AppBarTokens forScreenSize(AppScreenSize screenSize) {
    return switch (screenSize) {
      AppScreenSize.xl => xl,
      AppScreenSize.lg => lg,
      AppScreenSize.md => md,
      AppScreenSize.sm => sm,
      AppScreenSize.xs => xs,
    };
  }

  static AppBarTokens forWidth(double width) =>
      forScreenSize(AppScreenSize.fromWidth(width));

  static AppBarTokens of(BuildContext context) {
    final scoped = context
        .dependOnInheritedWidgetOfExactType<AppSizesScope>()
        ?.appBarTokens;
    if (scoped != null) {
      return scoped;
    }
    return forWidth(MediaQuery.sizeOf(context).width);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppBarTokens &&
        other.height == height &&
        other.titleFontSize == titleFontSize &&
        other.iconSize == iconSize &&
        other.backButtonSize == backButtonSize;
  }

  @override
  int get hashCode =>
      Object.hash(height, titleFontSize, iconSize, backButtonSize);
}

/// [InheritedWidget] providing [AppSizes] (and optional [AppBarTokens]) to a
/// subtree so leaf widgets rebuild only when the active breakpoint changes.
class AppSizesScope extends InheritedWidget {
  final AppSizes sizes;
  final AppBarTokens? appBarTokens;

  const AppSizesScope({
    super.key,
    required this.sizes,
    this.appBarTokens,
    required super.child,
  });

  @override
  bool updateShouldNotify(AppSizesScope oldWidget) =>
      sizes != oldWidget.sizes || appBarTokens != oldWidget.appBarTokens;
}
