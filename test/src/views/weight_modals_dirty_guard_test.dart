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
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/repositories/profile/profile_repository.dart';
import 'package:myfitnesstale/src/data/repositories/weight/dtos/weight_goal_dto.dart';
import 'package:myfitnesstale/src/data/repositories/weight/dtos/weight_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/weight/weight_record_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/home/view_models/profile_cubit.dart';
import 'package:myfitnesstale/src/ui/weight/view_models/weight_record_cubit.dart';
import 'package:myfitnesstale/src/ui/weight/widgets/goal/editor/create_weight_goal_modal.dart';
import 'package:myfitnesstale/src/ui/weight/widgets/goal/editor/edit_weight_goal_modal.dart';
import 'package:myfitnesstale/src/ui/weight/widgets/records/editor/create_weight_record_modal.dart';
import 'package:myfitnesstale/src/ui/weight/widgets/records/editor/edit_weight_record_modal.dart';
import 'package:myfitnesstale/src/ui/weight/widgets/records/editor/weight_record_form.dart';

Widget _wrapModal({
  required WeightRecordCubit weightCubit,
  required ProfileCubit profileCubit,
  required Widget child,
}) {
  return MultiBlocProvider(
    providers: [
      BlocProvider<WeightRecordCubit>.value(value: weightCubit),
      BlocProvider<ProfileCubit>.value(value: profileCubit),
    ],
    child: MaterialApp(home: Scaffold(body: child)),
  );
}

void main() {
  late WeightRecordCubit weightCubit;
  late ProfileCubit profileCubit;

  setUp(() {
    weightCubit = WeightRecordCubit(
      weightRecordRepository: WeightRecordRepository.create(),
    );
    profileCubit = ProfileCubit(profileRepository: ProfileRepository.create());
  });

  tearDown(() async {
    await weightCubit.close();
    await profileCubit.close();
  });

  testWidgets(
    'CreateWeightRecordModal passes isDirty to AppGuardedModal on edit and revert',
    (tester) async {
      await tester.pumpWidget(
        _wrapModal(
          weightCubit: weightCubit,
          profileCubit: profileCubit,
          child: const CreateWeightRecordModal(),
        ),
      );

      expect(
        tester.widget<AppGuardedModal>(find.byType(AppGuardedModal)).isDirty,
        isFalse,
      );

      await tester.enterText(find.byType(TextFormField).first, '80');
      await tester.pump();
      expect(
        tester.widget<AppGuardedModal>(find.byType(AppGuardedModal)).isDirty,
        isTrue,
      );

      await tester.enterText(find.byType(TextFormField).first, '');
      await tester.pump();
      expect(
        tester.widget<AppGuardedModal>(find.byType(AppGuardedModal)).isDirty,
        isFalse,
      );
    },
  );

  testWidgets(
    'EditWeightRecordModal passes isDirty to AppGuardedModal on edit and revert',
    (tester) async {
      final record = WeightRecordDto(
        id: 1,
        weight: 75000,
        recordDate: DateTime(2026, 12, 1),
        fatPercentage: 1500,
      );

      await tester.pumpWidget(
        _wrapModal(
          weightCubit: weightCubit,
          profileCubit: profileCubit,
          child: EditWeightRecordModal(units: Units.metric, record: record),
        ),
      );

      expect(
        tester.widget<AppGuardedModal>(find.byType(AppGuardedModal)).isDirty,
        isFalse,
      );

      await tester.enterText(find.byType(TextFormField).first, '76.00');
      await tester.pump();
      expect(
        tester.widget<AppGuardedModal>(find.byType(AppGuardedModal)).isDirty,
        isTrue,
      );

      await tester.enterText(find.byType(TextFormField).first, '75.00');
      await tester.pump();
      expect(
        tester.widget<AppGuardedModal>(find.byType(AppGuardedModal)).isDirty,
        isFalse,
      );
    },
  );

  testWidgets(
    'CreateWeightGoalModal passes isDirty to AppGuardedModal on edit and revert',
    (tester) async {
      await tester.pumpWidget(
        _wrapModal(
          weightCubit: weightCubit,
          profileCubit: profileCubit,
          child: const CreateWeightGoalModal(),
        ),
      );

      expect(
        tester.widget<AppGuardedModal>(find.byType(AppGuardedModal)).isDirty,
        isFalse,
      );

      await tester.enterText(find.byType(TextFormField).first, '70');
      await tester.pump();
      expect(
        tester.widget<AppGuardedModal>(find.byType(AppGuardedModal)).isDirty,
        isTrue,
      );

      await tester.enterText(find.byType(TextFormField).first, '');
      await tester.pump();
      expect(
        tester.widget<AppGuardedModal>(find.byType(AppGuardedModal)).isDirty,
        isFalse,
      );
    },
  );

  testWidgets(
    'EditWeightGoalModal passes isDirty to AppGuardedModal on edit and revert',
    (tester) async {
      final goal = WeightGoalDto(
        id: 2,
        targetWeight: 72000,
        phase: WeightGoalPhase.cut,
        status: ProgressStatus.inProgress,
        startDate: DateTime(2026, 12, 1),
        targetFatPercentage: 1200,
      );

      await tester.pumpWidget(
        _wrapModal(
          weightCubit: weightCubit,
          profileCubit: profileCubit,
          child: EditWeightGoalModal(weightGoal: goal),
        ),
      );

      expect(
        tester.widget<AppGuardedModal>(find.byType(AppGuardedModal)).isDirty,
        isFalse,
      );

      await tester.enterText(find.byType(TextFormField).first, '70.00');
      await tester.pump();
      expect(
        tester.widget<AppGuardedModal>(find.byType(AppGuardedModal)).isDirty,
        isTrue,
      );

      await tester.enterText(find.byType(TextFormField).first, '72.00');
      await tester.pump();
      expect(
        tester.widget<AppGuardedModal>(find.byType(AppGuardedModal)).isDirty,
        isFalse,
      );
    },
  );

  testWidgets(
    'WeightRecordForm confirming displayed local day preserves UTC timestamp and stays clean',
    (tester) async {
      final initialUtc = DateTime.utc(2026, 12, 1, 23, 30, 15);
      final localDay = initialUtc.toLocal();
      final dirtyEvents = <bool>[];
      DateTime? submittedDate;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: WeightRecordForm(
                units: Units.metric,
                isLoading: false,
                submitLabel: 'SAVE WEIGHT',
                initialDate: initialUtc,
                initialWeight: 75000,
                onDirtyChanged: dirtyEvents.add,
                onSubmit: ({required weight, bodyFat, required date}) {
                  submittedDate = date;
                },
              ),
            ),
          ),
        ),
      );

      final dateField = tester.widget<AppDatePickerField>(
        find.byType(AppDatePickerField),
      );
      dateField.onDateSelected!(
        DateTime(localDay.year, localDay.month, localDay.day),
      );
      await tester.pump();

      expect(dirtyEvents, isEmpty);

      await tester.tap(find.text('SAVE WEIGHT'));
      await tester.pump();

      expect(submittedDate, equals(initialUtc));
    },
  );
}
