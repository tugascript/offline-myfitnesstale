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

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myfitnesstale/src/data/repositories/core/inputs/page_request.dart';
import 'package:myfitnesstale/src/data/repositories/weight/dtos/weight_goal_dto.dart';
import 'package:myfitnesstale/src/data/repositories/weight/dtos/weight_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/weight/inputs/weight_goal_input.dart';
import 'package:myfitnesstale/src/data/repositories/weight/inputs/weight_record_input.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/core/utils/formatters.dart';
import 'package:myfitnesstale/src/ui/core/view_models/states/common_state.dart';
import 'package:myfitnesstale/src/ui/home/view_models/profile_cubit.dart';
import 'package:myfitnesstale/src/ui/home/view_models/states/profile_state.dart';
import 'package:myfitnesstale/src/ui/weight/screens/weight_goals_screen.dart';
import 'package:myfitnesstale/src/ui/weight/screens/weight_records_screen.dart';
import 'package:myfitnesstale/src/ui/weight/view_models/states/weight_record_state.dart';
import 'package:myfitnesstale/src/ui/weight/view_models/weight_record_cubit.dart';
import 'package:myfitnesstale/src/ui/weight/widgets/goal/active/current_weight_goal.dart';
import 'package:myfitnesstale/src/ui/weight/widgets/goal/editor/edit_weight_goal_modal.dart';
import 'package:myfitnesstale/src/ui/weight/widgets/goal/history/weight_goal_card.dart';
import 'package:myfitnesstale/src/ui/weight/widgets/records/editor/create_weight_record_modal.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

