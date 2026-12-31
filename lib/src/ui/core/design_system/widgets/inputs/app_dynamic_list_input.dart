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

/// Optional contextual action injected into [AppDynamicListInput]'s item menu.
final class AppDynamicListMenuAction<T> {
  final String label;
  final IconData icon;
  final Color? color;
  final void Function(BuildContext context, int index, T item) onSelected;

  const AppDynamicListMenuAction({
    required this.label,
    required this.icon,
    this.color,
    required this.onSelected,
  });
}

enum _ListItemAction { moveUp, moveDown, duplicate, delete }

sealed class _MenuSelection {
  const _MenuSelection();
}

final class _BuiltInMenuSelection extends _MenuSelection {
  final _ListItemAction action;

  const _BuiltInMenuSelection(this.action);
}

final class _ExtraMenuSelection extends _MenuSelection {
  final int index;

  const _ExtraMenuSelection(this.index);
}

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
  final List<AppDynamicListMenuAction<T>> Function(int index, T item)?
  extraMenuActions;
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
    this.extraMenuActions,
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

  bool get showAdd => widget.showAdd;
  T Function(T)? get duplicate => widget.duplicate;
  Future<bool> Function(T)? get confirmDelete => widget.confirmDelete;
  void Function(int oldIndex, T item)? get onDeleted => widget.onDeleted;
  VoidCallback? get onDuplicated => widget.onDuplicated;
  List<AppDynamicListMenuAction<T>> Function(int index, T item)?
  get extraMenuActions => widget.extraMenuActions;
  bool get selectionMode => widget.selectionMode;
  bool Function(T item)? get isSelected => widget.isSelected;
  ValueChanged<T>? get onToggleSelected => widget.onToggleSelected;
  bool get _hasMenu => duplicate != null || extraMenuActions != null;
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

  Widget _buildSelectionCheckbox(
    AppSizes sizes,
    AppColorsExtension colors,
    T item,
  ) {
    final selected = isSelected?.call(item) ?? false;
    return Semantics(
      label: 'Select item',
      checked: selected,
      button: true,
      enabled: !isLoading,
      child: InkWell(
        onTap: isLoading ? null : () => onToggleSelected?.call(item),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: sizes.minTapTarget,
            minHeight: sizes.minTapTarget,
          ),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Icon(
              selected ? Icons.check_box : Icons.check_box_outline_blank,
              size: sizes.iconSm,
              color: isLoading
                  ? colors.disabled
                  : (selected ? colors.primaryEmphasis : colors.textMuted),
            ),
          ),
        ),
      ),
    );
  }

  PopupMenuItem<_MenuSelection> _buildMenuItem(
    AppSizes sizes, {
    required _MenuSelection value,
    required IconData icon,
    required String label,
    Color? color,
  }) {
    return PopupMenuItem<_MenuSelection>(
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
    if (_isDeleting || isLoading) return;
    _isDeleting = true;
    try {
      if (confirmDelete != null && !await confirmDelete!(item)) return;
      if (!mounted || widget.isLoading) return;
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
    if (isLoading || _isDeleting) return;
    switch (action) {
      case _ListItemAction.duplicate:
        final currentIndex = _resolveIndex(item);
        if (currentIndex == -1 || duplicate == null) return;
        final next = List<T>.of(items);
        next.insert(currentIndex + 1, duplicate!(item));
        onChanged(next);
        onDuplicated?.call();
      case _ListItemAction.delete:
        await _deleteItem(context, item);
      case _ListItemAction.moveUp:
      case _ListItemAction.moveDown:
        final currentIndex = _resolveIndex(item);
        if (currentIndex == -1) return;
        final targetIndex =
            currentIndex + (action == _ListItemAction.moveUp ? -1 : 1);
        if (targetIndex < 0 || targetIndex >= items.length) return;
        final next = List<T>.of(items);
        next.removeAt(currentIndex);
        next.insert(targetIndex, item);
        onChanged(next);
        onReorder?.call(currentIndex, targetIndex);
    }
  }

  Widget _buildItemAction(
    BuildContext context,
    AppSizes sizes,
    AppColorsExtension colors,
    T item,
  ) {
    if (selectionMode) {
      return const SizedBox.shrink();
    }

    if (_hasMenu) {
      List<AppDynamicListMenuAction<T>> latestExtras = const [];
      return PopupMenuButton<_MenuSelection>(
        tooltip: 'Item actions',
        enabled: !isLoading,
        iconSize: sizes.iconSm,
        iconColor: isLoading ? colors.disabled : colors.textMuted,
        itemBuilder: (_) {
          final liveIndex = _resolveIndex(item);
          latestExtras = liveIndex == -1
              ? const []
              : (extraMenuActions?.call(liveIndex, item) ?? const []);
          return [
            if (liveIndex > 0)
              _buildMenuItem(
                sizes,
                value: const _BuiltInMenuSelection(_ListItemAction.moveUp),
                icon: Icons.arrow_upward,
                label: 'Move up',
              ),
            if (liveIndex != -1 && liveIndex + 1 < items.length)
              _buildMenuItem(
                sizes,
                value: const _BuiltInMenuSelection(_ListItemAction.moveDown),
                icon: Icons.arrow_downward,
                label: 'Move down',
              ),
            if (addEnabled && duplicate != null)
              _buildMenuItem(
                sizes,
                value: const _BuiltInMenuSelection(_ListItemAction.duplicate),
                icon: Icons.copy,
                label: 'Duplicate',
              ),
            for (final (extraIdx, extra) in latestExtras.indexed)
              _buildMenuItem(
                sizes,
                value: _ExtraMenuSelection(extraIdx),
                icon: extra.icon,
                label: extra.label,
                color: extra.color,
              ),
            _buildMenuItem(
              sizes,
              value: const _BuiltInMenuSelection(_ListItemAction.delete),
              icon: Icons.delete_outline,
              label: 'Delete',
              color: colors.danger,
            ),
          ];
        },
        onSelected: (selection) {
          if (isLoading || _isDeleting || !mounted) return;
          switch (selection) {
            case _BuiltInMenuSelection(:final action):
              _handleMenuAction(this.context, action, item);
            case _ExtraMenuSelection(:final index):
              if (index < 0 || index >= latestExtras.length) return;
              final liveIndex = _resolveIndex(item);
              if (liveIndex == -1) return;
              latestExtras[index].onSelected(this.context, liveIndex, item);
          }
        },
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
    required Widget leadingControl,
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

    if (useStackedControls && !_hasMenu && !selectionMode) {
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

  Widget _buildSurface({
    required ThemeData theme,
    required AppColorsExtension colors,
    required Color? baseBorder,
    required double t,
    required Widget child,
  }) {
    final elevation = 6.0 * t;
    if (cardWrapped) {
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
              side: BorderSide(color: effectiveBorder, width: 1.0),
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
    final item = items[index];
    final itemKey = _keyForItem(item);
    final leadingControl = selectionMode
        ? _buildSelectionCheckbox(sizes, colors, item)
        : _buildDragHandle(sizes, colors, index);
    final actionButton = _buildItemAction(context, sizes, colors, item);
    final listenable = itemListenable?.call(item);

    Widget buildRow(BuildContext rowContext) {
      final rowContent = _buildItemContent(
        sizes: sizes,
        leadingControl: leadingControl,
        child: itemBuilder(rowContext, index, item),
        actionButton: actionButton,
        item: item,
        useStackedControls: useStackedControls,
      );
      final baseBorder = cardWrapped ? itemBorderColor?.call(item) : null;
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

    if (asSliver) {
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
          !_hasMenu &&
          !selectionMode &&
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
              proxyDecorator: _proxyDecorator,
              findChildIndexCallback: (key) {
                keyToIndex ??= <Key, int>{
                  for (int i = 0; i < items.length; i++)
                    _keyForItem(items[i]): i,
                };
                return keyToIndex![key];
              },
              itemBuilder: (context, index) => _buildListItem(
                context,
                theme,
                sizes,
                colors,
                index,
                useStackedControls,
              ),
            ),
          if (items.isNotEmpty && showAdd)
            SliverToBoxAdapter(child: SizedBox(height: sizes.halfSpacing)),
          if (showAdd)
            SliverToBoxAdapter(
              child: _buildAddButton(theme, sizes, addBtnColor),
            ),
        ],
      );
    }

    final needsResponsiveStacking = !cardWrapped && !_hasMenu && !selectionMode;
    Widget buildList(bool useStackedControls) => ReorderableListView.builder(
      shrinkWrap: true,
      primary: false,
      buildDefaultDragHandles: false,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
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
        if (items.isNotEmpty && showAdd) SizedBox(height: sizes.halfSpacing),
        if (showAdd) _buildAddButton(theme, sizes, addBtnColor),
      ],
    );
  }
}
