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

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/core/editor_draft_repository.dart';
import '../../../data/utils/display_names.dart';
import '../../../data/utils/enums.dart';
import '../../core/design_system/design_system.dart';
import '../../core/view_models/editor_draft_cubit.dart';
import '../badges/difficulty_badge.dart';
import 'editor_draft_metadata_helpers.dart';

class UnpublishedEditors extends StatefulWidget {
  final List<String> kinds;
  final ValueChanged<UnpublishedDraftEntry> onSelect;

  const UnpublishedEditors({
    super.key,
    required this.kinds,
    required this.onSelect,
  });

  @override
  State<UnpublishedEditors> createState() => _UnpublishedEditorsState();
}

class _UnpublishedEditorsState extends State<UnpublishedEditors> {
  EditorDraftCubit? _ownedDraftCubit;
  EditorDraftCubit? _listenedCubit;
  final Set<String> _deletingScopes = {};
  late Future<List<UnpublishedDraftEntry>> _entriesFuture;

  EditorDraftCubit get _draftCubit {
    final shared = EditorDraftCubit.maybeOf(context);
    if (shared != null) return shared;
    return _ownedDraftCubit ??= EditorDraftCubit();
  }

  @override
  void initState() {
    super.initState();
    final cubit = _draftCubit;
    _listenedCubit = cubit;
    cubit.revision.addListener(_onDraftsChanged);
    _entriesFuture = cubit.unpublishedEntries(widget.kinds);
  }

  void _onDraftsChanged() {
    if (!mounted) return;
    final changedKind = _listenedCubit?.revision.value.kind;
    if (changedKind != null && !widget.kinds.contains(changedKind)) return;
    setState(() {
      _entriesFuture = _draftCubit.unpublishedEntries(widget.kinds);
    });
  }

  @override
  void didUpdateWidget(covariant UnpublishedEditors oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.kinds, widget.kinds)) {
      _entriesFuture = _draftCubit.unpublishedEntries(widget.kinds);
    }
  }

  @override
  void dispose() {
    _listenedCubit?.revision.removeListener(_onDraftsChanged);
    _ownedDraftCubit?.close();
    super.dispose();
  }

  Future<void> _discard(String scope, String draftName) async {
    if (_deletingScopes.contains(scope)) return;
    final confirmed = await showAppConfirmationDialog(
      context: context,
      title: 'Discard draft?',
      content: 'Discard unpublished draft "$draftName"? This cannot be undone.',
      confirmLabel: 'Discard',
      isDestructive: true,
    );
    if (confirmed != true || !mounted) return;
    setState(() => _deletingScopes.add(scope));
    final deleted = await _draftCubit.deleteScope(scope);
    if (!mounted) return;
    setState(() => _deletingScopes.remove(scope));
    if (!deleted) {
      AppSnackBar.showError(context, 'Could not discard draft.');
      return;
    }
  }

  List<Widget> _buildDraftBadges(
    BuildContext context,
    Map<String, dynamic> details,
  ) {
    final colors = context.appColors;
    final difficulty = enumByName(Difficulty.values, details['difficulty']);
    final editorType = enumByName(EditorType.values, details['editorType']);
    final scheduleType = enumByName(
      WorkoutPlanScheduleType.values,
      details['scheduleType'],
    );
    final exerciseType = enumByName(
      ExerciseType.values,
      details['exerciseType'],
    );
    final foodCategory = enumByName(
      FoodCategory.values,
      details['foodCategory'],
    );
    final ingredientCount = details['ingredientCount'];
    final macroGoalType = enumByName(
      MacroGoalType.values,
      details['macroGoalType'],
    );

    return [
      if (difficulty != null)
        DifficultyBadge(difficulty: difficulty, isCompact: true),
      if (editorType != null)
        AppBadge(
          label: EnumDisplayNames.getEditorTypeDisplayName(editorType),
          color: colors.primary,
          isCompact: true,
        ),
      if (scheduleType != null)
        AppBadge(
          label: EnumDisplayNames.getWorkoutPlanScheduleTypeDisplayName(
            scheduleType,
          ),
          color: colors.primary,
          isCompact: true,
        ),
      if (exerciseType != null)
        AppBadge(
          label: exerciseType == ExerciseType.cardio ? 'Cardio' : 'Strength',
          color: colors.primary,
          isCompact: true,
        ),
      if (foodCategory != null)
        AppBadge(
          label: EnumDisplayNames.getFoodCategoryDisplayName(foodCategory),
          color: colors.primary,
          isCompact: true,
        ),
      if (ingredientCount is int)
        AppBadge(
          label:
              '$ingredientCount ingredient${ingredientCount == 1 ? '' : 's'}',
          color: colors.primary,
          isCompact: true,
        ),
      if (macroGoalType != null)
        AppBadge(
          label: macroGoalType == MacroGoalType.calorieCycling
              ? 'Calorie Cycling'
              : 'Flat Week',
          color: colors.primary,
          isCompact: true,
        ),
    ];
  }

  Widget _buildDraftRow(BuildContext context, UnpublishedDraftEntry entry) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final badges = _buildDraftBadges(context, entry.details);
    final rawName = entry.details['name'];
    final draftName = rawName is String && rawName.trim().isNotEmpty
        ? rawName.trim()
        : 'draft';

    return AppCard(
      fullWidth: true,
      borderColor: colors.borderSubtle,
      padding: EdgeInsets.all(sizes.halfPadding),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (badges.isNotEmpty) ...[
            Wrap(
              spacing: sizes.quarterSpacing,
              runSpacing: sizes.quarterSpacing,
              children: badges,
            ),
            SizedBox(height: sizes.halfSpacing),
          ],
          Row(
            children: [
              Expanded(
                child: AppOutlinedButton(
                  label: 'Resume $draftName',
                  icon: Icons.play_arrow,
                  isDense: true,
                  fullWidth: true,
                  onPressed: () => widget.onSelect(entry),
                ),
              ),
              AppDeleteIconButton(
                tooltip: 'Discard draft',
                isLoading: _deletingScopes.contains(entry.scope),
                onDelete: () => _discard(entry.scope, draftName),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return FutureBuilder<List<UnpublishedDraftEntry>>(
      future: _entriesFuture,
      builder: (context, snapshot) {
        final entries = snapshot.data ?? const <UnpublishedDraftEntry>[];
        if (entries.isEmpty) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: EdgeInsets.only(bottom: sizes.spacing),
          child: AppCallout(
            tone: AppCalloutTone.info,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.restore, size: sizes.iconSm, color: colors.info),
                    SizedBox(width: sizes.halfSpacing),
                    Expanded(
                      child: Text(
                        'Unfinished drafts',
                        style: TextStyle(
                          fontSize: sizes.smallFontSize,
                          fontWeight: FontWeight.w600,
                          color: colors.info,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: sizes.halfSpacing),
                for (int i = 0; i < entries.length; i++) ...[
                  if (i > 0) SizedBox(height: sizes.halfSpacing),
                  _buildDraftRow(context, entries[i]),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
