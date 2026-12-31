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
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../data/repositories/workouts/inputs/workout_input.dart';
import '../../../../common/common.dart';
import '../../../view_models/workout_cubit.dart';
import './workout_draft_metadata.dart';

class WorkoutEditorWorkspace extends StatelessWidget {
  final EditorWorkspaceController? controller;
  final int workoutId;
  final String? draftScope;
  final int revision;
  final WorkoutInput? creation;
  final Map<String, Object?>? savedMetadata;
  final Widget header;
  final bool editingHeader;
  final bool autoResume;
  final bool startsDirty;
  final bool skipResume;
  final VoidCallback? onDraftDiscarded;
  final ValueChanged<Map<String, dynamic>>? restoreMetadata;
  final String sectionTitle;
  final int? itemCount;
  final Widget Function(BuildContext context, bool disabled)?
  sectionTrailingBuilder;
  final Widget Function(BuildContext context, bool disabled)? bottomBarBuilder;
  final VoidCallback? onBackOverride;
  final VoidCallback? onBeforeSave;
  final VoidCallback? onBeforeLeave;
  final String addLabel;
  final VoidCallback onAdd;
  final Future<bool> Function() onSave;
  final bool busy;
  final ValueListenable<int> dataVersion;
  final List<Map<String, Object?>> Function() buildItems;
  final List<Map<String, Object?>> Function()? buildBaselineItems;
  final ValueChanged<List<Map<String, dynamic>>> onRestore;
  final Widget sliver;
  final ScrollController? scrollController;

  const WorkoutEditorWorkspace({
    super.key,
    this.controller,
    required this.workoutId,
    this.draftScope,
    required this.revision,
    this.creation,
    this.savedMetadata,
    required this.header,
    required this.editingHeader,
    required this.autoResume,
    this.startsDirty = false,
    this.skipResume = false,
    this.onDraftDiscarded,
    this.restoreMetadata,
    required this.sectionTitle,
    this.itemCount,
    this.sectionTrailingBuilder,
    this.bottomBarBuilder,
    this.onBackOverride,
    this.onBeforeSave,
    this.onBeforeLeave,
    required this.addLabel,
    required this.onAdd,
    required this.onSave,
    required this.busy,
    required this.dataVersion,
    required this.buildItems,
    this.buildBaselineItems,
    required this.onRestore,
    required this.sliver,
    this.scrollController,
  });

  @override
  Widget build(BuildContext context) {
    final details = creation;
    final resolvedScope = draftScope ?? existingWorkoutScope(workoutId);

    return EditorWorkspace(
      controller: controller,
      scope: resolvedScope,
      title: workoutId == 0 ? 'Create Workout' : 'Edit Workout',
      sectionTitle: sectionTitle,
      itemCount: itemCount,
      sectionTrailingBuilder: sectionTrailingBuilder,
      bottomBarBuilder: bottomBarBuilder,
      onBackOverride: onBackOverride,
      onBeforeSave: onBeforeSave,
      onBeforeLeave: onBeforeLeave,
      header: header,
      editingHeader: editingHeader,
      autoResume: autoResume,
      isUnpublished: workoutId == 0,
      startsDirty: startsDirty,
      skipResume: skipResume,
      onDraftDiscarded: onDraftDiscarded,
      revision: revision.toString(),
      metadata: workoutInputToDraftMetadata(details),
      baselineMetadata: savedMetadata,
      restoreMetadata: restoreMetadata,
      saveMetadata: workoutId == 0 || details == null
          ? null
          : () async {
              final cubit = context.read<WorkoutCubit>();
              await cubit.updateWorkout(workoutId, details);
              return cubit.state.error == null;
            },
      dataVersion: dataVersion,
      buildItems: buildItems,
      buildBaselineItems: buildBaselineItems,
      restore: onRestore,
      add: onAdd,
      addLabel: addLabel,
      save: onSave,
      busy: busy,
      sliver: sliver,
      scrollController: scrollController,
    );
  }
}
