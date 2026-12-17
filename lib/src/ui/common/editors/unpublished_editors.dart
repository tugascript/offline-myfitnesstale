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
import '../badges/difficulty_badge.dart';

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
  final _repository = EditorDraftRepository();
  late Future<List<UnpublishedDraftEntry>> _entriesFuture;

  @override
  void initState() {
    super.initState();
    _entriesFuture = _load();
  }

  @override
  void didUpdateWidget(covariant UnpublishedEditors oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.kinds, widget.kinds)) {
      _entriesFuture = _load();
    }
  }

  Future<List<UnpublishedDraftEntry>> _load() async {
    final result = await _repository.listUnpublishedDrafts(widget.kinds);
    return result.isOk() ? result.value : const [];
  }

  Future<void> _discard(String scope) async {
    final result = await _repository.write(scope, null);
    if (!mounted) return;
    if (result.isErr()) {
      AppSnackBar.showError(context, 'Could not discard draft.');
      return;
    }
    setState(() {
      _entriesFuture = _load();
    });
  }

  List<Widget> _buildDraftBadges(
    BuildContext context,
    Map<String, dynamic> details,
  ) {
    final colors = context.appColors;
    final badges = <Widget>[];

    final difficultyName = details['difficulty'] as String?;
    if (difficultyName != null) {
      for (final difficulty in Difficulty.values) {
        if (difficulty.name == difficultyName) {
          badges.add(DifficultyBadge(difficulty: difficulty, isCompact: true));
          break;
        }
      }
    }

    final editorTypeName = details['editorType'] as String?;
    if (editorTypeName != null) {
      for (final editorType in EditorType.values) {
        if (editorType.name == editorTypeName) {
          badges.add(
            AppBadge(
              label: EnumDisplayNames.getEditorTypeDisplayName(editorType),
              color: colors.primary,
              isCompact: true,
            ),
          );
          break;
        }
      }
    }

    final scheduleTypeName = details['scheduleType'] as String?;
    if (scheduleTypeName != null) {
      for (final scheduleType in WorkoutPlanScheduleType.values) {
        if (scheduleType.name == scheduleTypeName) {
          badges.add(
            AppBadge(
              label: EnumDisplayNames.getWorkoutPlanScheduleTypeDisplayName(
                scheduleType,
              ),
              color: colors.primary,
              isCompact: true,
            ),
          );
          break;
        }
      }
    }

    return badges;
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
                  Builder(
                    builder: (context) {
                      final entry = entries[i];
                      final badges = _buildDraftBadges(context, entry.details);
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
                                    label: 'Resume ${entry.details["name"]}',
                                    icon: Icons.play_arrow,
                                    isDense: true,
                                    fullWidth: true,
                                    onPressed: () => widget.onSelect(entry),
                                  ),
                                ),
                                AppDeleteIconButton(
                                  tooltip: 'Discard draft',
                                  onDelete: () => _discard(entry.scope),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
