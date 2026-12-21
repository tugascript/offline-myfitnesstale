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
import 'package:myfitnesstale/src/data/models/sqlite/editor_draft_model.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_day_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_week_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_workout_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/inputs/workout_plan_input.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/services/sqlite/editor_draft_dao.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/common/editors/editor_draft_session.dart';
import 'package:myfitnesstale/src/ui/core/view_models/editor_draft_cubit.dart';
import 'package:myfitnesstale/src/ui/workout_plans/view_models/workout_plan_cubit.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/editor/weeks/workout_plan_editor_data.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/editor/weeks/workout_plan_weeks_editor.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/workout_cubit.dart';

import '../../support/test_database.dart';

void main() {
  final testDatabase = TestDatabase();

  setUpAll(() async {
    await testDatabase.initialize();
  });

  tearDown(() async {
    final db = await testDatabase.db;
    await db.delete(EditorDraft.table);
    await testDatabase.clearWorkoutPlanTables();
  });

  tearDownAll(() async {
    await testDatabase.destroy();
  });

  Future<void> pumpUntilFound(
    WidgetTester tester,
    Finder finder, {
    bool settle = true,
  }) async {
    for (int i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump();
      if (finder.evaluate().isNotEmpty) break;
    }
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }

  Future<WorkoutPlanCubit> pumpWeeksEditor(
    WidgetTester tester, {
    int workoutPlanId = 1,
    required List<WorkoutPlanWeekDto> initialWeeks,
    ValueChanged<bool>? onRequiresAdvancedChanged,
  }) async {
    final planCubit = WorkoutPlanCubit(
      workoutPlanRepository: WorkoutPlanRepository.create(),
    );
    final workoutCubit = WorkoutCubit(
      workoutRepository: WorkoutRepository.create(),
    );
    addTearDown(() async {
      await planCubit.close();
      await workoutCubit.close();
    });

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<WorkoutPlanCubit>.value(value: planCubit),
          BlocProvider<WorkoutCubit>.value(value: workoutCubit),
        ],
        child: MaterialApp(
          home: WorkoutPlanWeeksEditor(
            workoutPlanId: workoutPlanId,
            currentVersion: 1,
            scheduleType: WorkoutPlanScheduleType.fixed,
            onRequiresAdvancedChanged: onRequiresAdvancedChanged,
            initialWeeks: initialWeeks,
            header: const Text('Header'),
          ),
        ),
      ),
    );
    await pumpUntilFound(tester, find.text('SAVE'));
    return planCubit;
  }

  WorkoutPlanWeekDto weekDto(
    int id, {
    List<WorkoutPlanWorkoutDto> workouts = const [],
  }) => WorkoutPlanWeekDto(
    id: id,
    planVersion: 1,
    startWeek: id,
    endWeek: id,
    totalDays: 1,
    totalWorkouts: workouts.length,
    scheduleMode: WorkoutPlanWeekScheduleMode.manual,
    days: [
      WorkoutPlanDayDto(
        id: id,
        planVersion: 1,
        day: 1,
        totalWorkouts: workouts.length,
        isRestDay: workouts.isEmpty,
        planWorkouts: workouts,
      ),
    ],
  );

  testWidgets(
    'WorkoutPlanWeeksEditor renumbers blocks on duplicate, duration edit, and delete',
    (tester) async {
      await pumpWeeksEditor(tester, initialWeeks: [weekDto(1), weekDto(2)]);

      // Duplicate Week 1 -> becomes 3 contiguous blocks (Week 1, Week 2, Week 3).
      await tester.tap(find.byIcon(Icons.more_vert).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Duplicate').last);
      await tester.pumpAndSettle();
      expect(find.text('Week 1'), findsOneWidget);
      expect(find.text('Week 2'), findsOneWidget);
      expect(find.text('Week 3'), findsOneWidget);

      // Increase Week 1 duration to 2 weeks -> shifts following blocks to Weeks 3 and 4.
      await tester.tap(find.text('Week 1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 week'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2 weeks').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('DONE'));
      await tester.pumpAndSettle();
      expect(find.text('Weeks 1–2'), findsOneWidget);
      expect(find.text('Week 3'), findsOneWidget);
      expect(find.text('Week 4'), findsOneWidget);

      // Delete first block -> remaining blocks renumber back to Week 1 and Week 2.
      await tester.tap(find.byIcon(Icons.more_vert).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('DELETE'));
      await tester.pumpAndSettle();
      expect(find.text('Week 1'), findsOneWidget);
      expect(find.text('Week 2'), findsOneWidget);
      expect(find.text('Week 3'), findsNothing);
    },
  );

  testWidgets(
    'WorkoutPlanWeeksEditor updates onRequiresAdvancedChanged when advanced block is removed',
    (tester) async {
      final reported = <bool>[];
      await pumpWeeksEditor(
        tester,
        onRequiresAdvancedChanged: reported.add,
        initialWeeks: [
          weekDto(
            1,
            workouts: const [
              WorkoutPlanWorkoutDto(
                id: 1,
                planVersion: 1,
                position: 1,
                workoutId: 1,
              ),
              WorkoutPlanWorkoutDto(
                id: 2,
                planVersion: 1,
                position: 2,
                workoutId: 2,
              ),
            ],
          ),
        ],
      );

      // Delete the multi-workout block -> onRequiresAdvancedChanged(false) fires.
      await tester.tap(find.byIcon(Icons.more_vert).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('DELETE'));
      await tester.pumpAndSettle();

      expect(reported, contains(false));
    },
  );

  testWidgets(
    'EditorRowsController.revealFirstInvalid scrolls off-screen invalid item into view',
    (tester) async {
      final controller = EditorRowsController<int>(
        isInvalid: (i) => i == 25,
        idOf: (i) => i,
      );
      addTearDown(controller.dispose);
      controller.replaceAll([for (int i = 0; i < 30; i++) i]);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            floatingActionButton: FloatingActionButton(
              onPressed: () {
                controller.revealFirstInvalid();
              },
              child: const Text('SCROLL'),
            ),
            body: ListView.builder(
              controller: controller.scrollController,
              itemExtent: 80,
              itemCount: controller.length,
              itemBuilder: (_, index) {
                final item = controller.rows[index].value;
                return SizedBox(
                  key: controller.keyIfFirstInvalid(item),
                  height: 80,
                  child: Text('Row $item'),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Row 25'), findsNothing);

      await tester.tap(find.text('SCROLL'));
      await tester.pumpAndSettle();

      expect(find.text('Row 25'), findsOneWidget);
    },
  );

  testWidgets(
    'EditorWorkspace preserves draft on failed save and supports leave keep/discard/cancel',
    (tester) async {
      bool shouldSaveSucceed = false;
      int value = 1;
      final version = ValueNotifier<int>(0);
      addTearDown(version.dispose);

      Widget buildWorkspace(Key key) => MaterialApp(
        home: EditorWorkspace(
          key: key,
          title: 'Test Editor',
          scope: 'workout:999',
          header: const Text('Header'),
          addLabel: 'Add',
          add: () {},
          busy: false,
          dataVersion: version,
          save: () async => shouldSaveSucceed,
          buildItems: () => [
            {'v': value},
          ],
          restore: (_) {},
          sliver: SliverToBoxAdapter(
            child: TextButton(
              onPressed: () {
                value = 2;
                version.value++;
              },
              child: const Text('MUTATE'),
            ),
          ),
        ),
      );

      await tester.pumpWidget(buildWorkspace(const ValueKey('ws-1')));
      await pumpUntilFound(tester, find.text('MUTATE'));

      // Mutate and trigger SAVE while failing -> draft remains persisted in DB.
      await tester.tap(find.text('MUTATE'));
      await tester.pump();
      shouldSaveSucceed = false;
      await tester.tap(find.text('SAVE'));
      for (int i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump();
      }
      expect(find.text('SAVE'), findsOneWidget);

      final savedAfterFail = await tester.runAsync(
        () => EditorDraftDao().read('workout:999'),
      );
      expect(savedAfterFail, isNotNull);

      // Tap back -> Continue editing stays in editor.
      await tester.tap(find.byIcon(Icons.arrow_back_ios));
      await tester.pumpAndSettle();
      await tester.tap(find.text('CONTINUE EDITING'));
      await tester.pumpAndSettle();
      expect(find.text('SAVE'), findsOneWidget);

      // Reopen with saved baseline -> Discard deletes draft.
      value = 1;
      await tester.pumpWidget(buildWorkspace(const ValueKey('ws-2')));
      await pumpUntilFound(
        tester,
        find.text('Resume unfinished changes?'),
        settle: false,
      );
      await tester.tap(find.text('DISCARD'));
      await pumpUntilFound(tester, find.text('MUTATE'));
      final afterDiscard = await tester.runAsync(
        () => EditorDraftDao().read('workout:999'),
      );
      expect(afterDiscard, isNull);
    },
  );

  testWidgets(
    'EditorDraftCubit.withContext reuses provided cubit and creates a temporary one when absent',
    (tester) async {
      final draftCubit = EditorDraftCubit();
      addTearDown(draftCubit.close);
      bool calledWithCubit = false;
      bool calledWithoutCubit = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (noCubitContext) {
              return BlocProvider<EditorDraftCubit>.value(
                value: draftCubit,
                child: Builder(
                  builder: (withCubitContext) => Column(
                    children: [
                      TextButton(
                        onPressed: () => EditorDraftCubit.withContext(
                          noCubitContext,
                          (_) async => calledWithoutCubit = true,
                        ),
                        child: const Text('NO_CUBIT'),
                      ),
                      TextButton(
                        onPressed: () => EditorDraftCubit.withContext(
                          withCubitContext,
                          (_) async => calledWithCubit = true,
                        ),
                        child: const Text('WITH_CUBIT'),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      );

      await tester.tap(find.text('NO_CUBIT'));
      await tester.tap(find.text('WITH_CUBIT'));
      await tester.pump();
      expect(calledWithoutCubit, isTrue);
      expect(calledWithCubit, isTrue);

      final session = EditorDraftSession(
        scope: 'workout:1',
        context: tester.element(find.text('WITH_CUBIT')),
      );
      session.scheduleLazy(() => '{"v":1}');
      await tester.runAsync(() => session.flushPending());
      session.dispose();
      // Calling dispose a second time should be safe / idempotent.
      session.dispose();
    },
  );

  test('WorkoutPlanWeekEditorData.fromDraft rejects corrupt data and unknown enums', () {
    expect(
      () => WorkoutPlanWeekEditorData.fromDraft({
        'startWeek': 1,
        'endWeek': 1,
        'phase': 'not_a_real_phase',
        'days': const [],
      }),
      throwsArgumentError,
    );
    expect(
      () => WorkoutPlanWeekEditorData.fromDraft({
        'startWeek': 'bad',
        'endWeek': 1,
        'days': const [],
      }),
      throwsA(isA<TypeError>()),
    );
    expect(
      () => WorkoutPlanWeekEditorData.fromDraft({
        'startWeek': 0,
        'endWeek': 1,
        'days': const [],
      }),
      throwsFormatException,
    );
    expect(
      () => WorkoutPlanWeekEditorData.fromDraft({
        'startWeek': -1,
        'endWeek': 1,
        'days': const [],
      }),
      throwsFormatException,
    );
    expect(
      () => WorkoutPlanWeekEditorData.fromDraft({
        'startWeek': 3,
        'endWeek': 2,
        'days': const [],
      }),
      throwsFormatException,
    );
  });

  testWidgets(
    'WorkoutPlanWeeksEditor refreshes baseline fingerprint after saving so A->B->A persists A',
    (tester) async {
      final repo = WorkoutPlanRepository.create();
      final created = (await tester.runAsync(
        () => repo.createWorkoutPlan(
          const WorkoutPlanInput(
            name: 'Fingerprint Round Trip',
            difficulty: Difficulty.beginner,
            scheduleType: WorkoutPlanScheduleType.fixed,
          ),
        ),
      ))!;
      final planId = created.value.id;

      final planCubit = await pumpWeeksEditor(
        tester,
        workoutPlanId: planId,
        initialWeeks: [weekDto(1)],
      );

      Future<int?> saveAndReadEndWeek(int expected) async {
        await tester.tap(find.text('SAVE'));
        for (int i = 0; i < 40; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump();
          if (i > 0 && !planCubit.state.isLoading) break;
        }
        await tester.pumpAndSettle();
        final res = await tester.runAsync(() => repo.getWorkoutPlan(planId));
        expect(res?.isOk(), isTrue);
        return res?.value.weeks?.singleOrNull?.endWeek;
      }

      // Save A (1 week) -> B (2 weeks)
      await tester.tap(find.text('Week 1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 week'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2 weeks').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('DONE'));
      await tester.pumpAndSettle();
      expect(await saveAndReadEndWeek(2), 2);

      // Save B (2 weeks) -> A (1 week) while editor remains mounted as root route
      await tester.ensureVisible(find.text('Weeks 1–2'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Weeks 1–2'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2 weeks'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 week').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('DONE'));
      await tester.pumpAndSettle();
      expect(await saveAndReadEndWeek(1), 1);
    },
  );
}
