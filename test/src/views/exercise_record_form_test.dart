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

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/records/editors/exercise_record_form.dart';

Widget _wrapForm(Widget child) => MaterialApp(
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

void main() {
  testWidgets(
    'confirming the same calendar day stays clean and preserves timestamp',
    (tester) async {
      final initialDate = DateTime(2026, 12, 20, 14, 35, 12);
      final dirtyEvents = <bool>[];
      DateTime? submittedDate;

      await tester.pumpWidget(
        _wrapForm(
          ExerciseRecordForm(
            units: Units.metric,
            exerciseId: 1,
            isLoading: false,
            submitLabel: 'SAVE RECORD',
            initialDate: initialDate,
            initialWeight: 80000,
            initialReps: 8,
            onDirtyChanged: dirtyEvents.add,
            onSubmit:
                ({
                  required exerciseId,
                  required weight,
                  required reps,
                  required date,
                }) {
                  submittedDate = date;
                },
          ),
        ),
      );

      final dateField = tester.widget<AppDatePickerField>(
        find.byType(AppDatePickerField),
      );
      dateField.onDateSelected!(DateTime(2026, 12, 20));
      await tester.pump();

      expect(dirtyEvents, isEmpty);

      await tester.tap(find.text('SAVE RECORD'));
      await tester.pump();

      expect(submittedDate, equals(initialDate));
    },
  );

  testWidgets(
    'late prefill still fills weight and reps after user only changes date',
    (tester) async {
      final initialDate = DateTime(2026, 12, 20, 14, 35, 12);
      final pickedDate = DateTime(2026, 12, 18);
      int? submittedWeight;
      int? submittedReps;
      DateTime? submittedDate;

      Widget buildForm({int? initialWeight, int initialReps = 1}) {
        return _wrapForm(
          ExerciseRecordForm(
            units: Units.metric,
            exerciseId: 1,
            isLoading: false,
            submitLabel: 'SAVE RECORD',
            initialDate: initialDate,
            initialWeight: initialWeight,
            initialReps: initialReps,
            onSubmit:
                ({
                  required exerciseId,
                  required weight,
                  required reps,
                  required date,
                }) {
                  submittedWeight = weight;
                  submittedReps = reps;
                  submittedDate = date;
                },
          ),
        );
      }

      await tester.pumpWidget(buildForm());

      final dateField = tester.widget<AppDatePickerField>(
        find.byType(AppDatePickerField),
      );
      dateField.onDateSelected!(pickedDate);
      await tester.pump();

      // Late latest-record fetch arrives after user only edited date.
      await tester.pumpWidget(buildForm(initialWeight: 92500, initialReps: 6));
      await tester.pump();

      expect(find.text('92.50'), findsOneWidget);

      await tester.tap(find.text('SAVE RECORD'));
      await tester.pump();

      expect(submittedWeight, 92500);
      expect(submittedReps, 6);
      expect(submittedDate, equals(pickedDate));
    },
  );

  testWidgets(
    'late prefill fills unedited weight without overwriting user-edited reps',
    (tester) async {
      final initialDate = DateTime(2026, 12, 20, 14, 35, 12);
      int? submittedWeight;
      int? submittedReps;

      Widget buildForm({int? initialWeight, int initialReps = 1}) {
        return _wrapForm(
          ExerciseRecordForm(
            units: Units.metric,
            exerciseId: 1,
            isLoading: false,
            submitLabel: 'SAVE RECORD',
            initialDate: initialDate,
            initialWeight: initialWeight,
            initialReps: initialReps,
            onSubmit:
                ({
                  required exerciseId,
                  required weight,
                  required reps,
                  required date,
                }) {
                  submittedWeight = weight;
                  submittedReps = reps;
                },
          ),
        );
      }

      await tester.pumpWidget(buildForm());

      final repsField = tester.widget<AppWheelPickerField>(
        find.byType(AppWheelPickerField),
      );
      repsField.onSelected!([5]);
      await tester.pump();

      // Late latest-record fetch arrives after user changed reps.
      await tester.pumpWidget(buildForm(initialWeight: 60000, initialReps: 10));
      await tester.pump();

      await tester.tap(find.text('SAVE RECORD'));
      await tester.pump();

      expect(submittedWeight, 60000);
      expect(submittedReps, 5);
    },
  );
}
