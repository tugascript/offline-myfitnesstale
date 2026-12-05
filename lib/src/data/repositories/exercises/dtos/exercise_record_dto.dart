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
import '../../../models/sqlite/exercise_record_model.dart';
import '../../../utils/dates.dart';
import '../../../utils/enums.dart';
import '../../../utils/exercise_record_details.dart';
import '../../core/dtos/dto.dart';
import '../../core/dtos/picture_dto.dart';
import '../../core/dtos/video_dto.dart';
import './exercise_dto.dart';

@immutable
final class ExerciseRecordDto extends Equatable
    implements ModelDto<ExerciseRecord> {
  @override
  final int id;
  final int exerciseId;
  final ExerciseRecordDetails details;
  final DateTime recordDate;
  final PictureDto? picture;
  final VideoDto? video;

  // Related data
  final ExerciseDto? exercise;

  const ExerciseRecordDto({
    required this.id,
    required this.exerciseId,
    required this.details,
    required this.recordDate,
    this.picture,
    this.video,
    this.exercise,
  });

  ExerciseType get type => details.type;

  T? getDetails<T extends ExerciseRecordDetails>() {
    final ExerciseRecordDetails current = details;
    return current is T ? current : null;
  }

  factory ExerciseRecordDto.fromModel(
    ExerciseRecord model, {
    required ExerciseRecordDetails details,
    ExerciseDto? exercise,
  }) {
    return ExerciseRecordDto(
      id: model.id!,
      exerciseId: model.exerciseId,
      details: details,
      recordDate: DateUtilities.getDateFromUnix(model.recordDate),
      picture: model.picture != null
          ? PictureDto.fromModel(model.picture!)
          : null,
      video: model.video != null ? VideoDto.fromModel(model.video!) : null,
      exercise: exercise,
    );
  }

  factory ExerciseRecordDto.empty({ExerciseType type = ExerciseType.strength}) {
    return ExerciseRecordDto(
      id: 0,
      exerciseId: 0,
      details: switch (type) {
        ExerciseType.strength => const StrengthExerciseRecordDetails(
          weight: 0,
          reps: 0,
          maxStrength: 0,
        ),
        ExerciseType.cardio => const CardioExerciseRecordDetails(
          mode: CardioBaseMode.units,
          quantity: 0,
          durationSecs: 0,
        ),
      },
      recordDate: DateTime.now(),
    );
  }

  @override
  ExerciseRecordDto copyWith({
    int? id,
    int? exerciseId,
    ExerciseRecordDetails? details,
    Nullable<PictureDto>? picture,
    Nullable<VideoDto>? video,
    Nullable<ExerciseDto>? exercise,
    DateTime? recordDate,
  }) {
    return ExerciseRecordDto(
      id: id ?? this.id,
      exerciseId: exerciseId ?? this.exerciseId,
      details: details ?? this.details,
      picture: picture != null ? picture.value : this.picture,
      video: video != null ? video.value : this.video,
      exercise: exercise != null ? exercise.value : this.exercise,
      recordDate: recordDate ?? this.recordDate,
    );
  }

  @override
  List<Object?> get props => [
    id,
    exerciseId,
    details,
    picture,
    video,
    exercise,
    recordDate,
  ];
}
