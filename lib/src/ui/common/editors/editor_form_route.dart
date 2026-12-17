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

import '../../core/design_system/design_system.dart';

Future<T?> openEditorForm<T>(
  BuildContext context, {
  required String title,
  required T initialValue,
  required bool sheet,
  required Widget Function(
    BuildContext formContext,
    T value,
    ValueChanged<T> onChanged,
  )
  builder,
}) {
  var value = initialValue;

  Widget buildContent(BuildContext routeContext) => StatefulBuilder(
    builder: (formContext, refresh) {
      final sizes = formContext.appSizes;
      final formChild = builder(formContext, value, (next) {
        if (formContext.mounted) refresh(() => value = next);
      });

      if (sheet) {
        return Builder(
          builder: (insetsContext) => Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(insetsContext).bottom,
            ),
            child: AppBottomSheet(
              title: title,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Flexible(child: SingleChildScrollView(child: formChild)),
                  SizedBox(height: sizes.halfSpacing),
                  const AppDivider(height: 1),
                  SizedBox(height: sizes.halfSpacing),
                  AppElevatedButton(
                    label: 'Done',
                    fullWidth: true,
                    onPressed: () => Navigator.of(formContext).pop(value),
                  ),
                ],
              ),
            ),
          ),
        );
      }

      return AppScaffold(
        title: title,
        showBackButton: true,
        onBack: () => Navigator.of(formContext).pop(),
        actions: [
          Padding(
            padding: EdgeInsets.only(right: sizes.halfPadding),
            child: AppTextButton(
              label: 'Done',
              isDense: true,
              onPressed: () => Navigator.of(formContext).pop(value),
            ),
          ),
        ],
        body: SingleChildScrollView(
          child: Builder(
            builder: (insetsContext) => Padding(
              padding: EdgeInsets.fromLTRB(
                sizes.viewPadding,
                sizes.viewPadding,
                sizes.viewPadding,
                sizes.viewPadding +
                    MediaQuery.viewInsetsOf(insetsContext).bottom,
              ),
              child: formChild,
            ),
          ),
        ),
      );
    },
  );

  if (sheet) {
    return showAppBottomSheet<T>(context: context, builder: buildContent);
  }
  return Navigator.of(context)
      .push<T>(MaterialPageRoute(builder: buildContent));
}
