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

class AppPaginatedGrid<T> extends StatefulWidget {
  final List<T> items;
  final Widget Function(BuildContext context, T item, int index) itemBuilder;
  final SliverGridDelegate gridDelegate;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final VoidCallback? onLoadMore;
  final Widget? emptyState;
  final Widget? loadingPlaceholder;
  final EdgeInsetsGeometry? padding;
  final ScrollController? controller;
  final double loadMoreThreshold;

  const AppPaginatedGrid({
    super.key,
    required this.items,
    required this.itemBuilder,
    required this.gridDelegate,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasMore = false,
    this.onLoadMore,
    this.emptyState,
    this.loadingPlaceholder,
    this.padding,
    this.controller,
    this.loadMoreThreshold = 200,
  });

  @override
  State<AppPaginatedGrid<T>> createState() => _AppPaginatedGridState<T>();
}

class _AppPaginatedGridState<T> extends State<AppPaginatedGrid<T>> {
  ScrollController? _internalController;

  ScrollController get _effectiveController =>
      widget.controller ?? (_internalController ??= ScrollController());

  @override
  void initState() {
    super.initState();
    _effectiveController.addListener(_handleScroll);
  }

  @override
  void didUpdateWidget(covariant AppPaginatedGrid<T> oldWidget) {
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

    final totalCount = widget.items.length + (widget.isLoadingMore ? 1 : 0);

    return GridView.builder(
      controller: _effectiveController,
      padding: widget.padding ?? EdgeInsets.all(sizes.viewPadding),
      gridDelegate: widget.gridDelegate,
      itemCount: totalCount,
      itemBuilder: (context, index) {
        if (index >= widget.items.length) {
          return const Center(child: CircularProgressIndicator());
        }
        return widget.itemBuilder(context, widget.items[index], index);
      },
    );
  }
}
