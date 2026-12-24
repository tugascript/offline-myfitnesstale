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

import 'package:myfitnesstale/src/data/repositories/exercises/dtos/cardio_goal_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/exercise_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/strength_goal_dto.dart';
import 'package:myfitnesstale/src/data/repositories/core/inputs/page_request.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/cardio_goal_input.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/exercise_input.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/exercise_record_input.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/strength_goal_input.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/core/view_models/states/common_state.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/exercise_goals_list_screen.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/exercise_progress_screen.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/exercise_records_list_screen.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/exercise_cubit.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/exercise_record_cubit.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/states/exercise_record_state.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/states/exercise_state.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/cardio_goal/create_cardio_goal_modal.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/cardio_goal/edit_cardio_goal_modal.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/records/editors/create_exercise_record_modal.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/records/editors/edit_exercise_record_modal.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/records/exercise_records_chart.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/records/latest_exercise_record.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/strength_goal/create_strength_goal_modal.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/strength_goal/edit_strength_goal_modal.dart';
import 'package:myfitnesstale/src/ui/home/view_models/profile_cubit.dart';
import 'package:myfitnesstale/src/ui/home/view_models/states/profile_state.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

import '../../support/test_database.dart';

const _strengthExercise = ExerciseDto(
  id: 1,
  name: 'Barbell Bench Press',
  description: 'Flat bench press',
  details: StrengthExerciseDetails(
    muscleGroup: MuscleGroup.push,
    muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
    weightProgress: ExerciseWeightProgress.positive,
  ),
  difficulty: Difficulty.intermediate,
  createdBy: CreatedBy.user,
);

const _cardioExercise = ExerciseDto(
  id: 2,
  name: 'Outdoor Run',
  description: 'Easy run',
  details: CardioExerciseDetails(
    defaultMode: CardioBaseMode.units,
    unitType: CardioUnitType.distance,
    unit: 'km',
  ),
  difficulty: Difficulty.beginner,
  createdBy: CreatedBy.user,
);

final _strengthGoal = StrengthGoalDto(
  id: 10,
  name: 'Bench 100kg',
  exerciseId: 1,
  targetWeight: 100000,
  targetReps: 5,
  targetMaxStrength: 116667,
  status: ProgressStatus.inProgress,
  startDate: DateTime(2026, 1, 1),
  exercise: _strengthExercise,
);

final _cardioGoal = CardioGoalDto(
  id: 20,
  name: 'Run 10k',
  exerciseId: 2,
  mode: CardioBaseMode.units,
  targetQuantity: 10,
  targetDurationSecs: 3000,
  status: ProgressStatus.inProgress,
  startDate: DateTime(2026, 1, 1),
  exercise: _cardioExercise,
);

final _exerciseRecord = ExerciseRecordDto(
  id: 30,
  exerciseId: 1,
  weight: 80000,
  reps: 5,
  maxStrength: 93333,
  recordDate: DateTime(2026, 2, 1),
  exercise: _strengthExercise,
);