class _FakeProfileCubit extends Cubit<ProfileState> implements ProfileCubit {
  _FakeProfileCubit() : super(ProfileState.initial());

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeWeightRecordCubit extends Cubit<WeightRecordState>
    implements WeightRecordCubit {
  _FakeWeightRecordCubit(super.initialState);

  bool nextMutationResult = true;
  ErrorState? nextMutationError;
  int createGoalCalls = 0;
  int updateGoalCalls = 0;
  int createRecordCalls = 0;
  int deleteRecordCalls = 0;

  @override
  bool get hasUncappedRecordsLimit => true;

  @override
  bool get hasRequestedRecordsRange => false;

  @override
  Future<void> getActiveWeightGoal() async {}

  @override
  Future<void> getWeightGoals({
    bool skipInProgress = false,
    int limit = 20,
    int offset = 0,
  }) async {}

  @override
  Future<void> getLatestRecordedWeightRecord() async {}

  @override
  Future<void> getWeightRecords({
    (DateTime, DateTime)? dateRange,
    PageRequest? pagination = const PageRequest(limit: 20),
  }) async {}

  @override
  Future<bool> createWeightGoal(WeightGoalInput input) async {
    createGoalCalls++;
    if (!nextMutationResult) {
      emit(
        state.copyWith(
          error: Nullable(
            nextMutationError ??
                const ErrorState(
                  type: 'operationFailure',
                  description: 'Failed to create weight goal',
                ),
          ),
        ),
      );
      return false;
    }
    emit(state.copyWith(error: const Nullable(null)));
    return true;
  }

  @override
  Future<bool> updateWeightGoal(int id, WeightGoalInput input) async {
    updateGoalCalls++;
    if (!nextMutationResult) {
      emit(
        state.copyWith(
          error: Nullable(
            nextMutationError ??
                const ErrorState(
                  type: 'operationFailure',
                  description: 'Goal update failed',
                ),
          ),
        ),
      );
      return false;
    }
    emit(state.copyWith(error: const Nullable(null)));
    return true;
  }

  @override
  Future<bool> deleteWeightGoal(int id) async => nextMutationResult;

  @override
  Future<bool> createWeightRecord(WeightRecordInput input) async {
    createRecordCalls++;
    if (!nextMutationResult) {
      emit(
        state.copyWith(
          error: Nullable(
            nextMutationError ??
                const ErrorState(
                  type: 'operationFailure',
                  description: 'Record save failed',
                ),
          ),
        ),
      );
      return false;
    }
    emit(state.copyWith(error: const Nullable(null)));
    return true;
  }

  @override
  Future<bool> updateWeightRecord(int id, WeightRecordInput input) async =>
      nextMutationResult;

  @override
  Future<bool> deleteWeightRecord(int id) async {
    deleteRecordCalls++;
    return nextMutationResult;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _wrapScreen({
  required Widget child,
  required ProfileCubit profileCubit,
  required WeightRecordCubit weightCubit,
  double textScale = 1.0,
}) {
  return MultiBlocProvider(
    providers: [
      BlocProvider<ProfileCubit>.value(value: profileCubit),
      BlocProvider<WeightRecordCubit>.value(value: weightCubit),
    ],
    child: MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: child,
      ),
    ),
  );
}

void main() {
  group('Formatters weight & body fat helpers', () {
    test('formatWeightGrams formats metric and imperial uniformly', () {
      expect(Formatters.formatWeightGrams(Units.metric, 75000), '75.00 KG');
      expect(
        Formatters.formatWeightGrams(Units.metric, 75000, includeUnit: false),
        '75.00',
      );
      expect(
        Formatters.formatWeightGrams(Units.imperial, 45359),
        endsWith(' LBS'),
      );
    });

    test('formatBodyFatPercent omits stray space before percent', () {
      expect(Formatters.formatBodyFatPercent(1550), '15.50%');
    });
  });

  group('WeightGoalScreen', () {
    final activeGoal = WeightGoalDto(
      id: 1,
      targetWeight: 75000,
      targetFatPercentage: 1400,
      phase: WeightGoalPhase.cut,
      status: ProgressStatus.inProgress,
      startDate: DateTime(2026, 3, 1, 9, 30),
    );
    final pastGoal = WeightGoalDto(
      id: 2,
      targetWeight: 80000,
      targetFatPercentage: 1650,
      phase: WeightGoalPhase.bulk,
      status: ProgressStatus.completed,
      startDate: DateTime(2026, 1, 1, 8, 0),
      completedAt: DateTime(2026, 2, 15, 10, 0),
    );

    testWidgets(
      'opens EditWeightGoalModal, shows body fat on history card, and keeps modal open on error',
      (tester) async {
        final profileCubit = _FakeProfileCubit();
        final weightCubit = _FakeWeightRecordCubit(
          WeightRecordState.initial().copyWith(
            activeWeightGoal: Nullable(activeGoal),
            hasLoadedActiveGoal: true,
            isLoadingActiveGoal: false,
            weightGoals: [pastGoal],
            isLoadingGoals: false,
          ),
        )..nextMutationResult = false;
        addTearDown(profileCubit.close);
        addTearDown(weightCubit.close);

        await tester.pumpWidget(
          _wrapScreen(
            profileCubit: profileCubit,
            weightCubit: weightCubit,
            child: const WeightGoalScreen(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('75.00 KG'), findsOneWidget);
        expect(find.text('14.00%'), findsOneWidget);
        expect(find.text('80.00 KG'), findsOneWidget);
        expect(find.text('16.50%'), findsOneWidget);

        expect(
          tester
              .getSize(
                find.descendant(
                  of: find.byType(CurrentWeightGoal),
                  matching: find.byType(ProgressStatusBadge),
                ),
              )
              .height,
          tester
              .getSize(
                find.descendant(
                  of: find.byType(CurrentWeightGoal),
                  matching: find.byType(GoalPhaseBadge),
                ),
              )
              .height,
        );
        expect(
          tester
              .getSize(
                find.descendant(
                  of: find.byType(WeightGoalCard),
                  matching: find.byType(ProgressStatusBadge),
                ),
              )
              .height,
          tester
              .getSize(
                find.descendant(
                  of: find.byType(WeightGoalCard),
                  matching: find.byType(GoalPhaseBadge),
                ),
              )
              .height,
        );

        await tester.tap(find.byKey(const ValueKey('active-weight-goal-edit')));
        await tester.pumpAndSettle();

        expect(find.byType(EditWeightGoalModal), findsOneWidget);
        await tester.tap(find.text('UPDATE WEIGHT GOAL'));
        await tester.pumpAndSettle();

        expect(weightCubit.updateGoalCalls, 1);
        expect(find.byType(EditWeightGoalModal), findsOneWidget);
        expect(find.text('Goal update failed'), findsOneWidget);
      },
    );

    testWidgets(
      'shows AppErrorState when active goal or history fails to load',
      (tester) async {
        final profileCubit = _FakeProfileCubit();
        final weightCubit = _FakeWeightRecordCubit(
          WeightRecordState.initial().copyWith(
            hasLoadedActiveGoal: true,
            isLoadingActiveGoal: false,
            activeGoalError: const Nullable(
              ErrorState(
                type: 'operationFailure',
                description: 'Active goal error',
              ),
            ),
            isLoadingGoals: false,
            goalsError: const Nullable(
              ErrorState(
                type: 'operationFailure',
                description: 'History error',
              ),
            ),
          ),
        );
        addTearDown(profileCubit.close);
        addTearDown(weightCubit.close);

        await tester.pumpWidget(
          _wrapScreen(
            profileCubit: profileCubit,
            weightCubit: weightCubit,
            child: const WeightGoalScreen(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AppErrorState), findsNWidgets(2));
        expect(
          find.byKey(const ValueKey('active-weight-goal-retry')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('weight-goal-history-retry')),
          findsOneWidget,
        );
      },
    );

    testWidgets('renders cleanly at 320px width and 200% text scale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final profileCubit = _FakeProfileCubit();
      final weightCubit = _FakeWeightRecordCubit(
        WeightRecordState.initial().copyWith(
          activeWeightGoal: Nullable(activeGoal),
          hasLoadedActiveGoal: true,
          isLoadingActiveGoal: false,
          weightGoals: [pastGoal],
          isLoadingGoals: false,
        ),
      );
      addTearDown(profileCubit.close);
      addTearDown(weightCubit.close);

      await tester.pumpWidget(
        _wrapScreen(
          profileCubit: profileCubit,
          weightCubit: weightCubit,
          textScale: 2.0,
          child: const WeightGoalScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });

  group('WeightRecordsScreen', () {
    final latestRecord = WeightRecordDto(
      id: 10,
      weight: 78500,
      fatPercentage: 1525,
      recordDate: DateTime(2026, 3, 10),
    );

    testWidgets(
      'pre-fills latest weight on create, keeps modal open on error, and shows clean title',
      (tester) async {
        final profileCubit = _FakeProfileCubit();
        final weightCubit = _FakeWeightRecordCubit(
          WeightRecordState.initial().copyWith(
            latestWeightRecord: Nullable(latestRecord),
            isLoadingLatest: false,
            weightRecords: [latestRecord],
            isLoadingRecords: false,
          ),
        )..nextMutationResult = false;
        addTearDown(profileCubit.close);
        addTearDown(weightCubit.close);

        await tester.pumpWidget(
          _wrapScreen(
            profileCubit: profileCubit,
            weightCubit: weightCubit,
            child: const WeightRecordsScreen(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(' Weight Records'), findsOneWidget);
        expect(find.text('Latest Weight Record'), findsOneWidget);
        expect(find.text('78.50 KG'), findsOneWidget);
        expect(find.text('15.25%'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('latest-weight-record-delete')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const ValueKey('weight-record-add')));
        await tester.pumpAndSettle();

        expect(find.byType(CreateWeightRecordModal), findsOneWidget);
        expect(find.text('78.50'), findsOneWidget);

        await tester.tap(find.text('LOG WEIGHT'));
        await tester.pumpAndSettle();

        expect(weightCubit.createRecordCalls, 1);
        expect(find.byType(CreateWeightRecordModal), findsOneWidget);
        expect(find.text('Record save failed'), findsOneWidget);
      },
    );

    testWidgets('CreateWeightRecordModal starts empty when no prior record', (
      tester,
    ) async {
      final profileCubit = _FakeProfileCubit();
      final weightCubit = _FakeWeightRecordCubit(
        WeightRecordState.initial().copyWith(
          isLoadingLatest: false,
          isLoadingRecords: false,
        ),
      );
      addTearDown(profileCubit.close);
      addTearDown(weightCubit.close);

      await tester.pumpWidget(
        _wrapScreen(
          profileCubit: profileCubit,
          weightCubit: weightCubit,
          child: const WeightRecordsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('weight-record-add')));
      await tester.pumpAndSettle();

      expect(find.text('0.00'), findsNothing);
    });

    testWidgets(
      'CreateWeightRecordModal prefills late-arriving latestWeightRecord without overwriting user edits',
      (tester) async {
        final profileCubit = _FakeProfileCubit();
        final weightCubit = _FakeWeightRecordCubit(
          WeightRecordState.initial().copyWith(
            isLoadingLatest: true,
            isLoadingRecords: false,
          ),
        );
        addTearDown(profileCubit.close);
        addTearDown(weightCubit.close);

        await tester.pumpWidget(
          _wrapScreen(
            profileCubit: profileCubit,
            weightCubit: weightCubit,
            child: const WeightRecordsScreen(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        await tester.tap(find.byKey(const ValueKey('weight-record-add')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('78.50'), findsNothing);

        // Late latest weight arrives before user edits -> prefills field.
        weightCubit.emit(
          weightCubit.state.copyWith(
            isLoadingLatest: false,
            latestWeightRecord: Nullable(latestRecord),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('78.50'), findsOneWidget);

        // Once user edits, a subsequent update must not overwrite their input.
        await tester.enterText(find.byType(TextFormField).first, '74.50');
        await tester.pump();
        weightCubit.emit(
          weightCubit.state.copyWith(
            latestWeightRecord: Nullable(latestRecord.copyWith(weight: 80000)),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('74.50'), findsOneWidget);
        expect(find.text('80.00'), findsNothing);
      },
    );

    testWidgets('renders cleanly at 320px width and 200% text scale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final profileCubit = _FakeProfileCubit();
      final weightCubit = _FakeWeightRecordCubit(
        WeightRecordState.initial().copyWith(
          latestWeightRecord: Nullable(latestRecord),
          isLoadingLatest: false,
          weightRecords: [latestRecord],
          isLoadingRecords: false,
        ),
      );
      addTearDown(profileCubit.close);
      addTearDown(weightCubit.close);

      await tester.pumpWidget(
        _wrapScreen(
          profileCubit: profileCubit,
          weightCubit: weightCubit,
          textScale: 2.0,
          child: const WeightRecordsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });
}
