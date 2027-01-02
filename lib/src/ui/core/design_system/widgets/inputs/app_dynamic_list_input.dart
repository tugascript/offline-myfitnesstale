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

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../tokens/app_colors.dart';
import '../../tokens/app_sizes.dart';
import '../../tokens/build_context_tokens.dart';
import 'app_checkbox.dart';

enum _ListItemAction { moveUp, moveDown, duplicate, delete }

class _DragProxyScope extends InheritedWidget {
  final Object owner;
  final Animation<double> animation;

  const _DragProxyScope({
    required this.owner,
    required this.animation,
    required super.child,
  });

  static Animation<double>? maybeOf(BuildContext context, Object owner) {
    final scope = context.dependOnInheritedWidgetOfExactType<_DragProxyScope>();
    return scope?.owner == owner ? scope?.animation : null;
  }

  @override
  bool updateShouldNotify(covariant _DragProxyScope oldWidget) {
    return animation != oldWidget.animation || owner != oldWidget.owner;
  }
}

/// Owner-scoped key that preserves child `State` (e.g. text controllers)
/// across `SliverReorderableList` drag proxy reparenting.
class _SliverDragChildGlobalKey extends GlobalObjectKey {
  final Key itemKey;
  final State owner;

  const _SliverDragChildGlobalKey(this.itemKey, this.owner) : super(itemKey);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is _SliverDragChildGlobalKey &&
        other.itemKey == itemKey &&
        other.owner == owner;
  }

  @override
  int get hashCode => Object.hash(itemKey, owner);
}

class AppDynamicListInput<T> extends StatefulWidget {
  final bool showAdd;
  final T Function(T)? duplicate;
  final Future<bool> Function(T)? confirmDelete;
  final void Function(int oldIndex, T item)? onDeleted;
  final VoidCallback? onDuplicated;
  final bool selectionMode;
  final bool Function(T item)? isSelected;
  final ValueChanged<T>? onToggleSelected;
  final bool filled;
  final bool cardWrapped;
  final Color? Function(T item)? itemBorderColor;
  final Color? Function(T item)? itemAccentColor;
  final List<T> items;
  final Widget Function(BuildContext context, int index, T item) itemBuilder;
  final ValueChanged<List<T>> onChanged;
  final VoidCallback onAdd;
  final Key Function(T item)? keyBuilder;
  final String addLabel;
  final bool addEnabled;
  final bool isLoading;
  final double? addButtonHeight;
  final void Function(int oldIndex, int newIndex)? onReorder;
  final bool stackControlsOnCompact;
  final bool asSliver;
  final Listenable? Function(T item)? itemListenable;

  const AppDynamicListInput({
    super.key,
    this.filled = false,
    this.cardWrapped = false,
    this.itemBorderColor,
    this.itemAccentColor,
    this.showAdd = true,
    this.duplicate,
    this.confirmDelete,
    this.onDeleted,
    this.onDuplicated,
    this.selectionMode = false,
    this.isSelected,
    this.onToggleSelected,
    required this.items,
    required this.itemBuilder,
    required this.onChanged,
    required this.onAdd,
    required this.keyBuilder,
    required this.addLabel,
    this.isLoading = false,
    this.addButtonHeight,
    this.onReorder,
    this.addEnabled = true,
    this.stackControlsOnCompact = false,
    this.asSliver = false,
    this.itemListenable,
  });

  @override
  State<AppDynamicListInput<T>> createState() => _AppDynamicListInputState<T>();
}

class _AppDynamicListInputState<T> extends State<AppDynamicListInput<T>> {
  bool _isDeleting = false;

  bool get _hasMenu => widget.duplicate != null;
  bool get _renderReorderable => !widget.isLoading && !widget.selectionMode;
  bool get _canMutate => !widget.isLoading && !_isDeleting;
  bool get _canReorder => _canMutate && !widget.selectionMode;

