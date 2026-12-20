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

final class CardioSetExerciseEditorData {
  static int _nextInternalId = 0;
  final int internalId;
  int? id;
  int position;
  int? exerciseId;
  String? exerciseName;
  CardioBaseMode? exerciseDefaultMode;
  CardioUnitType? exerciseUnitType;
  String? exerciseUnit;
  CardioBaseMode mode;
  int quantity;
  int restSecs;

  CardioSetExerciseEditorData({
    this.id,
    required this.position,
    this.exerciseId,
    this.exerciseName,
    this.exerciseDefaultMode,
    this.exerciseUnitType,
    this.exerciseUnit,
    required this.mode,
    required this.quantity,
    this.restSecs = 0,
    int? internalId,
  }) : internalId = internalId ?? --_nextInternalId;

  Map<String, Object?> toDraft() => {
    'id': id,
    'position': position,
    'exerciseId': exerciseId,
    'exerciseName': exerciseName,
    'exerciseDefaultMode': exerciseDefaultMode?.name,
    'exerciseUnitType': exerciseUnitType?.name,
    'exerciseUnit': exerciseUnit,
    'mode': mode.name,
    'quantity': quantity,
    'restSecs': restSecs,
  };

  factory CardioSetExerciseEditorData.fromDraft(Map<String, dynamic> map) =>
      CardioSetExerciseEditorData(
        id: map['id'] as int?,
        position: map['position'] as int,
        exerciseId: map['exerciseId'] as int?,
        exerciseName: map['exerciseName'] as String?,
        exerciseDefaultMode: map['exerciseDefaultMode'] == null
            ? null
            : CardioBaseMode.values.byName(
                map['exerciseDefaultMode'] as String,
              ),
        exerciseUnitType: map['exerciseUnitType'] == null
            ? null
            : CardioUnitType.values.byName(map['exerciseUnitType'] as String),
        exerciseUnit: map['exerciseUnit'] as String?,
        mode: CardioBaseMode.values.byName(map['mode'] as String),
        quantity: map['quantity'] as int,
        restSecs: map['restSecs'] as int,
      );

  CardioSetExerciseEditorData copy({bool clearIds = false}) =>
      CardioSetExerciseEditorData(
        internalId: clearIds ? null : internalId,
        id: clearIds ? null : id,
        position: position,
        exerciseId: exerciseId,
        exerciseName: exerciseName,
        exerciseDefaultMode: exerciseDefaultMode,
        exerciseUnitType: exerciseUnitType,
        exerciseUnit: exerciseUnit,
        mode: mode,
        quantity: quantity,
        restSecs: restSecs,
      );
}

final class CardioSetEditorData {
  static int _nextInternalId = 0;
  final int internalId;
  int? id;
  int position;
  CardioSetType setType;
  int restSecs;
  int rounds;
  List<CardioSetExerciseEditorData> exercises;

  CardioSetEditorData({
    this.id,
    required this.position,
    required this.setType,
    this.restSecs = 0,
    this.rounds = 1,
    this.exercises = const [],
    int? internalId,
  }) : internalId = internalId ?? --_nextInternalId;

  Map<String, Object?> toDraft() => {
    'id': id,
    'position': position,
    'setType': setType.name,
    'restSecs': restSecs,
    'rounds': rounds,
    'exercises': exercises.map((v) => v.toDraft()).toList(),
  };

  factory CardioSetEditorData.fromDraft(Map<String, dynamic> map) =>
      CardioSetEditorData(
        id: map['id'] as int?,
        position: map['position'] as int,
        setType: CardioSetType.values.byName(map['setType'] as String),
        restSecs: map['restSecs'] as int,
        rounds: map['rounds'] as int,
        exercises: (map['exercises'] as List)
            .map(
              (v) => CardioSetExerciseEditorData.fromDraft(
                v as Map<String, dynamic>,
              ),
            )
            .toList(),
      );

  CardioSetEditorData copy({bool clearIds = false}) => CardioSetEditorData(
    internalId: clearIds ? null : internalId,
    id: clearIds ? null : id,
    position: position,
    setType: setType,
    restSecs: restSecs,
    rounds: rounds,
    exercises: exercises.map((e) => e.copy(clearIds: clearIds)).toList(),
  );
}
