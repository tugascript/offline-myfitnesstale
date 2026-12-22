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

import '../../../../data/repositories/workouts/dtos/training_analytics_dto.dart';
import '../../../../utils/nullable.dart';
import '../../../core/view_models/states/common_state.dart';

final class TrainingAnalyticsState extends Equatable {
  final int selectedWeeks;
  final bool isLoading;
  final TrainingAnalyticsDto? analytics;
  final ErrorState? error;

  const TrainingAnalyticsState({
    this.selectedWeeks = 4,
    this.isLoading = false,
    this.analytics,
    this.error,
  });

  factory TrainingAnalyticsState.initial() => const TrainingAnalyticsState();

  TrainingAnalyticsState copyWith({
    int? selectedWeeks,
    bool? isLoading,
    Nullable<TrainingAnalyticsDto>? analytics,
    Nullable<ErrorState>? error,
  }) {
    return TrainingAnalyticsState(
      selectedWeeks: selectedWeeks ?? this.selectedWeeks,
      isLoading: isLoading ?? this.isLoading,
      analytics: analytics != null ? analytics.value : this.analytics,
      error: error != null ? error.value : this.error,
    );
  }

  @override
  List<Object?> get props => [selectedWeeks, isLoading, analytics, error];
}
