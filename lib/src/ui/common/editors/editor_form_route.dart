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
import 'editor_choice_modal.dart';

enum EditorFormStyle { sheet, page, ownedPage }

Future<T?> openEditorForm<T>(
  BuildContext context, {
  required String title,
  required T initialValue,
  required EditorFormStyle style,
  bool Function(T value)? canSubmit,
  required Widget Function(
    BuildContext formContext,
    T value,
    ValueChanged<T> onChanged,
  )
  builder,
}) {
  final isSheet = style == EditorFormStyle.sheet;
  final scrollable = style == EditorFormStyle.page;
  final rebuildOnChange = style != EditorFormStyle.ownedPage;
  var value = initialValue;
  var dirty = false;

  Widget buildContent(BuildContext routeContext) => StatefulBuilder(
    builder: (formContext, refresh) {
      final sizes = formContext.appSizes;
      final submitEnabled = canSubmit?.call(value) ?? true;
      final formChild = builder(formContext, value, (next) {
        if (!formContext.mounted) return;
        final becameDirty = !isSheet && !dirty;
        if (!isSheet) dirty = true;
        if (rebuildOnChange) {
          refresh(() => value = next);
        } else {
          final wasEnabled = canSubmit?.call(value) ?? true;
          value = next;
          final nowEnabled = canSubmit?.call(value) ?? true;
          if (wasEnabled != nowEnabled || becameDirty) {
            refresh(() {});
          }
        }
      });

      if (isSheet) {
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
                    onPressed: submitEnabled
                        ? () => Navigator.of(formContext).pop(value)
                        : null,
                  ),
                ],
              ),
            ),
          ),
        );
      }

      Future<void> confirmDiscard() async {
        if (!dirty) {
          Navigator.of(formContext).pop();
          return;
        }
        final discard = await showEditorChoiceModal<bool>(
          formContext,
          title: 'Discard changes?',
          message: 'Your edits to this item will be lost.',
          icon: Icons.warning_amber_outlined,
          options: const [
            EditorChoiceOption(
              label: 'Discard',
              value: true,
              isDestructive: true,
            ),
            EditorChoiceOption(label: 'Keep editing', value: false),
          ],
        );
        if (discard == true && formContext.mounted) {
          Navigator.of(formContext).pop();
        }
      }

      return PopScope(
        canPop: !dirty,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) {
            confirmDiscard();
          }
        },
        child: AppScaffold(
          title: title,
          showBackButton: true,
          onBack: confirmDiscard,
          actions: [
            Padding(
              padding: EdgeInsets.only(right: sizes.halfPadding),
              child: AppTextButton(
                label: 'Done',
                isDense: true,
                onPressed: submitEnabled
                    ? () => Navigator.of(formContext).pop(value)
                    : null,
              ),
            ),
          ],
          body: scrollable
              ? SingleChildScrollView(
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
                )
              : formChild,
        ),
      );
    },
  );

  if (isSheet) {
    return showAppBottomSheet<T>(context: context, builder: buildContent);
  }
  return Navigator.of(context)
      .push<T>(MaterialPageRoute(builder: buildContent));
}