class _FakeProfileCubit extends Cubit<ProfileState> implements ProfileCubit {
  _FakeProfileCubit()
    : super(const ProfileState(isInitiated: true, isLoading: false));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeExerciseCubit extends Cubit<ExerciseState> implements ExerciseCubit {
  _FakeExerciseCubit()
    : super(
        ExerciseState(
          exercises: const [_strengthExercise, _cardioExercise],
          selectedExercise: _strengthExercise,
          equipments: const [],
          exerciseSelection: const [_strengthExercise, _cardioExercise],
          exercisePagination: const ExercisePagination(
            name: '',
            isFavorite: false,
            total: 2,
            limit: 20,
            offset: 0,
          ),
          equipmentPagination: const EquipmentPagination(
            name: '',
            isFavorite: false,
            total: 0,
            limit: 20,
            offset: 0,
          ),
          equipmentSelection: const {},
          isLoading: false,
        ),
      );

  @override
  Future<void> getExercise(int id) async {}

  @override
  Future<void> getSelectionExercises({
    ExerciseType? type,
    MuscleGroup? muscleGroup,
    CardioBaseMode? cardioBaseMode,
    CardioUnitType? cardioUnitType,
    String name = '',
    bool isFavorite = false,
  }) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeExerciseRecordCubit extends Cubit<ExerciseRecordState>
    implements ExerciseRecordCubit {
  bool shouldFail = false;
  int updateRecordCalls = 0;
  ExerciseRecordDto? fetchedLatest;
  final List<int> fetchedLatestExerciseIds = [];

  @override
  bool get hasUncappedRecordsLimit => true;

  @override
  bool get hasRequestedRecordsRange => false;

  @override
  bool get lastRecordsErrorIsLoadMore => false;

  @override
  bool get hasUncappedCardioRecordsLimit => true;

  @override
  bool get hasRequestedCardioRecordsRange => false;

  @override
  Future<ExerciseRecordDto?> fetchLatestExerciseRecord(int exerciseId) async {
    fetchedLatestExerciseIds.add(exerciseId);
    return fetchedLatest;
  }

  _FakeExerciseRecordCubit({
    ExerciseRecordDto? latestRecord,
    List<ExerciseRecordDto> records = const [],
    StrengthGoalDto? activeStrengthGoal,
    CardioGoalDto? activeCardioGoal,
  }) : super(
         ExerciseRecordState(
           exerciseRecords: records,
           latestExerciseRecord: latestRecord,
           latestExerciseId: latestRecord?.exerciseId,
           recordPagination: ExerciseRecordPagination(
             exerciseId: latestRecord?.exerciseId,
             total: records.length,
             limit: 20,
             offset: 0,
           ),
           activeStrengthGoal: activeStrengthGoal,
           strengthGoals: activeStrengthGoal != null
               ? [activeStrengthGoal]
               : const [],
           hasLoadedActiveGoal: true,
           activeCardioGoal: activeCardioGoal,
           cardioGoals: activeCardioGoal != null
               ? [activeCardioGoal]
               : const [],
           hasLoadedActiveCardioGoal: true,
           isLoading: false,
         ),
       );

  Future<bool> _failOrOk(String message) async {
    if (shouldFail) {
      emit(
        state.copyWith(
          error: Nullable(
            ErrorState(type: 'operationFailure', description: message),
          ),
          isLoading: false,
        ),
      );
      return false;
    }
    emit(state.copyWith(error: const Nullable(null), isLoading: false));
    return true;
  }

  @override
  Future<bool> createStrengthGoal(StrengthGoalInput input) =>
      _failOrOk('Failed to create strength goal');

  @override
  Future<bool> updateStrengthGoal(int id, StrengthGoalInput input) =>
      _failOrOk('Failed to update strength goal');

  @override
  Future<bool> createCardioGoal(CardioGoalInput input) =>
      _failOrOk('Failed to create cardio goal');

  @override
  Future<bool> updateCardioGoal(int id, CardioGoalInput input) =>
      _failOrOk('Failed to update cardio goal');

  @override
  Future<bool> createExerciseRecord(ExerciseRecordInput input) =>
      _failOrOk('Failed to create exercise record');

  @override
  Future<bool> updateExerciseRecord(int id, ExerciseRecordInput input) {
    updateRecordCalls++;
    return _failOrOk('Failed to update exercise record');
  }

  @override
  Future<bool> deleteExerciseRecord(int id) =>
      _failOrOk('Failed to delete exercise record');

  @override
  Future<void> getActiveStrengthGoal({int? exerciseId}) async {}

  @override
  Future<void> getStrengthGoals({
    int? exerciseId,
    bool skipInProgress = true,
    int? limit,
    int? offset,
  }) async {}

  @override
  Future<void> getActiveCardioGoal({int? exerciseId}) async {}

  @override
  Future<void> getCardioGoals({
    int? exerciseId,
    bool skipInProgress = true,
    int? limit,
    int? offset,
  }) async {}

  @override
  void cancelGoalRequests(ExerciseType type) {}

  @override
  Future<void> getLatestExerciseRecord([int? exerciseId]) async {}

  @override
  Future<void> getExerciseRecords({
    int? exerciseId,
    (DateTime, DateTime)? dateRange,
    PageRequest? pagination = const PageRequest(),
  }) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final testDatabase = TestDatabase();

  setUpAll(testDatabase.initialize);
  tearDown(testDatabase.clearOnboardingTables);
  tearDownAll(testDatabase.destroy);

  Widget wrapProviders({
    required _FakeExerciseRecordCubit recordCubit,
    required Widget child,
    Size? size,
    double textScale = 1.0,
  }) {
    final profileCubit = _FakeProfileCubit();
    final exerciseCubit = _FakeExerciseCubit();
    addTearDown(profileCubit.close);
    addTearDown(exerciseCubit.close);

    Widget content = child;
    if (size != null) {
      content = MediaQuery(
        data: MediaQueryData(
          size: size,
          textScaler: TextScaler.linear(textScale),
        ),
        child: content,
      );
    }

    return MultiBlocProvider(
      providers: [
        BlocProvider<ProfileCubit>.value(value: profileCubit),
        BlocProvider<ExerciseCubit>.value(value: exerciseCubit),
        BlocProvider<ExerciseRecordCubit>.value(value: recordCubit),
      ],
      child: MaterialApp(home: content),
    );
  }

  testWidgets(
    'Phase 3 modals guard dirty close and display inline AppCallout on error',
    (tester) async {
      final recordCubit = _FakeExerciseRecordCubit()..shouldFail = true;
      addTearDown(recordCubit.close);

      final modalCases =
          <({String openLabel, Widget modal, String editLabel, String submit})>[
            (
              openLabel: 'Open CSG',
              modal: const CreateStrengthGoalModal(exerciseId: 1),
              editLabel: 'Target Weight (kg)',
              submit: 'CREATE STRENGTH GOAL',
            ),
            (
              openLabel: 'Open ESG',
              modal: EditStrengthGoalModal(existingGoal: _strengthGoal),
              editLabel: 'Target Weight (kg)',
              submit: 'UPDATE STRENGTH GOAL',
            ),
            (
              openLabel: 'Open CCG',
              modal: const CreateCardioGoalModal(
                exerciseId: 2,
                initialUnit: 'km',
              ),
              editLabel: 'Target Quantity (km)',
              submit: 'CREATE CARDIO GOAL',
            ),
            (
              openLabel: 'Open ECG',
              modal: EditCardioGoalModal(existingGoal: _cardioGoal),
              editLabel: 'Target Quantity (km)',
              submit: 'UPDATE CARDIO GOAL',
            ),
            (
              openLabel: 'Open CER',
              modal: const CreateExerciseRecordModal(
                units: Units.metric,
                exerciseId: 1,
              ),
              editLabel: 'Weight',
              submit: 'CREATE EXERCISE RECORD',
            ),
            (
              openLabel: 'Open EER',
              modal: EditExerciseRecordModal(
                isLoading: false,
                units: Units.metric,
                exercise: _strengthExercise,
                record: _exerciseRecord,
              ),
              editLabel: 'Weight',
              submit: 'UPDATE EXERCISE RECORD',
            ),
          ];

      await tester.pumpWidget(
        wrapProviders(
          recordCubit: recordCubit,
          child: Builder(
            builder: (context) => Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    for (final c in modalCases)
                      AppElevatedButton(
                        label: c.openLabel,
                        onPressed: () => showAppModal(
                          context: context,
                          builder: (_) => c.modal,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      for (final c in modalCases) {
        final openBtn = find.text(c.openLabel.toUpperCase());
        await tester.ensureVisible(openBtn);
        await tester.tap(openBtn);
        await tester.pumpAndSettle();

        // Clean close dismisses immediately.
        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();
        expect(find.byType(AppModal), findsNothing);

        // Reopen, edit to dirty, fill required fields if needed, verify inline error & discard guard.
        await tester.tap(openBtn);
        await tester.pumpAndSettle();
        final field = find.byWidgetPredicate(
          (w) => w is TextField && w.decoration?.labelText == c.editLabel,
        );
        await tester.enterText(field, '95');
        if (c.openLabel == 'Open CSG') {
          final reps = find.byWidgetPredicate(
            (w) =>
                w is TextField &&
                w.decoration?.labelText == 'Target Reps (1-10)',
          );
          await tester.enterText(reps, '5');
        }
        await tester.pump();
        final submitBtn = find.text(c.submit);
        await tester.ensureVisible(submitBtn);
        await tester.tap(submitBtn);
        await tester.pumpAndSettle();
        expect(find.byType(AppCallout), findsOneWidget);

        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();
        expect(find.text('DISCARD CHANGES?'), findsOneWidget);
        await tester.tap(find.text('DISCARD'));
        await tester.pumpAndSettle();
        expect(find.byType(AppModal), findsNothing);
      }
    },
  );

  testWidgets(
    'CreateExerciseRecordModal starts empty on first record and prefills latest record for matching exercise',
    (tester) async {
      final emptyCubit = _FakeExerciseRecordCubit();
      addTearDown(emptyCubit.close);

      await tester.pumpWidget(
        wrapProviders(
          recordCubit: emptyCubit,
          child: const Scaffold(
            body: CreateExerciseRecordModal(units: Units.metric, exerciseId: 1),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('0.00'), findsNothing);

      final prefilledCubit = _FakeExerciseRecordCubit(
        latestRecord: _exerciseRecord,
      );
      addTearDown(prefilledCubit.close);

      await tester.pumpWidget(
        wrapProviders(
          recordCubit: prefilledCubit,
          child: const Scaffold(
            body: CreateExerciseRecordModal(
              key: ValueKey('prefilled-cer'),
              units: Units.metric,
              exerciseId: 1,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('80.00'), findsOneWidget);
      expect(find.text('5'), findsOneWidget);
    },
  );

  testWidgets(
    'CreateExerciseRecordModal clears dirty state after undoing weight edit so close skips discard',
    (tester) async {
      final cubit = _FakeExerciseRecordCubit(latestRecord: _exerciseRecord);
      addTearDown(cubit.close);

      await tester.pumpWidget(
        wrapProviders(
          recordCubit: cubit,
          child: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showAppModal<bool>(
                  context: context,
                  builder: (_) => const CreateExerciseRecordModal(
                    units: Units.metric,
                    exerciseId: 1,
                  ),
                ),
                child: const Text('Open Modal'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open Modal'));
      await tester.pumpAndSettle();

      final weightField = find.byType(TextFormField).first;
      await tester.enterText(weightField, '85.00');
      await tester.pump();
      await tester.enterText(weightField, '80.00');
      await tester.pump();

      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      expect(find.text('DISCARD CHANGES?'), findsNothing);
      expect(find.byType(CreateExerciseRecordModal), findsNothing);
    },
  );

  testWidgets(
    'CreateExerciseRecordModal prefills late-arriving latestExerciseRecord without overwriting user edits',
    (tester) async {
      final cubit = _FakeExerciseRecordCubit();
      addTearDown(cubit.close);

      await tester.pumpWidget(
        wrapProviders(
          recordCubit: cubit,
          child: const Scaffold(
            body: CreateExerciseRecordModal(units: Units.metric, exerciseId: 1),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('80.00'), findsNothing);

      // Late latest record arrives before user edits -> prefills weight & reps.
      cubit.emit(
        cubit.state.copyWith(latestExerciseRecord: Nullable(_exerciseRecord)),
      );
      await tester.pumpAndSettle();
      expect(find.text('80.00'), findsOneWidget);
      expect(find.text('5'), findsOneWidget);

      // Once user edits, a newer latest record must not overwrite their input.
      final weightField = find.widgetWithText(TextFormField, 'Weight');
      await tester.enterText(weightField, '92.50');
      await tester.pump();
      cubit.emit(
        cubit.state.copyWith(
          latestExerciseRecord: Nullable(
            _exerciseRecord.copyWith(weight: 100000, reps: 8),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('92.50'), findsOneWidget);
      expect(find.text('100.00'), findsNothing);
    },
  );

  testWidgets(
    'CreateExerciseRecordModal fetches latest record on open when not cached without clobbering cubit state',
    (tester) async {
      final cubit = _FakeExerciseRecordCubit()..fetchedLatest = _exerciseRecord;
      addTearDown(cubit.close);

      await tester.pumpWidget(
        wrapProviders(
          recordCubit: cubit,
          child: const Scaffold(
            body: CreateExerciseRecordModal(units: Units.metric, exerciseId: 1),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(cubit.fetchedLatestExerciseIds, [1]);
      expect(find.text('80.00'), findsOneWidget);
      expect(find.text('5'), findsOneWidget);
      expect(cubit.state.latestExerciseRecord, isNull);
    },
  );

  testWidgets(
    'LatestExerciseRecord opens EditExerciseRecordModal and updates record',
    (tester) async {
      final recordCubit = _FakeExerciseRecordCubit(
        latestRecord: _exerciseRecord,
        records: [_exerciseRecord],
      );
      addTearDown(recordCubit.close);

      await tester.pumpWidget(
        wrapProviders(
          recordCubit: recordCubit,
          child: const Scaffold(
            body: LatestExerciseRecord(
              units: Units.metric,
              exercise: _strengthExercise,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey('latest-exercise-record-edit')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(EditExerciseRecordModal), findsOneWidget);
      expect(find.text('UPDATE EXERCISE RECORD'), findsOneWidget);

      await tester.tap(find.text('UPDATE EXERCISE RECORD'));
      await tester.pumpAndSettle();
      expect(recordCubit.updateRecordCalls, 1);
      expect(find.byType(EditExerciseRecordModal), findsNothing);
    },
  );

  testWidgets(
    'ExerciseRecordsChart plots older records beyond 365 days and uses Material icon instead of emoji',
    (tester) async {
      final oldRecord = ExerciseRecordDto(
        id: 1,
        exerciseId: 1,
        weight: 60000,
        reps: 5,
        maxStrength: 70000,
        recordDate: DateTime.now().subtract(const Duration(days: 500)),
        exercise: _strengthExercise,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ExerciseRecordsChart(
                units: Units.metric,
                records: [oldRecord],
                exercise: _strengthExercise,
                isLoading: false,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('💪'), findsNothing);
      expect(find.byIcon(Icons.fitness_center), findsOneWidget);
      expect(find.text('No exercise logs'), findsNothing);
      expect(find.text('No data available'), findsNothing);
    },
  );

  test('ExerciseRecordCubit.deleteExerciseRecord returns true on success and false when missing', () async {
    final exerciseRepo = ExerciseRepository.create();
    final recordRepo = ExerciseRecordRepository.create();
    final exerciseResult = await exerciseRepo.createExercise(
      const ExerciseInput(
        name: 'Delete Check Squat',
        details: StrengthExerciseDetails(
          muscleGroup: MuscleGroup.legs,
          muscles: TargetMuscles(primary: {Muscle.quadriceps}, secondary: {}),
          weightProgress: ExerciseWeightProgress.positive,
        ),
        equipmentIds: {},
        difficulty: Nullable(Difficulty.beginner),
        isFavorite: false,
      ),
    );
    expect(exerciseResult.isOk(), isTrue);
    final exerciseId = exerciseResult.value.id;

    final cubit = ExerciseRecordCubit(exerciseRecordRepository: recordRepo);
    addTearDown(cubit.close);

    final created = await cubit.createExerciseRecord(
      ExerciseRecordInput(
        exerciseId: exerciseId,
        weight: 100000,
        reps: 5,
        recordDate: DateTime.now(),
      ),
    );
    expect(created, isTrue);

    await cubit.getLatestExerciseRecord(exerciseId);
    final recordId = cubit.state.latestExerciseRecord!.id;

    expect(await cubit.deleteExerciseRecord(recordId), isTrue);
    expect(await cubit.deleteExerciseRecord(999999), isFalse);
  });

  testWidgets(
    'Phase 3 screens fit 320px width at 200% text scaling without overflow',
    (tester) async {
      const size = Size(320, 740);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final recordCubit = _FakeExerciseRecordCubit(
        latestRecord: _exerciseRecord,
        records: [_exerciseRecord],
        activeStrengthGoal: _strengthGoal,
        activeCardioGoal: _cardioGoal,
      );
      final progressRecordCubit = _FakeExerciseRecordCubit(
        records: [_exerciseRecord],
      );
      addTearDown(recordCubit.close);
      addTearDown(progressRecordCubit.close);

      final screens =
          <({String name, _FakeExerciseRecordCubit cubit, Widget screen})>[
            (
              name: 'ExerciseGoalsListScreen (strength)',
              cubit: recordCubit,
              screen: const ExerciseGoalsListScreen(
                initialType: ExerciseType.strength,
              ),
            ),
            (
              name: 'ExerciseGoalsListScreen (cardio)',
              cubit: recordCubit,
              screen: const ExerciseGoalsListScreen(
                initialType: ExerciseType.cardio,
              ),
            ),
            (
              name: 'ExerciseRecordsListScreen',
              cubit: recordCubit,
              screen: const ExerciseRecordsListScreen(exerciseId: 1),
            ),
            (
              name: 'ExerciseProgressScreen',
              cubit: progressRecordCubit,
              screen: const ExerciseProgressScreen(),
            ),
          ];

      for (final entry in screens) {
        await tester.pumpWidget(
          wrapProviders(
            recordCubit: entry.cubit,
            size: size,
            textScale: 2.0,
            child: entry.screen,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: '${entry.name} overflowed at 320px / 200% text scale',
        );
      }
    },
  );

  testWidgets(
    'CreateExerciseRecordModal retries latest-record fetch after prior failure',
    (tester) async {
      final cubit = _FakeExerciseRecordCubit()..fetchedLatest = _exerciseRecord;
      cubit.emit(
        cubit.state.copyWith(
          latestExerciseId: const Nullable(1),
          isLoadingLatest: false,
          latestError: const Nullable(
            ErrorState(
              type: 'operationFailure',
              description: 'Transient failure',
            ),
          ),
        ),
      );
      addTearDown(cubit.close);

      await tester.pumpWidget(
        wrapProviders(
          recordCubit: cubit,
          child: const CreateExerciseRecordModal(
            units: Units.metric,
            exerciseId: 1,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(cubit.fetchedLatestExerciseIds, [1]);
      expect(find.text('80.00'), findsOneWidget);
    },
  );
}
