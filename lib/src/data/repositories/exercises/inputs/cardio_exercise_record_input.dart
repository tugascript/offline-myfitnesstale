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
import '../../../utils/enums.dart';
import '../../core/inputs/input.dart';

final class CardioExerciseRecordInput extends Equatable
    implements ModelInput<CardioExerciseRecord> {
  final int exerciseId;
  final CardioBaseMode mode;
  final int quantity;
  final int durationSecs;
  final Nullable<int> rpe;
  final DateTime recordDate;

  const CardioExerciseRecordInput({
    required this.exerciseId,
    required this.mode,
    required this.quantity,
    required this.durationSecs,
    this.rpe = const Nullable<int>(null),
    required this.recordDate,
  });

  @override
  List<Object?> get props => [
    exerciseId,
    mode,
    quantity,
    durationSecs,
    rpe,
    recordDate,
  ];
}
