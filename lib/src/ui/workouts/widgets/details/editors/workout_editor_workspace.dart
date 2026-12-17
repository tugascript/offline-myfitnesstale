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
  final int workoutId;
  final String? draftScope;
  final int revision;
  final WorkoutInput? creation;
  final Widget header;
  final bool editingHeader;
  final bool autoResume;
  final bool initiallyDirty;
  final bool forceFullSave;
  final bool skipResume;
  final VoidCallback? onDraftDiscarded;
  final ValueChanged<Map<String, dynamic>>? restoreMetadata;
  final String sectionTitle;
  final int? itemCount;
  final String addLabel;
  final VoidCallback onAdd;
  final Future<bool> Function() onSave;
  final bool busy;
  final int? dataVersion;
  final ValueListenable<int>? dataVersionListenable;
  final List<Map<String, Object?>> Function() buildItems;
  final ValueChanged<List<Map<String, dynamic>>> onRestore;
  final Widget? child;
  final Widget? sliver;
  final ScrollController? scrollController;

  const WorkoutEditorWorkspace({
    super.key,
    required this.workoutId,
    this.draftScope,
    required this.revision,
    this.creation,
    required this.header,
    required this.editingHeader,
    required this.autoResume,
    this.initiallyDirty = false,
    this.forceFullSave = false,
    this.skipResume = false,
    this.onDraftDiscarded,
    this.restoreMetadata,
    required this.sectionTitle,
    this.itemCount,
    required this.addLabel,
    required this.onAdd,
    required this.onSave,
    required this.busy,
    this.dataVersion,
    this.dataVersionListenable,
    required this.buildItems,
    required this.onRestore,
    this.child,
    this.sliver,
    this.scrollController,
  }) : assert(child != null || sliver != null);

  @override
  Widget build(BuildContext context) {
    final details = creation;
    final resolvedScope = draftScope ?? existingWorkoutScope(workoutId);

    return EditorWorkspace(
      scope: resolvedScope,
      title: workoutId == 0 ? 'Create Workout' : 'Edit Workout',
      sectionTitle: sectionTitle,
      itemCount: itemCount,
      header: header,
      editingHeader: editingHeader,
      autoResume: autoResume,
      isUnpublished: workoutId == 0,
      initiallyDirty: initiallyDirty,
      forceFullSave: forceFullSave,
      skipResume: skipResume,
      onDraftDiscarded: onDraftDiscarded,
      revision: revision.toString(),
      metadata: workoutInputToDraftMetadata(details),
      restoreMetadata: restoreMetadata,
      saveMetadata: workoutId == 0 || details == null
          ? null
          : () async {
              final cubit = context.read<WorkoutCubit>();
              await cubit.updateWorkout(workoutId, details);
              return cubit.state.error == null;
            },
      dataVersion: dataVersion,
      dataVersionListenable: dataVersionListenable,
      buildItems: buildItems,
      restore: onRestore,
      add: onAdd,
      addLabel: addLabel,
      save: onSave,
      busy: busy,
      sliver: sliver,
      scrollController: scrollController,
      child: child,
    );
  }
}
