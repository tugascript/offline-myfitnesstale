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

import '../../../../core/utils/converters.dart';

String formatSetCountRange(int minSets, int? maxSets) {
  if (maxSets != null && maxSets > minSets) {
    return '$minSets–$maxSets sets';
  }
  return '$minSets sets';
}

String formatRepCountRange(
  int minReps,
  int? maxReps, {
  required bool toMaxReps,
}) {
  if (toMaxReps) return '$minReps+ reps';
  if (maxReps != null && maxReps > minReps) {
    return '$minReps–$maxReps reps';
  }
  return '$minReps reps';
}

String formatRestDurationRange(int minSecs, int? maxSecs) {
  final minRest = Converters.formatDuration(minSecs);
  if (maxSecs != null && maxSecs > minSecs) {
    return '$minRest–${Converters.formatDuration(maxSecs)} rest';
  }
  return '$minRest rest';
}
