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
import '../../../utils/enums.dart';
import '../../core/inputs/input.dart';

@immutable
final class CardioGoalInput extends Equatable
    implements ModelInput<CardioGoal> {
  final int exerciseId;
  final Nullable<String> name;
  final CardioBaseMode mode;
  final int targetQuantity;
  final int targetDurationSecs;
  final DateTime startDate;
  final ProgressStatus status;
  final Nullable<DateTime> completedAt;

  const CardioGoalInput({
    required this.exerciseId,
    this.name = const Nullable(null),
    required this.mode,
    required this.targetQuantity,
    required this.targetDurationSecs,
    required this.startDate,
    this.status = ProgressStatus.inProgress,
    this.completedAt = const Nullable(null),
  });

  @override
  List<Object?> get props => [
    exerciseId,
    name,
    mode,
    targetQuantity,
    targetDurationSecs,
    startDate,
    status,
    completedAt,
  ];
}
