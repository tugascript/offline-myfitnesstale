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

import '../../../../../data/utils/enums.dart';
import '../editors/exercise_target_editor_data.dart';

enum SetEditorDataStatus { initial, pending, created }

final class SetEditorData {
  int? id;
  final int internalId;
  int position;
  int minSets;
  int maxSets;
  int minReps;
  int maxReps;
  bool toMaxReps;
  int recommendedRestSecs;
  int maxRestSecs;
  int? setExerciseId;
  int? exerciseId;
  String? exerciseName;
  MuscleGroup? exerciseMuscleGroup;
  SetEditorDataStatus status;
  List<ExerciseTargetEditorData> targets;
  bool targetsModified;

  SetEditorData({
    required this.id,
    required this.position,
    required this.minSets,
    required this.maxSets,
    required this.minReps,
    required this.maxReps,
    required this.toMaxReps,
    required this.recommendedRestSecs,
    required this.maxRestSecs,
    required this.setExerciseId,
    required this.exerciseId,
    required this.exerciseName,
    this.exerciseMuscleGroup,
    required this.status,
    this.targets = const [],
    this.targetsModified = false,
    int? internalId,
  }) : internalId = internalId ?? UniqueKey().hashCode;

  Map<String, Object?> toDraft() => {
    'id': id,
    'position': position,
    'minSets': minSets,
    'maxSets': maxSets,
    'minReps': minReps,
    'maxReps': maxReps,
    'toMaxReps': toMaxReps,
    'recommendedRestSecs': recommendedRestSecs,
    'maxRestSecs': maxRestSecs,
    'setExerciseId': setExerciseId,
    'exerciseId': exerciseId,
    'exerciseName': exerciseName,
    'exerciseMuscleGroup': exerciseMuscleGroup?.name,
    'status': status.name,
    'targets': targets.map((v) => v.toDraft()).toList(),
    'targetsModified': targetsModified,
  };

  factory SetEditorData.fromDraft(Map<String, dynamic> map) => SetEditorData(
    id: map['id'] as int?,
    position: map['position'] as int,
    minSets: map['minSets'] as int,
    maxSets: map['maxSets'] as int,
    minReps: map['minReps'] as int,
    maxReps: map['maxReps'] as int,
    toMaxReps: map['toMaxReps'] as bool,
    recommendedRestSecs: map['recommendedRestSecs'] as int,
    maxRestSecs: map['maxRestSecs'] as int,
    setExerciseId: map['setExerciseId'] as int?,
    exerciseId: map['exerciseId'] as int?,
    exerciseName: map['exerciseName'] as String?,
    exerciseMuscleGroup: map['exerciseMuscleGroup'] == null
        ? null
        : MuscleGroup.values.byName(map['exerciseMuscleGroup'] as String),
    status: SetEditorDataStatus.values.byName(map['status'] as String),
    targets: (map['targets'] as List)
        .map(
          (v) => ExerciseTargetEditorData.fromDraft(v as Map<String, dynamic>),
        )
        .toList(),
    targetsModified: map['targetsModified'] as bool,
  );

  SetEditorData copy({bool clearIds = false}) => SetEditorData(
    internalId: clearIds ? null : internalId,
    id: clearIds ? null : id,
    position: position,
    minSets: minSets,
    maxSets: maxSets,
    minReps: minReps,
    maxReps: maxReps,
    toMaxReps: toMaxReps,
    recommendedRestSecs: recommendedRestSecs,
    maxRestSecs: maxRestSecs,
    setExerciseId: clearIds ? null : setExerciseId,
    exerciseId: exerciseId,
    exerciseName: exerciseName,
    exerciseMuscleGroup: exerciseMuscleGroup,
    status: clearIds ? SetEditorDataStatus.pending : status,
    targets: targets.map((t) => t.copy()).toList(),
    targetsModified: clearIds ? true : targetsModified,
  );
}
