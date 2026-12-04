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
import 'package:flutter/foundation.dart';

import '../../../../utils/nullable.dart';
import '../../../models/sqlite/cardio_goal_model.dart';
import '../../../utils/dates.dart';
import '../../../utils/enums.dart';
import '../../core/dtos/dto.dart';
import './exercise_dto.dart';

@immutable
final class CardioGoalDto extends Equatable implements ModelDto<CardioGoal> {
  @override
  final int id;
  final String? name;
  final CardioBaseMode mode;
  final int targetQuantity;
  final int targetDurationSecs;
  final int exerciseId;
  final ProgressStatus status;
  final DateTime startDate;
  final DateTime? completedAt;

  // Related data
  final ExerciseDto? exercise;

  const CardioGoalDto({
    required this.id,
    this.name,
    required this.mode,
    required this.targetQuantity,
    required this.targetDurationSecs,
    required this.exerciseId,
    required this.status,
    required this.startDate,
    this.completedAt,
    this.exercise,
  });

  factory CardioGoalDto.fromModel(CardioGoal model, {ExerciseDto? exercise}) {
    return CardioGoalDto(
      id: model.id!,
      name: model.name,
      mode: model.mode,
      targetQuantity: model.targetQuantity,
      targetDurationSecs: model.targetDurationSecs,
      exerciseId: model.exerciseId,
      status: model.status,
      startDate: DateUtilities.getDateFromUnix(model.startDate),
      completedAt: model.completedAt != null
          ? DateUtilities.getDateFromUnix(model.completedAt!)
          : null,
      exercise: exercise,
    );
  }

  @override
  CardioGoalDto copyWith({
    int? id,
    Nullable<String>? name,
    CardioBaseMode? mode,
    int? targetQuantity,
    int? targetDurationSecs,
    int? exerciseId,
    ProgressStatus? status,
    DateTime? startDate,
    Nullable<DateTime>? completedAt,
    Nullable<ExerciseDto>? exercise,
  }) {
    return CardioGoalDto(
      id: id ?? this.id,
      name: name != null ? name.value : this.name,
      mode: mode ?? this.mode,
      targetQuantity: targetQuantity ?? this.targetQuantity,
      targetDurationSecs: targetDurationSecs ?? this.targetDurationSecs,
      exerciseId: exerciseId ?? this.exerciseId,
      status: status ?? this.status,
      startDate: startDate ?? this.startDate,
      completedAt: completedAt != null ? completedAt.value : this.completedAt,
      exercise: exercise != null ? exercise.value : this.exercise,
    );
  }

  @override
  List<Object?> get props => [
    id,
    name,
    mode,
    targetQuantity,
    targetDurationSecs,
    exerciseId,
    status,
    startDate,
    completedAt,
    exercise,
  ];
}
