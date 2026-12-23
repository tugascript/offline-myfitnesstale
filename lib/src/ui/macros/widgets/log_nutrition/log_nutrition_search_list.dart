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

import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/design_system.dart';
import '../../../core/view_models/states/common_state.dart';

typedef LogSearchFetchResult<T> = ({
  List<T>? items,
  int total,
  ErrorState? error,
});

/// Shared debounced live-search and paginated list shell for Food and Recipe
/// tabs in [LogNutritionScreen].
///
/// Avoids per-keystroke full-tree rebuilds (scoping the clear button via
/// [ValueListenableBuilder]), suppresses skeleton flicker after the first load,
/// and guards pagination requests before incrementing `_requestId`.
class LogNutritionSearchList<T> extends StatefulWidget {
  final String searchHint;
  final Key searchInputKey;
  final String entityName;
  final String errorTitle;
  final String emptyMessage;
  final String filteredEmptyMessage;
  final String createButtonLabel;
  final Key createButtonKey;
  final bool hasActiveFilters;
  final int filterReloadVersion;
  final Future<LogSearchFetchResult<T>> Function(
    String search,
    int limit,
    int offset,
  )
  fetchPage;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final Widget Function(BuildContext context, Widget searchField) headerBuilder;
  final Future<void> Function(BuildContext context) onCreateNew;

  const LogNutritionSearchList({
    super.key,
    required this.searchHint,
    required this.searchInputKey,
    required this.entityName,
    required this.errorTitle,
    required this.emptyMessage,
    required this.filteredEmptyMessage,
    required this.createButtonLabel,
    required this.createButtonKey,
    required this.hasActiveFilters,
    required this.filterReloadVersion,
    required this.fetchPage,
    required this.itemBuilder,
    required this.headerBuilder,
    required this.onCreateNew,
  });

  @override
  State<LogNutritionSearchList<T>> createState() =>
      _LogNutritionSearchListState<T>();
}

