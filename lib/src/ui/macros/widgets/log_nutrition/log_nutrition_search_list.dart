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

import '../../../../utils/debouncer.dart';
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
  final SliverOverlapAbsorberHandle? overlapHandle;
  final Key? scrollStorageKey;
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
    this.overlapHandle,
    this.scrollStorageKey,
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

  final TextEditingController _searchController = TextEditingController();
  final Debouncer _debouncer = Debouncer();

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
      _debouncer.cancel();
      _loadPage(reset: true);
    }
  }

  @override
  void dispose() {
    _debouncer.dispose();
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
    final nextStale = _computeIsStale();
    if (nextStale != _isStaleResults) {
      setState(() => _isStaleResults = nextStale);
    }
    _debouncer.run(() => _loadPage(reset: true));
  }

  void _clearSearch() {
    _debouncer.cancel();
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
          _debouncer.cancel();
          _loadPage(reset: true);
        },
        prefixIcon: Icon(Icons.search, size: sizes.bodyIconSize),
      ),
    );

    final scrollView = NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.depth != 0 ||
            notification.metrics.axis != Axis.vertical) {
          return false;
        }
        if (notification is OverscrollNotification &&
            notification.overscroll <= 0) {
          return false;
        }
        if (notification is! ScrollUpdateNotification &&
            notification is! OverscrollNotification) {
          return false;
        }
        if (_error == null && notification.metrics.extentAfter <= 200) {
          _loadPage(reset: false);
        }
        return false;
      },
      child: CustomScrollView(
        key: widget.scrollStorageKey,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          if (widget.overlapHandle != null)
            SliverOverlapInjector(handle: widget.overlapHandle!),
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
          if (_error != null && _items.isEmpty && !_isLoading)
            SliverFillRemaining(
              hasScrollBody: false,
              child: AppErrorState(
                title: widget.errorTitle,
                description: _error!,
                actionLabel: 'Retry',
                actionIcon: Icons.refresh,
                onAction: () => _loadPage(reset: true),
              ),
            )
          else if (_isLoading && !_hasLoadedOnce && _items.isEmpty)
            AppSkeleton.sliver(
              enabled: true,
              sliver: SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  sizes.viewPadding,
                  sizes.halfSpacing,
                  sizes.viewPadding,
                  sizes.viewPadding,
                ),
                sliver: SliverList.separated(
                  itemCount: 5,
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
              ),
            )
          else if (_items.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: AppEmptyState.list(
                scrollable: false,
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
            )
          else ...[
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                sizes.viewPadding,
                sizes.halfSpacing,
                sizes.viewPadding,
                sizes.viewPadding,
              ),
              sliver: SliverIgnorePointer(
                ignoring: _isStaleResults,
                sliver: SliverOpacity(
                  opacity: _isStaleResults ? 0.55 : 1.0,
                  sliver: SliverList.separated(
                    itemCount: _items.length,
                    separatorBuilder: (_, _) => SizedBox(height: sizes.spacing),
                    itemBuilder: (context, index) =>
                        widget.itemBuilder(context, _items[index]),
                  ),
                ),
              ),
            ),
            if (_isLoadingMore)
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: sizes.viewPadding,
                    vertical: sizes.halfPadding,
                  ),
                  child: const AppLinearProgressBar(value: null),
                ),
              ),
          ],
        ],
      ),
    );

    return RefreshIndicator(
      onRefresh: () => _loadPage(reset: true),
      child: scrollView,
    );
  }
}
