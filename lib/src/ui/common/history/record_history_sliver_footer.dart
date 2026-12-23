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

/// Shared sliver footer for paginated record histories displaying either a
/// loading-more skeleton, an inline retry card (preserving loaded items), or
/// a Load More button.
class RecordHistorySliverFooter extends StatelessWidget {
  final bool isLoadingMore;
  final bool hasMore;
  final String? errorMessage;
  final VoidCallback? onLoadMore;
  final VoidCallback? onRetry;
  final Widget? loadingPlaceholder;
  final Key? loadMoreButtonKey;
  final Key? retryButtonKey;

  const RecordHistorySliverFooter({
    super.key,
    required this.isLoadingMore,
    required this.hasMore,
    this.errorMessage,
    this.onLoadMore,
    this.onRetry,
    this.loadingPlaceholder,
    this.loadMoreButtonKey,
    this.retryButtonKey,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    if (isLoadingMore) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.only(top: sizes.halfSpacing),
          child: loadingPlaceholder ?? AppSkeleton.listPlaceholder(),
        ),
      );
    }

    final effectiveOnRetry = onRetry ?? onLoadMore;
    if (errorMessage != null && effectiveOnRetry != null) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.only(top: sizes.spacing),
          child: AppCard(
            fullWidth: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  errorMessage!,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: sizes.fontSize),
                ),
                SizedBox(height: sizes.halfSpacing),
                AppTextButton(
                  key: retryButtonKey,
                  isLoading: false,
                  isDense: true,
                  label: 'Retry',
                  icon: Icons.refresh,
                  onPressed: effectiveOnRetry,
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (hasMore && onLoadMore != null) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.only(top: sizes.spacing),
          child: AppOutlinedButton(
            key: loadMoreButtonKey,
            fullWidth: true,
            label: 'Load More',
            onPressed: onLoadMore,
          ),
        ),
      );
    }

    return const SliverToBoxAdapter(child: SizedBox.shrink());
  }
}