  Widget _proxyDecorator(Widget child, int index, Animation<double> animation) {
    return _DragProxyScope(
      owner: this,
      animation: animation,
      child: Material(type: MaterialType.transparency, child: child),
    );
  }

  Widget _buildDragHandle(
    AppSizes sizes,
    AppColorsExtension colors,
    int index,
  ) {
    return ReorderableDragStartListener(
      index: index,
      enabled: _renderReorderable,
      child: Semantics(
        label: 'Reorder item',
        enabled: _renderReorderable,
        child: ColoredBox(
          color: Colors.transparent,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: sizes.minTapTarget,
              minHeight: sizes.minTapTarget,
            ),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Icon(
                Icons.drag_indicator,
                size: sizes.iconSm,
                color: _renderReorderable ? colors.textMuted : colors.disabled,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSelectionCheckbox(T item) {
    final selected = widget.isSelected?.call(item) ?? false;
    return AppCheckbox(
      value: selected,
      enabled: !widget.isLoading,
      semanticLabel: 'Select item',
      onChanged: widget.onToggleSelected == null
          ? null
          : (_) => widget.onToggleSelected!(item),
    );
  }

  PopupMenuItem<_ListItemAction> _buildMenuItem(
    AppSizes sizes, {
    required _ListItemAction value,
    required IconData icon,
    required String label,
    Color? color,
  }) {
    return PopupMenuItem<_ListItemAction>(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: sizes.iconSm, color: color),
          SizedBox(width: sizes.halfSpacing),
          Expanded(
            child: Text(
              label,
              style: color != null ? TextStyle(color: color) : null,
            ),
          ),
        ],
      ),
    );
  }

  int _resolveIndex(T item) {
    final targetKey = _keyForItem(item);
    final byKey = widget.items.indexWhere(
      (element) => _keyForItem(element) == targetKey,
    );
    if (byKey != -1) return byKey;
    return widget.items.indexOf(item);
  }

  Future<void> _deleteItem(BuildContext context, T item) async {
    if (!_canMutate || widget.selectionMode) return;
    _isDeleting = true;
    try {
      final confirm = widget.confirmDelete;
      if (confirm != null && !await confirm(item)) return;
      if (!mounted || widget.isLoading || widget.selectionMode) return;
      final currentIndex = _resolveIndex(item);
      if (currentIndex == -1) return;
      final next = List<T>.of(widget.items);
      final removed = next.removeAt(currentIndex);
      widget.onChanged(next);
      widget.onDeleted?.call(currentIndex, removed);
    } finally {
      _isDeleting = false;
    }
  }

  Future<void> _handleMenuAction(
    BuildContext context,
    _ListItemAction action,
    T item,
  ) async {
    if (!_canMutate || widget.selectionMode) return;
    switch (action) {
      case _ListItemAction.duplicate:
        final currentIndex = _resolveIndex(item);
        final duplicate = widget.duplicate;
        if (currentIndex == -1 || duplicate == null) return;
        final next = List<T>.of(widget.items);
        next.insert(currentIndex + 1, duplicate(next[currentIndex]));
        widget.onChanged(next);
        widget.onDuplicated?.call();
      case _ListItemAction.delete:
        await _deleteItem(context, item);
      case _ListItemAction.moveUp:
      case _ListItemAction.moveDown:
        final currentIndex = _resolveIndex(item);
        if (currentIndex == -1) return;
        final targetIndex =
            currentIndex + (action == _ListItemAction.moveUp ? -1 : 1);
        if (targetIndex < 0 || targetIndex >= widget.items.length) return;
        final next = List<T>.of(widget.items);
        final moved = next.removeAt(currentIndex);
        next.insert(targetIndex, moved);
        widget.onChanged(next);
        widget.onReorder?.call(currentIndex, targetIndex);
    }
  }

  Widget _buildItemAction(
    BuildContext context,
    AppSizes sizes,
    AppColorsExtension colors,
    T item,
  ) {
    if (widget.selectionMode) {
      return const SizedBox.shrink();
    }

    if (_hasMenu) {
      return PopupMenuButton<_ListItemAction>(
        tooltip: 'Item actions',
        enabled: !widget.isLoading,
        iconSize: sizes.iconSm,
        iconColor: widget.isLoading ? colors.disabled : colors.textMuted,
        itemBuilder: (_) {
          final liveIndex = _resolveIndex(item);
          return [
            if (liveIndex > 0)
              _buildMenuItem(
                sizes,
                value: _ListItemAction.moveUp,
                icon: Icons.arrow_upward,
                label: 'Move up',
              ),
            if (liveIndex != -1 && liveIndex + 1 < widget.items.length)
              _buildMenuItem(
                sizes,
                value: _ListItemAction.moveDown,
                icon: Icons.arrow_downward,
                label: 'Move down',
              ),
            if (widget.addEnabled && widget.duplicate != null)
              _buildMenuItem(
                sizes,
                value: _ListItemAction.duplicate,
                icon: Icons.copy,
                label: 'Duplicate',
              ),
            _buildMenuItem(
              sizes,
              value: _ListItemAction.delete,
              icon: Icons.delete_outline,
              label: 'Delete',
              color: colors.danger,
            ),
          ];
        },
        onSelected: (action) {
          if (!_canMutate || widget.selectionMode || !mounted) return;
          _handleMenuAction(this.context, action, item);
        },
      );
    }

    return Semantics(
      button: true,
      enabled: !widget.isLoading,
      label: 'Remove item',
      child: InkWell(
        onTap: widget.isLoading ? null : () => _deleteItem(context, item),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: sizes.minTapTarget,
            minHeight: sizes.minTapTarget,
          ),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Icon(
              Icons.close,
              color: widget.isLoading ? colors.disabled : colors.danger,
              size: sizes.iconSm,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildItemContent({
    required AppSizes sizes,
    required Widget leadingControl,
    required Widget child,
    required Widget actionButton,
    required T item,
    required bool useStackedControls,
  }) {
    if (widget.cardWrapped) {
      final accentColor = widget.itemAccentColor?.call(item);
      final row = Padding(
        padding: EdgeInsets.symmetric(vertical: sizes.quarterPadding),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            leadingControl,
            Expanded(child: child),
            actionButton,
          ],
        ),
      );
      return accentColor == null
          ? row
          : DecoratedBox(
              decoration: BoxDecoration(
                border: BorderDirectional(
                  start: BorderSide(color: accentColor, width: 3),
                ),
              ),
              child: row,
            );
    }

    if (useStackedControls && !_hasMenu && !widget.selectionMode) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [leadingControl, actionButton],
          ),
          child,
        ],
      );
    }

    return Row(
      children: [
        leadingControl,
        Expanded(child: child),
        actionButton,
      ],
    );
  }

  Key _keyForItem(T item) =>
      widget.keyBuilder?.call(item) ??
      (item is Object ? ObjectKey(item) : ValueKey(item));

  void _handleReorder(int oldIndex, int newIndex) {
    if (!_canReorder) return;
    if (oldIndex < 0 ||
        oldIndex >= widget.items.length ||
        newIndex < 0 ||
        newIndex >= widget.items.length) {
      return;
    }
    final newItems = List<T>.from(widget.items);
    final item = newItems.removeAt(oldIndex);
    newItems.insert(newIndex, item);
    widget.onChanged(newItems);
    widget.onReorder?.call(oldIndex, newIndex);
  }

  bool _shouldStackControls(
    BuildContext context,
    AppSizes sizes,
    double maxWidth,
  ) {
    final textScaler = MediaQuery.textScalerOf(context);
    final minContentWidth = textScaler.scale(
      widget.stackControlsOnCompact
          ? sizes.formFieldMinWidth * 2
          : sizes.formFieldMinWidth,
    );
    return maxWidth < minContentWidth + sizes.minTapTarget * 2;
  }

  static const double _dragElevation = 6.0;
  static const double _dragBorderWidth = 1.0;

  Widget _buildSurface({
    required ThemeData theme,
    required AppColorsExtension colors,
    required Color? baseBorder,
    required double t,
    required Widget child,
  }) {
    final elevation = _dragElevation * t;
    if (widget.cardWrapped) {
      final effectiveBorder = t == 0
          ? baseBorder
          : (baseBorder == colors.danger
                ? colors.danger
                : Color.lerp(
                    baseBorder ?? colors.primary.withValues(alpha: 0),
                    colors.primary,
                    t,
                  ));
      final shape = effectiveBorder != null
          ? BeveledRectangleBorder(
              side: BorderSide(color: effectiveBorder, width: _dragBorderWidth),
            )
          : const BeveledRectangleBorder();
      return Material(
        type: MaterialType.card,
        color: theme.cardTheme.color ?? theme.colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        shadowColor: theme.cardTheme.shadowColor ?? theme.shadowColor,
        elevation: elevation,
        clipBehavior: Clip.hardEdge,
        animationDuration: Duration.zero,
        shape: shape,
        child: SizedBox(width: double.infinity, child: child),
      );
    }

    return PhysicalModel(
      color: Color.lerp(Colors.transparent, colors.surface, t)!,
      elevation: elevation,
      shadowColor: theme.shadowColor,
      shape: BoxShape.rectangle,
      child: DecoratedBox(
        decoration: t == 0
            ? const BoxDecoration()
            : BoxDecoration(
                border: Border.all(
                  color: Color.lerp(
                    colors.primary.withValues(alpha: 0),
                    colors.primary,
                    t,
                  )!,
                ),
              ),
        child: child,
      ),
    );
  }

  Widget _buildListItem(
    BuildContext context,
    ThemeData theme,
    AppSizes sizes,
    AppColorsExtension colors,
    int index,
    bool useStackedControls,
  ) {
    final item = widget.items[index];
    final itemKey = _keyForItem(item);
    final leadingControl = widget.selectionMode
        ? _buildSelectionCheckbox(item)
        : _buildDragHandle(sizes, colors, index);
    final actionButton = _buildItemAction(context, sizes, colors, item);
    final listenable = widget.itemListenable?.call(item);

    Widget buildRow(BuildContext rowContext) {
      final rowContent = _buildItemContent(
        sizes: sizes,
        leadingControl: leadingControl,
        child: widget.itemBuilder(rowContext, index, item),
        actionButton: actionButton,
        item: item,
        useStackedControls: useStackedControls,
      );
      final baseBorder = widget.cardWrapped
          ? widget.itemBorderColor?.call(item)
          : null;
      return Builder(
        builder: (proxyContext) {
          final dragAnimation = _DragProxyScope.maybeOf(proxyContext, this);
          return AnimatedBuilder(
            animation: dragAnimation ?? kAlwaysDismissedAnimation,
            child: rowContent,
            builder: (animContext, child) {
              final rawT = dragAnimation?.value ?? 0.0;
              final t = Curves.easeInOut.transform(rawT.clamp(0.0, 1.0));
              return _buildSurface(
                theme: theme,
                colors: colors,
                baseBorder: baseBorder,
                t: t,
                child: child!,
              );
            },
          );
        },
      );
    }

    Widget body = listenable == null
        ? buildRow(context)
        : ListenableBuilder(
            listenable: listenable,
            builder: (rowContext, _) => buildRow(rowContext),
          );

    if (widget.asSliver) {
      body = KeyedSubtree(
        key: _SliverDragChildGlobalKey(itemKey, this),
        child: body,
      );
    }

    return Padding(
      key: itemKey,
      padding: EdgeInsets.only(bottom: sizes.halfSpacing),
      child: body,
    );
  }

  Widget _buildAddButton(ThemeData theme, AppSizes sizes, Color addBtnColor) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: math.max(widget.addButtonHeight ?? 0, sizes.minTapTarget),
      ),
      child: FilledButton.icon(
        onPressed: widget.isLoading || !widget.addEnabled ? null : widget.onAdd,
        icon: Icon(Icons.add, size: sizes.fontSize, color: addBtnColor),
        label: Text(
          widget.addLabel,
          style: TextStyle(fontSize: sizes.fontSize, color: addBtnColor),
        ),
        style: FilledButton.styleFrom(
          backgroundColor: !widget.filled
              ? theme.colorScheme.surface
              : theme.scaffoldBackgroundColor,
          side: BorderSide(color: addBtnColor, width: 0.5),
          shape: const BeveledRectangleBorder(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final colors = context.appColors;
    final sizes = context.appSizes;
    final addBtnColor = widget.addEnabled && !widget.isLoading
        ? theme.colorScheme.secondary
        : colors.disabled;

    if (widget.asSliver) {
      final useStackedControls =
          !widget.cardWrapped &&
          !_hasMenu &&
          !widget.selectionMode &&
          _shouldStackControls(
            context,
            sizes,
            MediaQuery.sizeOf(context).width - sizes.viewPadding * 2,
          );
      Map<Key, int>? keyToIndex;
      int? findIndex(Key key) {
        keyToIndex ??= <Key, int>{
          for (int i = 0; i < widget.items.length; i++)
            _keyForItem(widget.items[i]): i,
        };
        return keyToIndex![key];
      }

      return SliverMainAxisGroup(
        slivers: [
          if (widget.items.isNotEmpty)
            _renderReorderable
                ? SliverReorderableList(
                    itemCount: widget.items.length,
                    onReorderItem: _handleReorder,
                    proxyDecorator: _proxyDecorator,
                    findChildIndexCallback: findIndex,
                    itemBuilder: (context, index) => _buildListItem(
                      context,
                      theme,
                      sizes,
                      colors,
                      index,
                      useStackedControls,
                    ),
                  )
                : SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => _buildListItem(
                        context,
                        theme,
                        sizes,
                        colors,
                        index,
                        useStackedControls,
                      ),
                      childCount: widget.items.length,
                      findChildIndexCallback: findIndex,
                    ),
                  ),
          if (widget.items.isNotEmpty && widget.showAdd)
            SliverToBoxAdapter(child: SizedBox(height: sizes.halfSpacing)),
          if (widget.showAdd)
            SliverToBoxAdapter(
              child: _buildAddButton(theme, sizes, addBtnColor),
            ),
        ],
      );
    }

    final needsResponsiveStacking =
        !widget.cardWrapped && !_hasMenu && !widget.selectionMode;
    Widget buildList(bool useStackedControls) => _renderReorderable
        ? ReorderableListView.builder(
            shrinkWrap: true,
            primary: false,
            buildDefaultDragHandles: false,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: widget.items.length,
            proxyDecorator: _proxyDecorator,
            onReorderItem: _handleReorder,
            itemBuilder: (context, index) => _buildListItem(
              context,
              theme,
              sizes,
              colors,
              index,
              useStackedControls,
            ),
          )
        : ListView.builder(
            shrinkWrap: true,
            primary: false,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: widget.items.length,
            itemBuilder: (context, index) => _buildListItem(
              context,
              theme,
              sizes,
              colors,
              index,
              useStackedControls,
            ),
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.items.isNotEmpty)
          needsResponsiveStacking
              ? LayoutBuilder(
                  builder: (context, constraints) => buildList(
                    _shouldStackControls(context, sizes, constraints.maxWidth),
                  ),
                )
              : buildList(false),
        if (widget.items.isNotEmpty && widget.showAdd)
          SizedBox(height: sizes.halfSpacing),
        if (widget.showAdd) _buildAddButton(theme, sizes, addBtnColor),
      ],
    );
  }
}
