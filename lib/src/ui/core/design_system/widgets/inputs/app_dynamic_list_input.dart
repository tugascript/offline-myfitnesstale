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
import '../surfaces/app_card.dart';

enum _ListItemAction { moveUp, moveDown, duplicate, delete }

class AppDynamicListInput<T> extends StatefulWidget {
  final bool showAdd;
  final T Function(T)? duplicate;
  final Future<bool> Function(T)? confirmDelete;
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
  bool get showAdd => widget.showAdd;
  T Function(T)? get duplicate => widget.duplicate;
  Future<bool> Function(T)? get confirmDelete => widget.confirmDelete;
  bool get filled => widget.filled;
  bool get cardWrapped => widget.cardWrapped;
  Color? Function(T item)? get itemBorderColor => widget.itemBorderColor;
  Color? Function(T item)? get itemAccentColor => widget.itemAccentColor;
  List<T> get items => widget.items;
  Widget Function(BuildContext context, int index, T item) get itemBuilder =>
      widget.itemBuilder;
  ValueChanged<List<T>> get onChanged => widget.onChanged;
  VoidCallback get onAdd => widget.onAdd;
  Key Function(T item)? get keyBuilder => widget.keyBuilder;
  String get addLabel => widget.addLabel;
  bool get addEnabled => widget.addEnabled;
  bool get isLoading => widget.isLoading;
  double? get addButtonHeight => widget.addButtonHeight;
  void Function(int oldIndex, int newIndex)? get onReorder => widget.onReorder;
  bool get stackControlsOnCompact => widget.stackControlsOnCompact;
  bool get asSliver => widget.asSliver;
  Listenable? Function(T item)? get itemListenable => widget.itemListenable;

