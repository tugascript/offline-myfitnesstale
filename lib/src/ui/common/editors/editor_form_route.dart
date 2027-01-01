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
import 'editor_workspace_scope.dart';

enum EditorFormStyle { sheet, page, ownedPage }

enum _NestedHomeChoice { keepOuterDraft, continueEditing, discardAll }

Future<T?> openEditorForm<T>(
  BuildContext context, {
  required String title,
  required T initialValue,
  required EditorFormStyle style,
  bool isNew = false,
  bool initialDirty = false,
  bool guardSheetDismiss = false,
  EditorWorkspaceHomeBridge? workspaceBridge,
  VoidCallback? Function(T value)? stageForHome,
  bool Function(T value)? canSubmit,
  required Widget Function(
    BuildContext formContext,
    T value,
    ValueChanged<T> onChanged,
  )
  builder,
}) {
  final isSheet = style == EditorFormStyle.sheet;
  final trackDirty = !isSheet || guardSheetDismiss;
  final scrollable = style == EditorFormStyle.page;
  final rebuildOnChange = style != EditorFormStyle.ownedPage;
  final parentScope = EditorWorkspaceScope.maybeOf(context);
  final resolvedBridge = workspaceBridge ?? parentScope?.bridge;
  var value = initialValue;
  var dirty = initialDirty;
  var isNavigatingOut = false;

  Widget buildContent(BuildContext routeContext) => StatefulBuilder(
    builder: (formContext, refresh) {
      final sizes = formContext.appSizes;
      final colors = formContext.appColors;
      final submitEnabled =
          (canSubmit?.call(value) ?? true) && !isNavigatingOut;
      final formChild = builder(formContext, value, (next) {
        if (!formContext.mounted) return;
        final becameDirty = trackDirty && !dirty;
        if (trackDirty) dirty = true;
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

      Future<void> confirmDiscard() async {
        if (isNavigatingOut) return;
        if (!dirty) {
          Navigator.of(formContext).pop();
          return;
        }
        refresh(() => isNavigatingOut = true);
        var didExit = false;
        try {
          final discard = await showAppConfirmationDialog(
            context: formContext,
            title: 'Discard changes?',
            content: 'Your edits to this item will be lost.',
            confirmLabel: 'Discard',
            cancelLabel: 'Keep editing',
            isDestructive: true,
            icon: Icons.warning_amber_outlined,
          );
          if (discard == true && formContext.mounted) {
            didExit = true;
            Navigator.of(formContext).pop();
          }
        } finally {
          if (!didExit && formContext.mounted) {
            refresh(() => isNavigatingOut = false);
          }
        }
      }

      VoidCallback? stageCurrentAndAncestors() {
        final rollbacks = <VoidCallback>[];
        final ancestorRollback = parentScope?.stageDirtyAncestorsForHome
            ?.call();
        if (ancestorRollback != null) {
          rollbacks.add(ancestorRollback);
        }
        if (dirty && stageForHome != null) {
          final selfRollback = stageForHome(value);
          if (selfRollback != null) {
            rollbacks.add(selfRollback);
          }
        }
        if (rollbacks.isEmpty) return null;
        return () {
          for (final rollback in rollbacks.reversed) {
            rollback();
          }
        };
      }

      final ancestorHasDirtyUnflushable =
          parentScope?.hasDirtyNestedAncestor ?? false;
      final ancestorHasDirtyFlushable =
          parentScope?.hasDirtyFlushableAncestor ?? false;
      final canFlushSelf = stageForHome != null;
      final nextDirtyUnflushable =
          ancestorHasDirtyUnflushable || (dirty && !canFlushSelf);
      final nextDirtyFlushable =
          ancestorHasDirtyFlushable || (dirty && canFlushSelf);
      final nextStageAncestors = nextDirtyFlushable
          ? stageCurrentAndAncestors
          : parentScope?.stageDirtyAncestorsForHome;

      Future<void> handleGoHome() async {
        if (isNavigatingOut) return;
        if (resolvedBridge != null &&
            (!resolvedBridge.isMounted || !resolvedBridge.isInteractive)) {
          return;
        }
        final anyNestedDirty = dirty || ancestorHasDirtyUnflushable;
        final outerDirty =
            resolvedBridge != null &&
            resolvedBridge.isMounted &&
            (resolvedBridge.isDirtyOrPending || ancestorHasDirtyFlushable);

        refresh(() => isNavigatingOut = true);
        var didExit = false;
        try {
          if (anyNestedDirty) {
            final choice = await showEditorChoiceModal<_NestedHomeChoice>(
              formContext,
              title: 'Discard edits & go Home?',
              message: outerDirty
                  ? 'Uncommitted edits on this form will be discarded. Keep your earlier draft or discard everything?'
                  : 'Uncommitted edits on this form will be discarded.',
              icon: Icons.home_outlined,
              dismissible: false,
              options: outerDirty
                  ? const [
                      EditorChoiceOption(
                        label: 'Discard form edits, keep outer draft',
                        value: _NestedHomeChoice.keepOuterDraft,
                        isPrimary: true,
                      ),
                      EditorChoiceOption(
                        label: 'Continue editing',
                        value: _NestedHomeChoice.continueEditing,
                      ),
                      EditorChoiceOption(
                        label: 'Discard everything & go Home',
                        value: _NestedHomeChoice.discardAll,
                        isDestructive: true,
                      ),
                    ]
                  : const [
                      EditorChoiceOption(
                        label: 'Discard & go Home',
                        value: _NestedHomeChoice.discardAll,
                        isDestructive: true,
                      ),
                      EditorChoiceOption(
                        label: 'Continue editing',
                        value: _NestedHomeChoice.continueEditing,
                      ),
                    ],
            );
            if (!formContext.mounted) return;
            if (choice == null || choice == _NestedHomeChoice.continueEditing) {
              return;
            }
            if (outerDirty) {
              if (choice == _NestedHomeChoice.keepOuterDraft) {
                final rollback = ancestorHasDirtyFlushable
                    ? parentScope?.stageDirtyAncestorsForHome?.call()
                    : null;
                final ok = await resolvedBridge.flushDraftForHome(formContext);
                if (!ok) {
                  rollback?.call();
                  return;
                }
                if (!formContext.mounted) return;
              } else if (resolvedBridge.isDirtyOrPending) {
                final ok = await resolvedBridge.discardDraftForHome(
                  formContext,
                );
                if (!ok || !formContext.mounted) return;
              }
            }
            didExit = true;
            AppScaffold.navigateHome(formContext);
            return;
          }

          if (outerDirty) {
            if (ancestorHasDirtyFlushable) {
              final choice = await showEditorChoiceModal<_NestedHomeChoice>(
                formContext,
                title: 'Go to Home?',
                message: 'Keep a local draft to resume later, continue editing, or discard your changes.',
                icon: Icons.home_outlined,
                dismissible: false,
                options: const [
                  EditorChoiceOption(
                    label: 'Keep draft & go Home',
                    value: _NestedHomeChoice.keepOuterDraft,
                    isPrimary: true,
                  ),
                  EditorChoiceOption(
                    label: 'Continue editing',
                    value: _NestedHomeChoice.continueEditing,
                  ),
                  EditorChoiceOption(
                    label: 'Discard',
                    value: _NestedHomeChoice.discardAll,
                    isDestructive: true,
                  ),
                ],
              );
              if (!formContext.mounted ||
                  choice == null ||
                  choice == _NestedHomeChoice.continueEditing) {
                return;
              }
              if (choice == _NestedHomeChoice.keepOuterDraft) {
                final rollback = parentScope?.stageDirtyAncestorsForHome
                    ?.call();
                final ok = await resolvedBridge.flushDraftForHome(formContext);
                if (!ok) {
                  rollback?.call();
                  return;
                }
                if (!formContext.mounted) return;
              } else if (resolvedBridge.isDirtyOrPending) {
                final ok = await resolvedBridge.discardDraftForHome(
                  formContext,
                );
                if (!ok || !formContext.mounted) return;
              }
              didExit = true;
              AppScaffold.navigateHome(formContext);
              return;
            }
            await resolvedBridge.leaveToHome(formContext);
            didExit = !formContext.mounted;
            return;
          }

          didExit = true;
          AppScaffold.navigateHome(formContext);
        } finally {
          if (!didExit && formContext.mounted) {
            refresh(() => isNavigatingOut = false);
          }
        }
      }

      if (isSheet) {
        final sheetContent = Builder(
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
        final guarded = !guardSheetDismiss
            ? sheetContent
            : PopScope(
                canPop: !dirty && !isNavigatingOut,
                onPopInvokedWithResult: (didPop, _) {
                  if (!didPop) {
                    confirmDiscard();
                  }
                },
                child: sheetContent,
              );
        return EditorWorkspaceScope(
          bridge: resolvedBridge,
          hasDirtyNestedAncestor: nextDirtyUnflushable,
          hasDirtyFlushableAncestor: nextDirtyFlushable,
          stageDirtyAncestorsForHome: nextStageAncestors,
          child: guarded,
        );
      }

      return EditorWorkspaceScope(
        bridge: resolvedBridge,
        hasDirtyNestedAncestor: nextDirtyUnflushable,
        hasDirtyFlushableAncestor: nextDirtyFlushable,
        stageDirtyAncestorsForHome: nextStageAncestors,
        child: PopScope(
          canPop: !dirty && !isNavigatingOut,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) {
              confirmDiscard();
            }
          },
          child: AppScaffold(
            title: title,
            showBackButton: true,
            showHomeButton: resolvedBridge != null
                ? (AppHomeNavigationScope.maybeOf(formContext)
                          ?.canShowHomeButton
                          ?.call(formContext) ??
                      true)
                : null,
            homeEnabled: !isNavigatingOut,
            onBack: confirmDiscard,
            onHome: handleGoHome,
            actions: [
              Padding(
                padding: EdgeInsets.only(right: sizes.halfPadding),
                child: AppTextButton(
                  label: 'Done',
                  isDense: true,
                  fontWeight: dirty || isNew
                      ? FontWeight.w700
                      : FontWeight.w500,
                  color: dirty || isNew
                      ? colors.primaryEmphasis
                      : colors.textPrimary,
                  onPressed: submitEnabled
                      ? () => Navigator.of(formContext).pop(value)
                      : null,
                ),
              ),
            ],
            body: scrollable
                ? SingleChildScrollView(
                    child: Padding(
                      padding: EdgeInsets.all(sizes.viewPadding),
                      child: formChild,
                    ),
                  )
                : formChild,
          ),
        ),
      );
    },
  );

  if (isSheet) {
    return showAppBottomSheet<T>(
      context: context,
      builder: buildContent,
      isDismissible: !guardSheetDismiss,
      enableDrag: !guardSheetDismiss,
    );
  }
  return Navigator.of(context)
      .push<T>(MaterialPageRoute(builder: buildContent));
}
