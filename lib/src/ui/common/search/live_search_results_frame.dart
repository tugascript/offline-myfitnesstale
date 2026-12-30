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

import '../../core/design_system/design_system.dart';

/// Stable overlay wrapper for live-search list results.
///
/// Always keeps the exact same widget tree shape so inner `ListView` and
/// `ScrollController` instances are never unmounted when [isRefreshing] flips.
/// Must only be used in box-mode layouts (never inside slivers).
class LiveSearchResultsFrame extends StatelessWidget {
  final bool isRefreshing;
  final bool isStale;
  final bool hasItems;
  final Widget child;
  final Key? progressBarKey;
  final VoidCallback? onRetry;
  final Key? retryButtonKey;

  const LiveSearchResultsFrame({
    super.key,
    required this.isRefreshing,
    this.isStale = false,
    required this.hasItems,
    required this.child,
    this.progressBarKey,
    this.onRetry,
    this.retryButtonKey,
  });

  @override
  Widget build(BuildContext context) {
    final dim = (isRefreshing || isStale) && hasItems;
    final showBar = isRefreshing && hasItems;
    final showRetry = isStale && !isRefreshing && hasItems && onRetry != null;

    return Stack(
      fit: StackFit.passthrough,
      children: [
        IgnorePointer(
          ignoring: dim,
          child: Opacity(opacity: dim ? 0.55 : 1.0, child: child),
        ),
        if (showBar)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: RepaintBoundary(
              child: AppLinearProgressBar(key: progressBarKey, value: null),
            ),
          ),
        if (showRetry)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: ColoredBox(
              color: context.appColors.surface,
              child: AppCallout(
                tone: AppCalloutTone.danger,
                icon: Icons.error_outline,
                message: 'Could not refresh results.',
                action: Align(
                  alignment: Alignment.centerLeft,
                  child: AppTextButton(
                    key: retryButtonKey,
                    label: 'Retry',
                    icon: Icons.refresh,
                    isDense: true,
                    onPressed: onRetry,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
