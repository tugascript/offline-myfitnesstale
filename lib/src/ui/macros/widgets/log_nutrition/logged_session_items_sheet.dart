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

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/design_system.dart';
import '../../utils/macro_entry_helpers.dart';
import '../../view_models/macro_tracking_cubit.dart';
import '../macro_preview_callout.dart';

/// Immutable snapshot of a single item logged during the current
/// [LogNutritionScreen] session.
final class SessionLoggedItem {
  final int? itemId;
  final String name;
  final String quantityLabel;
  final int calories;
  final int protein;
  final int carbs;
  final int fat;
  final DateTime logTime;

  const SessionLoggedItem({
    required this.itemId,
    required this.name,
    required this.quantityLabel,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.logTime,
  });
}

/// Bottom sheet displaying all items logged in the current nutrition session
/// with summed totals and per-item removal.
class LoggedSessionItemsSheet extends StatefulWidget {
  final List<SessionLoggedItem> items;
  final ValueChanged<SessionLoggedItem> onItemRemoved;

  const LoggedSessionItemsSheet({
    super.key,
    required this.items,
    required this.onItemRemoved,
  });

  static Future<void> show(
    BuildContext context, {
    required List<SessionLoggedItem> items,
    required ValueChanged<SessionLoggedItem> onItemRemoved,
  }) {
    return showAppBottomSheet<void>(
      context: context,
      enableDrag: false,
      builder: (_) =>
          LoggedSessionItemsSheet(items: items, onItemRemoved: onItemRemoved),
    );
  }

  @override
  State<LoggedSessionItemsSheet> createState() =>
      _LoggedSessionItemsSheetState();
}

class _LoggedSessionItemsSheetState extends State<LoggedSessionItemsSheet> {
  static final DateFormat _timeFormat = DateFormat('HH:mm');

  late List<SessionLoggedItem> _items;
  int? _deletingItemId;
  String? _error;

  @override
  void initState() {
    super.initState();
    _items = List<SessionLoggedItem>.of(widget.items);
  }

  bool get _isDeleting => _deletingItemId != null;

  Future<void> _removeItem(SessionLoggedItem item) async {
    final itemId = item.itemId;
    if (itemId == null || _isDeleting) return;

    final cubit = context.read<MacroTrackingCubit>();
    setState(() {
      _deletingItemId = itemId;
      _error = null;
    });

    final success = await cubit.deleteMealLogItem(itemId);
    if (!mounted) return;

    if (!success) {
      setState(() {
        _deletingItemId = null;
        _error =
            cubit.state.error?.description ??
            'Could not remove item. Please try again.';
      });
      return;
    }

    setState(() {
      _deletingItemId = null;
      _items.remove(item);
    });
    widget.onItemRemoved(item);

    if (_items.isEmpty) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    int totalCalories = 0;
    int totalProtein = 0;
    int totalCarbs = 0;
    int totalFat = 0;
    for (final item in _items) {
      totalCalories += item.calories;
      totalProtein += item.protein;
      totalCarbs += item.carbs;
      totalFat += item.fat;
    }
    final summary = MacroPreviewData(
      calories: totalCalories,
      protein: totalProtein,
      carbs: totalCarbs,
      fat: totalFat,
      detail: '${_items.length} item${_items.length == 1 ? '' : 's'}',
    );

    return PopScope(
      canPop: !_isDeleting,
      child: AppBottomSheet(
        title: 'Logged This Session',
        showCloseButton: !_isDeleting,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MacroPreviewCallout(
              key: const ValueKey('logged-session-summary'),
              preview: summary,
            ),
            if (_error != null) ...[
              SizedBox(height: sizes.halfSpacing),
              AppCallout(
                key: const ValueKey('logged-session-error'),
                tone: AppCalloutTone.danger,
                icon: Icons.error_outline,
                message: _error!,
              ),
            ],
            SizedBox(height: sizes.halfSpacing),
            Flexible(
              child: _items.isEmpty
                  ? AppEmptyState.list(
                      entityName: 'items',
                      message: 'No items logged this session',
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: _items.length,
                      separatorBuilder: (_, _) => const AppDivider(height: 1),
                      itemBuilder: (context, index) {
                        final item = _items[index];
                        final isRemoving =
                            item.itemId != null &&
                            _deletingItemId == item.itemId;
                        return _SessionLoggedItemRow(
                          key: ValueKey(
                            'session-logged-item-${item.itemId ?? index}',
                          ),
                          item: item,
                          timeLabel: _timeFormat.format(item.logTime),
                          isRemoving: isRemoving,
                          onDelete: item.itemId != null && !_isDeleting
                              ? () => _removeItem(item)
                              : null,
                          deleteButtonKey: ValueKey(
                            'session-logged-delete-${item.itemId ?? index}',
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SessionLoggedItemRow extends StatelessWidget {
  final SessionLoggedItem item;
  final String timeLabel;
  final bool isRemoving;
  final VoidCallback? onDelete;
  final Key deleteButtonKey;

  const _SessionLoggedItemRow({
    super.key,
    required this.item,
    required this.timeLabel,
    required this.isRemoving,
    required this.onDelete,
    required this.deleteButtonKey,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return Padding(
      padding: EdgeInsets.symmetric(vertical: sizes.halfPadding),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: TextStyle(
                    fontSize: sizes.fontSize,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                SizedBox(height: sizes.quarterSpacing),
                Wrap(
                  spacing: sizes.halfSpacing,
                  runSpacing: sizes.quarterSpacing,
                  children: [
                    Text(
                      item.quantityLabel,
                      style: TextStyle(
                        fontSize: sizes.smallFontSize,
                        color: colors.textSubtle,
                      ),
                    ),
                    Text(
                      timeLabel,
                      style: TextStyle(
                        fontSize: sizes.smallFontSize,
                        color: colors.textSubtle,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: sizes.quarterSpacing),
                Text(
                  '${item.calories} kcal • '
                  'P: ${item.protein}g C: ${item.carbs}g F: ${item.fat}g',
                  style: TextStyle(
                    fontSize: sizes.smallFontSize,
                    color: colors.textSubtle,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: sizes.halfSpacing),
          AppIconButton(
            key: deleteButtonKey,
            icon: Icons.delete_outline,
            color: colors.danger,
            tooltip: 'Remove ${item.name}',
            isLoading: isRemoving,
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}
