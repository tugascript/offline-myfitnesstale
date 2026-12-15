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

class AppDynamicListInput<T> extends StatelessWidget {
  final bool showAdd;
  final T Function(T)? duplicate;
  final Future<bool> Function(T)? confirmDelete;
  final bool filled;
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

  const AppDynamicListInput({
    super.key,
    this.filled = false,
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
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final colors = context.appColors;
    final sizes = context.appSizes;
    final addBtnColor = addEnabled && !isLoading
        ? theme.colorScheme.secondary
        : colors.disabled;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (items.isNotEmpty)
          LayoutBuilder(
            builder: (context, constraints) {
              final textScaler = MediaQuery.textScalerOf(context);
              final minContentWidth = textScaler.scale(
                stackControlsOnCompact
                    ? sizes.formFieldMinWidth * 2
                    : sizes.formFieldMinWidth,
              );
              final useStackedControls =
                  constraints.maxWidth <
                  minContentWidth + sizes.minTapTarget * 2;

              return ReorderableListView.builder(
                shrinkWrap: true,
                buildDefaultDragHandles: false,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: items.length,
                onReorderItem: (oldIndex, newIndex) {
                  final List<T> newItems = List.from(items);
                  final item = newItems.removeAt(oldIndex);
                  newItems.insert(newIndex, item);
                  onChanged(newItems);
                  onReorder?.call(oldIndex, newIndex);
                },
                itemBuilder: (context, index) {
                  final item = items[index];
                  final key =
                      keyBuilder?.call(item) ??
                      (item is Object ? ObjectKey(item) : ValueKey(item));

                  final dragHandle = ReorderableDragStartListener(
                    index: index,
                    enabled: !isLoading,
                    child: Semantics(
                      label: 'Reorder item',
                      enabled: !isLoading,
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
                            color: isLoading ? colors.disabled : null,
                          ),
                        ),
                      ),
                    ),
                  );

                  final removeButton = duplicate != null
                      ? PopupMenuButton<String>(
                          tooltip: 'Item actions',
                          enabled: !isLoading,
                          itemBuilder: (_) => [
                            if (index > 0)
                              const PopupMenuItem(
                                value: 'up',
                                child: Text('Move up'),
                              ),
                            if (index + 1 < items.length)
                              const PopupMenuItem(
                                value: 'down',
                                child: Text('Move down'),
                              ),
                            const PopupMenuItem(
                              value: 'copy',
                              child: Text('Duplicate'),
                            ),
                            const PopupMenuItem(
                              value: 'delete',
                              child: Text('Delete'),
                            ),
                          ],
                          onSelected: (action) async {
                            final next = List<T>.of(items);
                            if (action == 'copy') {
                              next.insert(index + 1, duplicate!(item));
                            } else if (action == 'delete') {
                              if (confirmDelete != null &&
                                  !await confirmDelete!(item)) {
                                return;
                              }
                              next.removeAt(index);
                            } else {
                              next.removeAt(index);
                              next.insert(
                                index + (action == 'up' ? -1 : 1),
                                item,
                              );
                            }
                            if (context.mounted) onChanged(next);
                          },
                        )
                      : Semantics(
                          button: true,
                          enabled: !isLoading,
                          label: 'Remove item',
                          child: InkWell(
                            onTap: isLoading
                                ? null
                                : () {
                                    final List<T> newItems = List.from(items);
                                    newItems.removeAt(index);
                                    onChanged(newItems);
                                  },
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
                                  color: isLoading
                                      ? colors.disabled
                                      : colors.danger,
                                  size: sizes.iconSm,
                                ),
                              ),
                            ),
                          ),
                        );

                  final child = itemBuilder(context, index, item);

                  return Container(
                    key: key,
                    margin: EdgeInsets.only(bottom: sizes.spacing),
                    child: useStackedControls && duplicate == null
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [dragHandle, removeButton],
                              ),
                              child,
                            ],
                          )
                        : Row(
                            children: [
                              dragHandle,
                              Expanded(child: child),
                              removeButton,
                            ],
                          ),
                  );
                },
              );
            },
          ),
        if (showAdd)
          SizedBox(
            height: addButtonHeight,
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
          ),
      ],
    );
  }
}
