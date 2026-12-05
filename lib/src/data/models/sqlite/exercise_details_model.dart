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

import '../../utils/exercise_details.dart';
import 'model.dart';

/// SQLite exercise-subtype entity contract for models convertible to and from
/// [ExerciseDetails] subtype [T].
///
/// Concrete subtype models should also declare:
/// - `static const String table`
/// - `static final String tableCreate`
/// - `factory Foo.fromMap(Map<String, Object?> map)`
/// - `factory Foo.fromJson(Map<String, dynamic> json)`
/// - `factory Foo.create({...})`
/// - `factory Foo.fromDetails({required int exerciseId, required T details})`
abstract interface class ExerciseDetailsModel<T extends ExerciseDetails>
    implements Model {
  int get exerciseId;

  T toDetails();

  @override
  ExerciseDetailsModel<T> copyWith();
}
