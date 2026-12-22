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

import 'package:equatable/equatable.dart';

import '../../../../utils/nullable.dart';
import '../../../models/sqlite/cardio_exercise_record_model.dart';
import '../../../utils/dates.dart';
import '../../../utils/enums.dart';
import '../../core/dtos/dto.dart';
import './exercise_dto.dart';

final class CardioExerciseRecordDto extends Equatable
    implements ModelDto<CardioExerciseRecord> {
  @override
  final int id;
  final int exerciseId;
  final CardioBaseMode mode;
  final int quantity;
  final int durationSecs;
  final int? rpe;
  final DateTime recordDate;

  // Related data
  final ExerciseDto? exercise;

  const CardioExerciseRecordDto({
    required this.id,
    required this.exerciseId,
    required this.mode,
    required this.quantity,
    required this.durationSecs,
    this.rpe,
    required this.recordDate,
    this.exercise,
  });

  /// Returns the average rate in `unit / minute` when both quantity and
  /// duration are positive, otherwise `null`.
  double? get ratePerMinute => (quantity > 0 && durationSecs > 0)
      ? quantity / (durationSecs / 60.0)
      : null;

  factory CardioExerciseRecordDto.fromModel(
    CardioExerciseRecord model, {
    ExerciseDto? exercise,
  }) {
    return CardioExerciseRecordDto(
      id: model.id!,
      exerciseId: model.exerciseId,
      mode: model.mode,
      quantity: model.quantity,
      durationSecs: model.durationSecs,
      rpe: model.rpe,
      recordDate: DateUtilities.getDateFromUnix(model.recordDate),
      exercise: exercise,
    );
  }

  factory CardioExerciseRecordDto.empty() {
    return CardioExerciseRecordDto(
      id: 0,
      exerciseId: 0,
      mode: CardioBaseMode.time,
      quantity: 0,
      durationSecs: 0,
      recordDate: DateTime.now(),
    );
  }

  @override
  CardioExerciseRecordDto copyWith({
    int? id,
    int? exerciseId,
    CardioBaseMode? mode,
    int? quantity,
    int? durationSecs,
    Nullable<int>? rpe,
    DateTime? recordDate,
    Nullable<ExerciseDto>? exercise,
  }) {
    return CardioExerciseRecordDto(
      id: id ?? this.id,
      exerciseId: exerciseId ?? this.exerciseId,
      mode: mode ?? this.mode,
      quantity: quantity ?? this.quantity,
      durationSecs: durationSecs ?? this.durationSecs,
      rpe: rpe != null ? rpe.value : this.rpe,
      recordDate: recordDate ?? this.recordDate,
      exercise: exercise != null ? exercise.value : this.exercise,
    );
  }

  @override
  List<Object?> get props => [
    id,
    exerciseId,
    mode,
    quantity,
    durationSecs,
    rpe,
    recordDate,
    exercise,
  ];
}
