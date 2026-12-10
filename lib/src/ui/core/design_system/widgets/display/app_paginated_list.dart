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
import '../feedback/app_empty_state.dart';
import '../feedback/app_skeleton.dart';

/// Infinite-scroll list view consolidating scroll-threshold pagination,
/// skeleton initial loading, empty state, and consistent loading footer.
class AppPaginatedList<T> extends StatefulWidget {
  final List<T> items;
  final Widget Function(BuildContext context, T item, int index) itemBuilder;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final VoidCallback? onLoadMore;
  final Future<void> Function()? onRefresh;
  final Widget? emptyState;
  final Widget? loadingPlaceholder;
  final EdgeInsetsGeometry? padding;
  final double? separatorSpacing;
  final bool shrinkWrap;
  final ScrollPhysics? physics;
  final ScrollController? controller;
  final double loadMoreThreshold;

  const AppPaginatedList({
    super.key,
    required this.items,
    required this.itemBuilder,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasMore = false,
    this.onLoadMore,
    this.onRefresh,
    this.emptyState,
    this.loadingPlaceholder,
    this.padding,
    this.separatorSpacing,
    this.shrinkWrap = false,
    this.physics,
    this.controller,
    this.loadMoreThreshold = 200,
  });

  @override
  State<AppPaginatedList<T>> createState() => _AppPaginatedListState<T>();
}

class _AppPaginatedListState<T> extends State<AppPaginatedList<T>> {
  ScrollController? _internalController;

  ScrollController get _effectiveController =>
      widget.controller ?? (_internalController ??= ScrollController());

  @override
  void initState() {
    super.initState();
    _effectiveController.addListener(_handleScroll);
  }

  @override
  void didUpdateWidget(covariant AppPaginatedList<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      (oldWidget.controller ?? _internalController)?.removeListener(
        _handleScroll,
      );
      _effectiveController.addListener(_handleScroll);
    }
  }

  @override
  void dispose() {
    _effectiveController.removeListener(_handleScroll);
    _internalController?.dispose();
    super.dispose();
  }

  void _handleScroll() {
    if (!widget.hasMore ||
        widget.isLoading ||
        widget.isLoadingMore ||
        widget.onLoadMore == null) {
      return;
    }
    if (!_effectiveController.hasClients) {
      return;
    }
    final position = _effectiveController.position;
    if (position.pixels >=
        position.maxScrollExtent - widget.loadMoreThreshold) {
      widget.onLoadMore!();
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    if (widget.isLoading && widget.items.isEmpty) {
      return widget.loadingPlaceholder ??
          AppSkeleton.listPlaceholder(padding: widget.padding);
    }

    if (widget.items.isEmpty) {
      return widget.emptyState ?? AppEmptyState.list();
    }

    final showFooter = widget.isLoadingMore;
    final totalCount = widget.items.length + (showFooter ? 1 : 0);
    final spacing = widget.separatorSpacing ?? sizes.spacing;

    final list = ListView.separated(
      controller: widget.shrinkWrap ? null : _effectiveController,
      shrinkWrap: widget.shrinkWrap,
      physics: widget.physics,
      padding: widget.padding ?? EdgeInsets.all(sizes.viewPadding),
      itemCount: totalCount,
      separatorBuilder: (_, _) => SizedBox(height: spacing),
      itemBuilder: (context, index) {
        if (index >= widget.items.length) {
          return Padding(
            padding: EdgeInsets.symmetric(vertical: sizes.padding),
            child: const Center(child: CircularProgressIndicator()),
          );
        }
        return widget.itemBuilder(context, widget.items[index], index);
      },
    );

    if (widget.onRefresh != null) {
      return RefreshIndicator(onRefresh: widget.onRefresh!, child: list);
    }

    return list;
  }
}
