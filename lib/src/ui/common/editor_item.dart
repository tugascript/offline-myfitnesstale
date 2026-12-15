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

import '../core/design_system/design_system.dart';

class EditorItem<T> extends StatelessWidget {
  final T Function() copy;
  final String title, summary;
  final bool sheet;
  final String? error;
  final Widget Function(T, ValueChanged<T>, StateSetter) form;
  final ValueChanged<T> commit;
  const EditorItem({
    super.key,
    this.error,
    required this.copy,
    required this.title,
    required this.summary,
    required this.sheet,
    required this.form,
    required this.commit,
  });
  Future<void> _edit(BuildContext context) async {
    var value = copy();
    Widget builder(BuildContext ctx) => StatefulBuilder(
      builder: (ctx, refresh) {
        final done = AppTextButton(
          label: 'Done',
          onPressed: () => Navigator.of(ctx).pop(value),
        );
        final body = SingleChildScrollView(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: form(value, (next) => refresh(() => value = next), refresh),
        );
        if (sheet) {
          return AppBottomSheet(title: title, trailing: done, child: body);
        }
        return AppScaffold(
          title: title,
          showBackButton: true,
          onBack: () => Navigator.of(ctx).pop(),
          actions: [done],
          body: Padding(
            padding: EdgeInsets.all(ctx.appSizes.padding),
            child: body,
          ),
        );
      },
    );
    final result = sheet
        ? await showAppBottomSheet<T>(context: context, builder: builder)
        : await Navigator.of(context)
              .push<T>(MaterialPageRoute(builder: builder));
    if (result != null && context.mounted) commit(result);
  }

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => _edit(context),
    child: Padding(
      padding: EdgeInsets.symmetric(vertical: context.appSizes.padding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: context.appTheme.textTheme.titleMedium),
          Text(summary, style: TextStyle(color: context.appColors.textMuted)),
          if (error != null)
            Text(error!, style: TextStyle(color: context.appColors.danger)),
        ],
      ),
    ),
  );
}
