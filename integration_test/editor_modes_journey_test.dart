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

import 'package:myfitnesstale/src/data/repositories/exercises/exercise_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/exercise_input.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_model.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/editors/set_exercise_search_list.dart';

import 'support/device_test_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  for (final cardio in [false, true]) {
    final mode = cardio ? 'Cardio' : 'Advanced';
    testWidgets(
      '$mode draft stays private until the configured group is saved',
      (tester) async {
        final harness = DeviceTestHarness();
        addTearDown(() => harness.dispose(tester));
        await harness.launchFresh(tester);
        await harness.onboard(
          tester,
          name: 'Editor Journey',
          preloadWorkouts: false,
        );
        final db = await DatabaseHelper().db;
        if (cardio) {
          final result = await ExerciseRepository.create().createExercise(
            const ExerciseInput(
              name: 'A Journey Run',
              details: CardioExerciseDetails(
                defaultMode: CardioBaseMode.time,
                unitType: CardioUnitType.distance,
                unit: 'm',
              ),
            ),
          );
          expect(result.isOk(), isTrue);
        }
        final name = 'Journey $mode';
        Future<void> tap(Finder finder) async {
          await harness.pumpUntilFound(tester, finder);
          await tester.ensureVisible(finder.last);
          await tester.tap(finder.last);
          await tester.pump(const Duration(milliseconds: 450));
        }

        await harness.openQuickAction(
          tester,
          category: 'training',
          destination: 'workouts',
          page: find.byKey(const ValueKey('workout-add')),
        );
        await tap(find.byKey(const ValueKey('workout-add')));
        await harness.pumpUntilFound(tester, find.text('CREATE WORKOUT'));
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Name'),
          name,
        );
        await tap(find.byKey(const ValueKey('workout-form-editor-type')));
        await tap(find.text(mode));
        await tap(find.text('CREATE WORKOUT'));
        await tap(find.text(cardio ? 'ADD ACTIVITY' : 'ADD GROUP'));
        final type = cardio ? 'Interval' : 'Super';
        await tap(find.text(type));
        await tap(find.text('Add Exercise'));
        final list = find.byType(SetExerciseSearchList);
        await harness.pumpUntilFound(
          tester,
          find.byWidgetPredicate(
            (w) =>
                w is SetExerciseSearchList &&
                !w.isLoading &&
                w.exercises.isNotEmpty,
          ),
        );
        final choices = tester.widget<SetExerciseSearchList>(list).exercises;
        expect(choices, isNotEmpty);
        await tap(find.text(choices.first.name));
        if (!cardio) {
          expect(choices.length, greaterThanOrEqualTo(2));
          await tap(find.text(choices[1].name));
          await tap(find.text('ADD SELECTED'));
        }
        await tap(find.text('DONE'));
        expect(
          await db.query(Workout.table, where: 'name = ?', whereArgs: [name]),
          isEmpty,
        );
        await tap(find.text('SAVE'));
        await harness.pumpUntilFound(tester, find.text('START WORKOUT'));
        expect(
          await db.query(Workout.table, where: 'name = ?', whereArgs: [name]),
          hasLength(1),
        );
      },
    );
  }
}
