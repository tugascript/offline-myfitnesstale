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
import '../surfaces/app_card.dart';

/// Standard [Skeletonizer] wrapper for data-loading states.
class AppSkeleton extends StatelessWidget {
  final bool enabled;
  final Widget child;
  final bool ignoreContainers;

  const AppSkeleton({
    super.key,
    required this.enabled,
    required this.child,
    this.ignoreContainers = false,
  });

  /// Ready-made skeleton card list placeholder for initial list loading states
  /// (replaces bare centered `CircularProgressIndicator` placeholders).
  static Widget listPlaceholder({
    int itemCount = 5,
    EdgeInsetsGeometry? padding,
  }) {
    return _AppSkeletonListPlaceholder(itemCount: itemCount, padding: padding);
  }

  /// Ready-made sliver skeleton wrapper enforcing square text bone corners.
  static Widget sliver({
    Key? key,
    required bool enabled,
    required Widget sliver,
    bool ignoreContainers = false,
  }) {
    return SliverSkeletonizer(
      key: key,
      enabled: enabled,
      ignoreContainers: ignoreContainers,
      textBoneBorderRadius: const TextBoneBorderRadius(BorderRadius.zero),
      child: sliver,
    );
  }

  /// Ready-made skeleton detail placeholder for initial detail/edit loading.
  static Widget detailPlaceholder({
    EdgeInsetsGeometry? padding,
    bool scrollable = true,
  }) {
    return _AppSkeletonDetailPlaceholder(
      padding: padding,
      scrollable: scrollable,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Skeletonizer(
      enabled: enabled,
      ignoreContainers: ignoreContainers,
      textBoneBorderRadius: const TextBoneBorderRadius(BorderRadius.zero),
      child: child,
    );
  }
}

class _AppSkeletonListPlaceholder extends StatelessWidget {
  final int itemCount;
  final EdgeInsetsGeometry? padding;

  const _AppSkeletonListPlaceholder({required this.itemCount, this.padding});

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return AppSkeleton(
      enabled: true,
      child: ListView.separated(
        padding: padding ?? EdgeInsets.all(sizes.viewPadding),
        physics: const NeverScrollableScrollPhysics(),
        shrinkWrap: true,
        itemCount: itemCount,
        separatorBuilder: (_, _) => SizedBox(height: sizes.spacing),
        itemBuilder: (_, _) => AppCard(
          fullWidth: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Loading item title',
                style: TextStyle(
                  fontSize: sizes.subtitleFontSize,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: sizes.halfSpacing),
              Text(
                'Secondary metadata placeholder text',
                style: TextStyle(fontSize: sizes.fontSize),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppSkeletonDetailPlaceholder extends StatelessWidget {
  final EdgeInsetsGeometry? padding;
  final bool scrollable;

  const _AppSkeletonDetailPlaceholder({this.padding, this.scrollable = true});

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final resolvedPadding = padding ?? EdgeInsets.all(sizes.viewPadding);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          fullWidth: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Loading details title',
                style: TextStyle(
                  fontSize: sizes.titleFontSize,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: sizes.spacing),
              Text(
                'Placeholder details description line one',
                style: TextStyle(fontSize: sizes.fontSize),
              ),
              SizedBox(height: sizes.halfSpacing),
              Text(
                'Placeholder details description line two',
                style: TextStyle(fontSize: sizes.fontSize),
              ),
            ],
          ),
        ),
        SizedBox(height: sizes.betweenSpacing),
        AppCard(
          fullWidth: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Section heading',
                style: TextStyle(
                  fontSize: sizes.subtitleFontSize,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: sizes.spacing),
              Text(
                'Placeholder row content',
                style: TextStyle(fontSize: sizes.fontSize),
              ),
              SizedBox(height: sizes.halfSpacing),
              Text(
                'Additional placeholder row content',
                style: TextStyle(fontSize: sizes.fontSize),
              ),
            ],
          ),
        ),
      ],
    );

    return AppSkeleton(
      enabled: true,
      child: scrollable
          ? SingleChildScrollView(padding: resolvedPadding, child: content)
          : Padding(padding: resolvedPadding, child: content),
    );
  }
}