  Widget _buildDragHandle(
    AppSizes sizes,
    AppColorsExtension colors,
    int index,
  ) {
    return ReorderableDragStartListener(
      index: index,
      enabled: !isLoading,
      child: Semantics(
        label: 'Reorder item',
        enabled: !isLoading,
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
                color: isLoading ? colors.disabled : colors.textMuted,
              ),
            ),
          ),
        ),
      ),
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

  Future<void> _deleteItem(BuildContext context, T item) async {
    if (confirmDelete != null && !await confirmDelete!(item)) return;
    if (!mounted) return;
    final currentIndex = widget.items.indexOf(item);
    if (currentIndex == -1) return;
    final next = List<T>.of(widget.items)..removeAt(currentIndex);
    widget.onChanged(next);
  }

  Future<void> _handleMenuAction(
    BuildContext context,
    _ListItemAction action,
    T item,
  ) async {
    switch (action) {
      case _ListItemAction.duplicate:
        final currentIndex = items.indexOf(item);
        if (currentIndex == -1 || duplicate == null) return;
        final next = List<T>.of(items);
        next.insert(currentIndex + 1, duplicate!(item));
        onChanged(next);
      case _ListItemAction.delete:
        await _deleteItem(context, item);
      case _ListItemAction.moveUp:
      case _ListItemAction.moveDown:
        final currentIndex = items.indexOf(item);
        if (currentIndex == -1) return;
        final targetIndex =
            currentIndex + (action == _ListItemAction.moveUp ? -1 : 1);
        if (targetIndex < 0 || targetIndex >= items.length) return;
        final next = List<T>.of(items);
        next.removeAt(currentIndex);
        next.insert(targetIndex, item);
        onChanged(next);
    }
  }

  Widget _buildItemAction(
    BuildContext context,
    AppSizes sizes,
    AppColorsExtension colors,
    int index,
    T item,
  ) {
    if (duplicate != null) {
      return PopupMenuButton<_ListItemAction>(
        tooltip: 'Item actions',
        enabled: !isLoading,
        iconSize: sizes.iconSm,
        iconColor: isLoading ? colors.disabled : colors.textMuted,
        itemBuilder: (_) => [
          if (index > 0)
            _buildMenuItem(
              sizes,
              value: _ListItemAction.moveUp,
              icon: Icons.arrow_upward,
              label: 'Move up',
            ),
          if (index + 1 < items.length)
            _buildMenuItem(
              sizes,
              value: _ListItemAction.moveDown,
              icon: Icons.arrow_downward,
              label: 'Move down',
            ),
          if (addEnabled)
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
        ],
        onSelected: (action) => _handleMenuAction(context, action, item),
      );
    }

    return Semantics(
      button: true,
      enabled: !isLoading,
      label: 'Remove item',
      child: InkWell(
        onTap: isLoading ? null : () => _deleteItem(context, item),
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
              color: isLoading ? colors.disabled : colors.danger,
              size: sizes.iconSm,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildItemContent({
    required AppSizes sizes,
    required Widget dragHandle,
    required Widget child,
    required Widget actionButton,
    required T item,
    required bool useStackedControls,
  }) {
    if (cardWrapped) {
      final accentColor = itemAccentColor?.call(item);
      final row = Padding(
        padding: EdgeInsets.symmetric(vertical: sizes.quarterPadding),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            dragHandle,
            Expanded(child: child),
            actionButton,
          ],
        ),
      );
      return AppCard(
        fullWidth: true,
        padding: EdgeInsets.zero,
        borderColor: itemBorderColor?.call(item),
        child: accentColor == null
            ? row
            : DecoratedBox(
                decoration: BoxDecoration(
                  border: BorderDirectional(
                    start: BorderSide(color: accentColor, width: 3),
                  ),
                ),
                child: row,
              ),
      );
    }

    if (useStackedControls && duplicate == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [dragHandle, actionButton],
          ),
          child,
        ],
      );
    }

    return Row(
      children: [
        dragHandle,
        Expanded(child: child),
        actionButton,
      ],
    );
  }

  Key _keyForItem(T item) =>
      keyBuilder?.call(item) ??
      (item is Object ? ObjectKey(item) : ValueKey(item));

  void _handleReorder(int oldIndex, int newIndex) {
    final newItems = List<T>.from(items);
    final item = newItems.removeAt(oldIndex);
    newItems.insert(newIndex, item);
    onChanged(newItems);
    onReorder?.call(oldIndex, newIndex);
  }

  bool _shouldStackControls(
    BuildContext context,
    AppSizes sizes,
    double maxWidth,
  ) {
    final textScaler = MediaQuery.textScalerOf(context);
    final minContentWidth = textScaler.scale(
      stackControlsOnCompact
          ? sizes.formFieldMinWidth * 2
          : sizes.formFieldMinWidth,
    );
    return maxWidth < minContentWidth + sizes.minTapTarget * 2;
  }

  Widget _buildListItem(
    BuildContext context,
    AppSizes sizes,
    AppColorsExtension colors,
    int index,
    bool useStackedControls,
  ) {
    final item = items[index];
    final dragHandle = _buildDragHandle(sizes, colors, index);
    final actionButton = _buildItemAction(context, sizes, colors, index, item);
    final bottomMargin = index < items.length - 1
        ? sizes.halfSpacing
        : (showAdd ? sizes.spacing : 0.0);
    final listenable = itemListenable?.call(item);

    Widget buildRow(BuildContext rowContext) {
      return _buildItemContent(
        sizes: sizes,
        dragHandle: dragHandle,
        child: itemBuilder(rowContext, index, item),
        actionButton: actionButton,
        item: item,
        useStackedControls: useStackedControls,
      );
    }

    return Container(
      key: _keyForItem(item),
      margin: EdgeInsets.only(bottom: bottomMargin),
      child: listenable == null
          ? buildRow(context)
          : ListenableBuilder(
              listenable: listenable,
              builder: (rowContext, _) => buildRow(rowContext),
            ),
    );
  }

  Widget _buildAddButton(ThemeData theme, AppSizes sizes, Color addBtnColor) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: math.max(addButtonHeight ?? 0, sizes.minTapTarget),
      ),
      child: FilledButton.icon(
        onPressed: isLoading || !addEnabled ? null : onAdd,
        icon: Icon(Icons.add, size: sizes.fontSize, color: addBtnColor),
        label: Text(
          addLabel,
          style: TextStyle(fontSize: sizes.fontSize, color: addBtnColor),
        ),
        style: FilledButton.styleFrom(
          backgroundColor: !filled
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
    final addBtnColor = addEnabled && !isLoading
        ? theme.colorScheme.secondary
        : colors.disabled;

    if (asSliver) {
      final useStackedControls =
          !cardWrapped &&
          duplicate == null &&
          _shouldStackControls(
            context,
            sizes,
            MediaQuery.sizeOf(context).width - sizes.viewPadding * 2,
          );
      Map<Key, int>? keyToIndex;

      return SliverMainAxisGroup(
        slivers: [
          if (items.isNotEmpty)
            SliverReorderableList(
              itemCount: items.length,
              onReorderItem: _handleReorder,
              findChildIndexCallback: (key) {
                keyToIndex ??= <Key, int>{
                  for (int i = 0; i < items.length; i++)
                    _keyForItem(items[i]): i,
                };
                return keyToIndex![key];
              },
              itemBuilder: (context, index) => _buildListItem(
                context,
                sizes,
                colors,
                index,
                useStackedControls,
              ),
            ),
          if (showAdd)
            SliverToBoxAdapter(
              child: _buildAddButton(theme, sizes, addBtnColor),
            ),
        ],
      );
    }

    final needsResponsiveStacking = !cardWrapped && duplicate == null;
    Widget buildList(bool useStackedControls) => ReorderableListView.builder(
      shrinkWrap: true,
      buildDefaultDragHandles: false,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      onReorderItem: _handleReorder,
      itemBuilder: (context, index) =>
          _buildListItem(context, sizes, colors, index, useStackedControls),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (items.isNotEmpty)
          needsResponsiveStacking
              ? LayoutBuilder(
                  builder: (context, constraints) => buildList(
                    _shouldStackControls(context, sizes, constraints.maxWidth),
                  ),
                )
              : buildList(false),
        if (showAdd) _buildAddButton(theme, sizes, addBtnColor),
      ],
    );
  }
}
