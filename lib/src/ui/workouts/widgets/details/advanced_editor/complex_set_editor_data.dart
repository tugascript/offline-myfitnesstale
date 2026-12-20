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

import '../../../../../data/utils/enums.dart';
import '../../../../../data/utils/json_data.dart';
import '../basic_editor/set_editor_data.dart';
import '../editors/exercise_target_editor_data.dart';

final class AlternativeExerciseData {
  final int id;
  final String name;

  const AlternativeExerciseData({required this.id, required this.name});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AlternativeExerciseData &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name;

  @override
  int get hashCode => id.hashCode ^ name.hashCode;

  Map<String, Object?> toDraft() => {'id': id, 'name': name};

  factory AlternativeExerciseData.fromDraft(Map<String, dynamic> map) =>
      AlternativeExerciseData(
        id: map['id'] as int,
        name: map['name'] as String,
      );
}

final class ComplexSetExerciseEditorData {
  static int _nextInternalId = 0;
  final int internalId;
  int? id;
  int position;
  int minReps;
  int? maxReps;
  bool toMaxReps;
  WorkoutSetExerciseDifficulty? difficulty;
  int? exerciseId;
  String? exerciseName;
  MuscleGroup? exerciseMuscleGroup;
  Set<AlternativeExerciseData> alternativeExercises;
  List<ExerciseTargetEditorData> targets;
  bool targetsModified;

  ComplexSetExerciseEditorData({
    this.id,
    required this.position,
    required this.minReps,
    this.maxReps,
    required this.toMaxReps,
    this.difficulty,
    this.exerciseId,
    this.exerciseName,
    this.exerciseMuscleGroup,
    this.alternativeExercises = const {},
    this.targets = const [],
    this.targetsModified = false,
    int? internalId,
  }) : internalId = internalId ?? --_nextInternalId;

  Map<String, Object?> toDraft() => {
    'id': id,
    'position': position,
    'minReps': minReps,
    'maxReps': maxReps,
    'toMaxReps': toMaxReps,
    'difficulty': difficulty?.toMap(),
    'exerciseId': exerciseId,
    'exerciseName': exerciseName,
    'exerciseMuscleGroup': exerciseMuscleGroup?.name,
    'alternativeExercises': alternativeExercises
        .map((v) => v.toDraft())
        .toList(),
    'targets': targets.map((v) => v.toDraft()).toList(),
    'targetsModified': targetsModified,
  };

  factory ComplexSetExerciseEditorData.fromDraft(Map<String, dynamic> map) =>
      ComplexSetExerciseEditorData(
        id: map['id'] as int?,
        position: map['position'] as int,
        minReps: map['minReps'] as int,
        maxReps: map['maxReps'] as int?,
        toMaxReps: map['toMaxReps'] as bool,
        difficulty: map['difficulty'] == null
            ? null
            : WorkoutSetExerciseDifficulty.fromMap(
                map['difficulty'] as Map<String, dynamic>,
              ),
        exerciseId: map['exerciseId'] as int?,
        exerciseName: map['exerciseName'] as String?,
        exerciseMuscleGroup: map['exerciseMuscleGroup'] == null
            ? null
            : MuscleGroup.values.byName(map['exerciseMuscleGroup'] as String),
        alternativeExercises: (map['alternativeExercises'] as List)
            .map(
              (v) =>
                  AlternativeExerciseData.fromDraft(v as Map<String, dynamic>),
            )
            .toSet(),
        targets: (map['targets'] as List)
            .map(
              (v) =>
                  ExerciseTargetEditorData.fromDraft(v as Map<String, dynamic>),
            )
            .toList(),
        targetsModified: map['targetsModified'] as bool,
      );

  ComplexSetExerciseEditorData copy({bool clearIds = false}) =>
      ComplexSetExerciseEditorData(
        internalId: clearIds ? null : internalId,
        id: clearIds ? null : id,
        position: position,
        minReps: minReps,
        maxReps: maxReps,
        toMaxReps: toMaxReps,
        difficulty: difficulty,
        exerciseId: exerciseId,
        exerciseName: exerciseName,
        exerciseMuscleGroup: exerciseMuscleGroup,
        alternativeExercises: Set<AlternativeExerciseData>.from(
          alternativeExercises,
        ),
        targets: targets.map((t) => t.copy()).toList(),
        targetsModified: clearIds ? true : targetsModified,
      );
}

final class ComplexSetEditorData {
  static int _nextInternalId = 0;
  final int internalId;
  int? id;
  WorkoutSetType setType;
  int position;
  int minSets;
  int? maxSets;
  int recommendedRestSecs;
  int? maxRestSecs;
  List<ComplexSetExerciseEditorData> exercises;

  ComplexSetEditorData({
    this.id,
    required this.position,
    required this.minSets,
    this.maxSets,
    required this.recommendedRestSecs,
    this.maxRestSecs,
    required this.setType,
    this.exercises = const [],
    int? internalId,
  }) : internalId = internalId ?? --_nextInternalId;

  Map<String, Object?> toDraft() => {
    'id': id,
    'setType': setType.name,
    'position': position,
    'minSets': minSets,
    'maxSets': maxSets,
    'recommendedRestSecs': recommendedRestSecs,
    'maxRestSecs': maxRestSecs,
    'exercises': exercises.map((v) => v.toDraft()).toList(),
  };

  factory ComplexSetEditorData.fromDraft(Map<String, dynamic> map) =>
      ComplexSetEditorData(
        id: map['id'] as int?,
        setType: WorkoutSetType.values.byName(map['setType'] as String),
        position: map['position'] as int,
        minSets: map['minSets'] as int,
        maxSets: map['maxSets'] as int?,
        recommendedRestSecs: map['recommendedRestSecs'] as int,
        maxRestSecs: map['maxRestSecs'] as int?,
        exercises: (map['exercises'] as List)
            .map(
              (v) => ComplexSetExerciseEditorData.fromDraft(
                v as Map<String, dynamic>,
              ),
            )
            .toList(),
      );

  ComplexSetEditorData copy({bool clearIds = false}) => ComplexSetEditorData(
    internalId: clearIds ? null : internalId,
    id: clearIds ? null : id,
    position: position,
    minSets: minSets,
    maxSets: maxSets,
    recommendedRestSecs: recommendedRestSecs,
    maxRestSecs: maxRestSecs,
    setType: setType,
    exercises: exercises.map((e) => e.copy(clearIds: clearIds)).toList(),
  );
}

List<ComplexSetEditorData> basicSetsToComplexSets(List<SetEditorData> sets) {
  return [
    for (int i = 0; i < sets.length; i++)
      ComplexSetEditorData(
        id: sets[i].id,
        position: i + 1,
        setType: WorkoutSetType.standard,
        minSets: sets[i].minSets,
        maxSets: sets[i].maxSets > 0 ? sets[i].maxSets : null,
        recommendedRestSecs: sets[i].recommendedRestSecs,
        maxRestSecs: sets[i].maxRestSecs > 0 ? sets[i].maxRestSecs : null,
        exercises: [
          ComplexSetExerciseEditorData(
            id: sets[i].setExerciseId,
            position: 1,
            minReps: sets[i].minReps,
            maxReps: sets[i].maxReps > 0 ? sets[i].maxReps : null,
            toMaxReps: sets[i].toMaxReps,
            exerciseId: sets[i].exerciseId,
            exerciseName: sets[i].exerciseName,
            exerciseMuscleGroup: sets[i].exerciseMuscleGroup,
            targets: sets[i].targets.map((t) => t.copy()).toList(),
            targetsModified: sets[i].targetsModified,
          ),
        ],
      ),
  ];
}
