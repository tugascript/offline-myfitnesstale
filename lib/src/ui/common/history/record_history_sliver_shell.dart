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

/// Returns `true` when [controller] is attached, scrollable, and scrolled to
/// at least [threshold] of its `maxScrollExtent`.
bool isNearScrollBottom(
  ScrollController? controller, {
  double threshold = 0.9,
}) {
  if (controller == null || !controller.hasClients) return false;
  final position = controller.position;
  return position.maxScrollExtent > 0 &&
      position.pixels >= position.maxScrollExtent * threshold;
}

/// Shared `SliverMainAxisGroup` wrapper combining a history [headerSliver]
/// with one or more state-resolved [bodySlivers] (error, loading skeleton,
/// empty state, chart, or paginated list + footer).
class RecordHistorySliverShell extends StatelessWidget {
  final Widget headerSliver;
  final List<Widget> bodySlivers;
  final double bottomClearance;

  const RecordHistorySliverShell({
    super.key,
    required this.headerSliver,
    required this.bodySlivers,
    this.bottomClearance = 0,
  });

  /// Centers an empty-state [child] in remaining viewport when [fillRemaining]
  /// is `true` (keeping [bottomClearance] inside `SliverFillRemaining` so
  /// `maxScrollExtent` stays `0.0`), or renders it inline otherwise.
  factory RecordHistorySliverShell.empty({
    Key? key,
    required Widget headerSliver,
    required Widget child,
    bool fillRemaining = true,
    double bottomClearance = 0,
  }) {
    if (fillRemaining) {
      return RecordHistorySliverShell(
        key: key,
        headerSliver: headerSliver,
        bodySlivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: EdgeInsets.only(bottom: bottomClearance),
              child: child,
            ),
          ),
        ],
      );
    }
    return RecordHistorySliverShell(
      key: key,
      headerSliver: headerSliver,
      bodySlivers: [SliverToBoxAdapter(child: child)],
      bottomClearance: bottomClearance,
    );
  }

  /// Convenience factory for the standard compact blueprint empty-history state.
  factory RecordHistorySliverShell.emptyHistory({
    Key? key,
    required Widget headerSliver,
    String message = 'Empty history',
    String? subtitle,
    String assetPath = 'assets/svgs/empty_states/empty_history.svg',
    bool fillRemaining = true,
    double bottomClearance = 0,
  }) {
    return RecordHistorySliverShell.empty(
      key: key,
      headerSliver: headerSliver,
      fillRemaining: fillRemaining,
      bottomClearance: bottomClearance,
      child: AppEmptyState.list(
        message: message,
        subtitle: subtitle,
        scrollable: !fillRemaining,
        illustration: AppIllustration.compactEmptyState(assetPath: assetPath),
      ),
    );
  }

  /// Renders a standardized [AppErrorState] inside an [AppCard] below
  /// [headerSliver].
  factory RecordHistorySliverShell.error({
    Key? key,
    required Widget headerSliver,
    required String title,
    String? description,
    Key? retryButtonKey,
    VoidCallback? onRetry,
    EdgeInsetsGeometry? cardPadding,
    double bottomClearance = 0,
  }) {
    return RecordHistorySliverShell(
      key: key,
      headerSliver: headerSliver,
      bottomClearance: bottomClearance,
      bodySlivers: [
        SliverToBoxAdapter(
          child: AppCard(
            fullWidth: true,
            padding: cardPadding,
            child: AppErrorState(
              title: title,
              description: description,
              actionLabel: onRetry != null ? 'Retry' : null,
              actionIcon: Icons.refresh,
              actionButtonKey: retryButtonKey,
              onAction: onRetry,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return SliverMainAxisGroup(
      slivers: [
        headerSliver,
        ...bodySlivers,
        if (bottomClearance > 0)
          SliverToBoxAdapter(child: SizedBox(height: bottomClearance)),
      ],
    );
  }
}
