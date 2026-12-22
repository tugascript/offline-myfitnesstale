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

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/repositories/workouts/workout_record_repository.dart';
import '../../../utils/nullable.dart';
import '../../core/view_models/states/common_state.dart';
import 'states/training_analytics_state.dart';

class TrainingAnalyticsCubit extends Cubit<TrainingAnalyticsState> {
  static const Set<int> supportedWindows = {4, 8, 12};

  final WorkoutRecordRepository _workoutRecordRepository;
  int _requestId = 0;

  TrainingAnalyticsCubit({required this._workoutRecordRepository})
    : super(TrainingAnalyticsState.initial());

  Future<void> loadAnalytics({int? weeks, DateTime? now}) async {
    final requestedWeeks = weeks ?? state.selectedWeeks;
    final targetWeeks = supportedWindows.contains(requestedWeeks)
        ? requestedWeeks
        : 4;
    final requestId = ++_requestId;
    emit(
      state.copyWith(
        selectedWeeks: targetWeeks,
        isLoading: true,
        error: const Nullable(null),
      ),
    );

    final result = await _workoutRecordRepository.getTrainingAnalytics(
      weeks: targetWeeks,
      now: now,
    );
    if (isClosed || _requestId != requestId) return;

    if (result.isErr()) {
      emit(
        state.copyWith(
          isLoading: false,
          error: Nullable(
            ErrorState(
              type: result.error.type.name,
              description: result.error.description,
            ),
          ),
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        isLoading: false,
        analytics: Nullable(result.value),
        error: const Nullable(null),
      ),
    );
  }
}
