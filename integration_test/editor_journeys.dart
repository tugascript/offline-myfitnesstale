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

// Run the editor journeys in one simulator build.
import 'active_workout_journey_test.dart' as active_workout;
import 'editor_draft_and_plan_undo_journey_test.dart' as draft_and_undo;
import 'editor_modes_journey_test.dart' as modes;
import 'beta_workout_journey_test.dart' as workout;
import 'beta_workout_plan_journey_test.dart' as plan;

void main() {
  modes.main();
  workout.main();
  plan.main();
  active_workout.main();
  draft_and_undo.main();
}