class _LogNutritionSearchListState<T> extends State<LogNutritionSearchList<T>>
    with AutomaticKeepAliveClientMixin {
  static const _pageSize = 20;
  static const _debounceDuration = Duration(milliseconds: 250);

  final TextEditingController _searchController = TextEditingController();
  Timer? _debounceTimer;

  List<T> _items = const [];
  int _total = 0;
  String _loadedQuery = '';
  int _loadedFilterVersion = -1;
  bool _hasLoadedOnce = false;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  String? _error;
  int _requestId = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _loadPage(reset: true);
  }

  @override
  void didUpdateWidget(LogNutritionSearchList<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.filterReloadVersion != widget.filterReloadVersion) {
      _debounceTimer?.cancel();
      _loadPage(reset: true);
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  bool _isStaleResults = false;

  bool _computeIsStale() =>
      _items.isNotEmpty &&
      (_isLoading ||
          _loadedQuery != _searchController.text ||
          _loadedFilterVersion != widget.filterReloadVersion);

  void _onSearchChanged(String _) {
    _debounceTimer?.cancel();
    final nextStale = _computeIsStale();
    if (nextStale != _isStaleResults) {
      setState(() => _isStaleResults = nextStale);
    }
    _debounceTimer = Timer(_debounceDuration, () => _loadPage(reset: true));
  }

  void _clearSearch() {
    _debounceTimer?.cancel();
    _searchController.clear();
    _loadPage(reset: true);
  }

  Future<void> _loadPage({required bool reset}) async {
    if (!reset &&
        (_isLoading ||
            _isLoadingMore ||
            _items.length >= _total ||
            _loadedQuery != _searchController.text ||
            _loadedFilterVersion != widget.filterReloadVersion)) {
      return;
    }

    final requestId = ++_requestId;
    final query = _searchController.text;
    final filterVersion = widget.filterReloadVersion;
    final offset = reset ? 0 : _items.length;

    if (reset) {
      setState(() {
        _isLoading = true;
        _isLoadingMore = false;
        _error = null;
        _isStaleResults = _items.isNotEmpty;
      });
    } else {
      setState(() {
        _isLoadingMore = true;
        _error = null;
      });
    }

    final result = await widget.fetchPage(query, _pageSize, offset);
    if (!mounted || requestId != _requestId) return;

    if (result.error != null) {
      setState(() {
        _hasLoadedOnce = true;
        _isLoading = false;
        _isLoadingMore = false;
        _error = result.error!.description;
        _isStaleResults = _items.isNotEmpty;
      });
      return;
    }

    final fetched = result.items ?? const [];
    setState(() {
      _hasLoadedOnce = true;
      _items = reset ? fetched : [..._items, ...fetched];
      _total = result.total;
      _loadedQuery = query;
      _loadedFilterVersion = filterVersion;
      _isLoading = false;
      _isLoadingMore = false;
      _error = null;
      _isStaleResults = _computeIsStale();
    });
  }

  Future<void> _handleCreateNew() async {
    await widget.onCreateNew(context);
    // Parent BlocListener bumps filterReloadVersion when an item is actually
    // saved, avoiding a duplicate reload on create and a wasted query on cancel.
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final sizes = context.appSizes;
    final hasQueryOrFilters =
        _searchController.text.trim().isNotEmpty || widget.hasActiveFilters;

    final searchField = ValueListenableBuilder<TextEditingValue>(
      valueListenable: _searchController,
      builder: (_, value, _) => AppTextFormField(
        key: widget.searchInputKey,
        filled: false,
        controller: _searchController,
        hintText: widget.searchHint,
        showClearButton: value.text.isNotEmpty,
        onClear: _clearSearch,
        onChanged: _onSearchChanged,
        onFieldSubmitted: (_) {
          _debounceTimer?.cancel();
          _loadPage(reset: true);
        },
        prefixIcon: Icon(Icons.search, size: sizes.bodyIconSize),
      ),
    );

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              sizes.viewPadding,
              sizes.halfSpacing,
              sizes.viewPadding,
              sizes.halfSpacing,
            ),
            child: widget.headerBuilder(context, searchField),
          ),
        ),
        if (_isLoading && _items.isNotEmpty)
          const SliverToBoxAdapter(
            child: AppLinearProgressBar(
              key: ValueKey('log-search-updating-bar'),
              value: null,
            ),
          ),
        if (_error != null && _items.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                sizes.viewPadding,
                sizes.halfSpacing,
                sizes.viewPadding,
                0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppCallout(
                    tone: AppCalloutTone.danger,
                    icon: Icons.error_outline,
                    message: _error!,
                  ),
                  SizedBox(height: sizes.halfSpacing),
                  AppOutlinedButton(
                    key: const ValueKey('log-search-retry-btn'),
                    label: 'Retry',
                    icon: Icons.refresh,
                    onPressed: () => _loadPage(reset: true),
                  ),
                ],
              ),
            ),
          ),
        SliverFillRemaining(
          hasScrollBody: true,
          child: _error != null && _items.isEmpty && !_isLoading
              ? AppErrorState(
                  title: widget.errorTitle,
                  description: _error!,
                  actionLabel: 'Retry',
                  actionIcon: Icons.refresh,
                  onAction: () => _loadPage(reset: true),
                )
              : AppPaginatedList<T>(
                  items: _items,
                  isLoading: _isLoading && !_hasLoadedOnce && _items.isEmpty,
                  isLoadingMore: _isLoadingMore,
                  hasMore: _items.length < _total,
                  padding: EdgeInsets.fromLTRB(
                    sizes.viewPadding,
                    sizes.halfSpacing,
                    sizes.viewPadding,
                    sizes.viewPadding,
                  ),
                  onLoadMore: () => _loadPage(reset: false),
                  onRefresh: () => _loadPage(reset: true),
                  itemBuilder: (context, item, _) {
                    final row = widget.itemBuilder(context, item);
                    if (!_isStaleResults) return row;
                    return IgnorePointer(
                      ignoring: true,
                      child: Opacity(opacity: 0.55, child: row),
                    );
                  },
                  emptyState: AppEmptyState.list(
                    entityName: widget.entityName,
                    message: hasQueryOrFilters
                        ? widget.filteredEmptyMessage
                        : widget.emptyMessage,
                    actions: [
                      AppOutlinedButton(
                        key: widget.createButtonKey,
                        label: widget.createButtonLabel,
                        icon: Icons.add,
                        onPressed: _handleCreateNew,
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}
