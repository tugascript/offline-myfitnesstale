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

import 'dart:convert';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/models/sqlite/editor_draft_model.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_day_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_week_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_workout_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/inputs/workout_plan_input.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/standard_set_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/services/sqlite/editor_draft_dao.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/workout_plans/view_models/workout_plan_cubit.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/editor/weeks/plan_block_overview.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/editor/weeks/workout_plan_editor_data.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/editor/weeks/workout_plan_weeks_editor.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/editor/workout_plan_header_edit_card.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/workout_cubit.dart';

import '../../support/editor_test_helpers.dart';
import '../../support/test_database.dart';
import '../../support/workout_test_fixtures.dart';

void main() {
  final testDatabase = TestDatabase();

  setUpAll(() async {
    await testDatabase.initialize();
  });

  tearDown(() async {
    final db = await testDatabase.db;
    await db.delete(EditorDraft.table);
    await testDatabase.clearWorkoutPlanTables();
    await testDatabase.clearWorkoutTables();
  });

  tearDownAll(() async {
    await testDatabase.destroy();
  });

  testWidgets(
    'EditorWorkspace clears corrupt draft, respects autoResume, and does not freeze when !canPop',
    (tester) async {
      final dao = EditorDraftDao();
      const scope = 'test:workspace';
      await tester.runAsync(() => dao.write(scope, '{corrupt'));

      await tester.pumpWidget(
        MaterialApp(
          home: EditorWorkspace(
            scope: scope,
            title: 'Test Editor',
            header: const Text('Header'),
            dataVersion: ValueNotifier(0),
            buildItems: () => const [
              {'id': 1},
            ],
            restore: (_) {},
            add: () {},
            addLabel: 'Add item',
            save: () async => true,
            busy: false,
            sliver: const SliverToBoxAdapter(child: Text('Body')),
          ),
        ),
      );
      await pumpUntilFound(tester, find.text('Body'));

      expect(await tester.runAsync(() => dao.read(scope)), isNull);
      expect(find.text('Body'), findsOneWidget);

      // Verify !canPop() back tap does not freeze the editor
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Body'), findsOneWidget);

      // Verify autoResume restores directly without a second prompt
      final base = jsonEncode({
        'revision': '',
        'details': null,
        'rows': [
          {'id': 1},
        ],
      });
      await tester.runAsync(
        () => dao.write(
          scope,
          jsonEncode({
            'base': base,
            'items': {
              'revision': '',
              'details': null,
              'rows': [
                {'id': 99},
              ],
            },
          }),
        ),
      );
      List<Map<String, dynamic>>? restored;
      await tester.pumpWidget(
        MaterialApp(
          home: EditorWorkspace(
            key: const ValueKey('auto'),
            scope: scope,
            autoResume: true,
            title: 'Test Editor',
            header: const Text('Header'),
            dataVersion: ValueNotifier(0),
            buildItems: () => const [
              {'id': 1},
            ],
            restore: (rows) => restored = rows,
            add: () {},
            addLabel: 'Add item',
            save: () async => true,
            busy: false,
            sliver: const SliverToBoxAdapter(child: Text('Body')),
          ),
        ),
      );
      await pumpUntilFound(tester, find.text('Body'));
      expect(restored, [
        {'id': 99},
      ]);
      expect(find.text('Resume unfinished changes?'), findsNothing);
    },
  );

  testWidgets(
    'PlanBlockOverview handles >12 week duration at 320px/200% scale and uses weekday names in copy menu',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      var week = WorkoutPlanWeekEditorData(
        startWeek: 1,
        endWeek: 16,
        days: [
          WorkoutPlanDayEditorData(day: 1, isRestDay: true, workouts: const []),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(
            body: PlanBlockOverview(
              week: week,
              advanced: false,
              moving: false,
              onChanged: (next) => week = next,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('16 weeks'), findsOneWidget);

      await tester.tap(find.byTooltip('Day actions'));
      await tester.pumpAndSettle();
      expect(find.text('Copy to Tuesday'), findsOneWidget);
      expect(find.text('Copy to day 2'), findsNothing);
    },
  );

  testWidgets(
    'WorkoutPlanWeeksEditor saves staged header metadata even when week fingerprint matches',
    (tester) async {
      final planId = await tester.runAsync(() async {
        final planRepo = WorkoutPlanRepository.create();
        final res = await planRepo.createWorkoutPlan(
          const WorkoutPlanInput(
            name: 'Original Plan Name',
            difficulty: Difficulty.beginner,
          ),
        );
        return res.value.id;
      });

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
              workoutPlanId: planId!,
              currentVersion: 1,
              initialWeeks: const [],
              creation: const WorkoutPlanInput(
                name: 'Renamed Plan Header',
                difficulty: Difficulty.intermediate,
              ),
              header: const Text('Header'),
            ),
          ),
        ),
      );
      for (int i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump();
        if (find.text('SAVE').evaluate().isNotEmpty) break;
      }
      await tester.pumpAndSettle();

      await tester.tap(find.text('SAVE'));
      for (int i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump();
        if (find.text('SAVE').evaluate().isEmpty) break;
      }
      await tester.pumpAndSettle();

      final refreshed = await tester.runAsync(
        () => WorkoutPlanRepository.create().getWorkoutPlan(planId),
      );
      expect(refreshed!.value.name, 'Renamed Plan Header');
      expect(refreshed.value.difficulty, Difficulty.intermediate);
    },
  );

  test('WorkoutCubit refreshes state.workouts on atomic creation', () async {
    final db = await testDatabase.db;
    final exId = await createTestStrengthExercise(
      db,
      name: 'Atomic Refresh Ex',
    );
    final cubit = WorkoutCubit(workoutRepository: WorkoutRepository.create());
    addTearDown(cubit.close);

    await cubit.batchUpsertBasicWorkoutSets(
      workoutId: 0,
      creation: const WorkoutInput(
        name: 'Atomic Created Workout',
        difficulty: Difficulty.beginner,
        editorType: EditorType.basic,
      ),
      sets: [
        StandardSetInput(
          minSets: 3,
          maxSets: 0,
          minReps: 8,
          maxReps: 12,
          toMaxReps: false,
          recommendedRestSecs: 90,
          maxRestSecs: 0,
          exerciseId: exId,
        ),
      ],
    );

    expect(cubit.state.error, isNull);
    expect(
      cubit.state.workouts.any((w) => w.name == 'Atomic Created Workout'),
      isTrue,
    );
  });

  testWidgets(
    'EditorWorkspace restores unpublished draft when header metadata changed and supports forceFullSave',
    (tester) async {
      final dao = EditorDraftDao();
      const scope = 'workout:new:opaque-1';
      await tester.runAsync(
        () => dao.write(
          scope,
          jsonEncode({
            'base': jsonEncode({
              'revision': '',
              'details': {'name': 'Original Draft Name'},
              'rows': <Map<String, dynamic>>[],
            }),
            'items': {
              'revision': '',
              'details': {'name': 'Renamed Draft Name'},
              'rows': [
                {'id': 42},
              ],
            },
          }),
        ),
      );

      List<Map<String, dynamic>>? restoredRows;
      Map<String, dynamic>? restoredMeta;
      await tester.pumpWidget(
        MaterialApp(
          home: EditorWorkspace(
            scope: scope,
            isUnpublished: true,
            autoResume: true,
            title: 'Unpublished Editor',
            header: const Text('Header'),
            metadata: const {'name': 'Renamed Draft Name'},
            restoreMetadata: (meta) => restoredMeta = meta,
            dataVersion: ValueNotifier(0),
            buildItems: () => const [],
            restore: (rows) => restoredRows = rows,
            add: () {},
            addLabel: 'Add item',
            save: () async => true,
            busy: false,
            sliver: const SliverToBoxAdapter(child: Text('Body')),
          ),
        ),
      );
      await pumpUntilFound(tester, find.text('Body'));

      expect(restoredMeta?['name'], 'Renamed Draft Name');
      expect(restoredRows, [
        {'id': 42},
      ]);

      int saveCalls = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: EditorWorkspace(
            key: const ValueKey('force-save'),
            scope: 'workout:999',
            startsDirty: true,
            title: 'Upgraded Editor',
            header: const Text('Header'),
            dataVersion: ValueNotifier(0),
            buildItems: () => const [
              {'id': 1},
            ],
            restore: (_) {},
            add: () {},
            addLabel: 'Add item',
            save: () async {
              saveCalls++;
              return true;
            },
            busy: false,
            sliver: const SliverToBoxAdapter(child: Text('Body')),
          ),
        ),
      );
      await pumpUntilFound(tester, find.text('Body'));
      await tester.tap(find.text('SAVE'));
      await tester.pumpAndSettle();
      expect(saveCalls, 1);
    },
  );

  testWidgets(
    'UnpublishedEditors discards draft on delete tap and showEditorChoiceModal handles 320px/200% scale',
    (tester) async {
      final dao = EditorDraftDao();
      const scope = 'workout:new:discard-me';
      await tester.runAsync(
        () => dao.write(
          scope,
          jsonEncode({
            'base': 'x',
            'items': {
              'details': {'name': 'Discardable Workout'},
            },
          }),
        ),
      );

      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  UnpublishedEditors(
                    kinds: const ['workout'],
                    onSelect: (_) {},
                  ),
                  AppElevatedButton(
                    label: 'Open Choice',
                    onPressed: () => showEditorChoiceModal<String>(
                      context,
                      title: 'Resume unfinished changes?',
                      icon: Icons.restore_outlined,
                      message:
                          'You have unsaved edits from an earlier session.',
                      options: const [
                        EditorChoiceOption(
                          value: 'resume',
                          label: 'Resume',
                          isPrimary: true,
                        ),
                        EditorChoiceOption(
                          value: 'discard',
                          label: 'Discard',
                          isDestructive: true,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await pumpUntilFound(tester, find.text('RESUME DISCARDABLE WORKOUT'));

      expect(find.text('RESUME DISCARDABLE WORKOUT'), findsOneWidget);
      await tester.tap(find.byTooltip('Discard draft'));
      await tester.pumpAndSettle();
      expect(find.text('DISCARD DRAFT?'), findsOneWidget);
      await tester.ensureVisible(find.text('DISCARD'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('DISCARD'));
      await tester.pump();
      for (int i = 0; i < 40; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump();
        if (find.text('RESUME DISCARDABLE WORKOUT').evaluate().isEmpty) break;
      }
      await tester.pumpAndSettle();
      expect(find.text('RESUME DISCARDABLE WORKOUT'), findsNothing);
      expect(await tester.runAsync(() => dao.read(scope)), isNull);

      await tester.tap(find.text('OPEN CHOICE'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Resume unfinished changes?'), findsOneWidget);
      expect(find.text('RESUME'), findsOneWidget);
      expect(find.text('DISCARD'), findsOneWidget);
    },
  );

  testWidgets(
    'EditorWorkspace itemCount & dirty cue and PlanBlockOverview day states render cleanly at 320px/200% scale',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: EditorWorkspace(
            scope: 'test:polish-state',
            startsDirty: true,
            title: 'Edit Workout',
            sectionTitle: 'Exercises',
            itemCount: 3,
            header: const Text('Header'),
            dataVersion: ValueNotifier(0),
            buildItems: () => const [
              {'id': 1},
            ],
            restore: (_) {},
            add: () {},
            addLabel: 'Add exercise',
            save: () async => true,
            busy: false,
            sliver: SliverToBoxAdapter(
              child: SizedBox(
                height: 600,
                child: PlanBlockOverview(
                  week: WorkoutPlanWeekEditorData(
                    startWeek: 1,
                    endWeek: 1,
                    days: [
                      WorkoutPlanDayEditorData(
                        day: 1,
                        isRestDay: true,
                        workouts: const [],
                      ),
                      WorkoutPlanDayEditorData(
                        day: 2,
                        isRestDay: false,
                        workouts: [
                          WorkoutPlanWorkoutEditorData(
                            workoutId: 1,
                            workoutName: 'Push Day',
                          ),
                        ],
                      ),
                    ],
                  ),
                  advanced: false,
                  moving: false,
                  onChanged: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      for (int i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump();
        if (find.text('Recovery day').evaluate().isNotEmpty) {
          break;
        }
      }
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        find.text('Unsaved changes · Draft saved locally'),
        findsOneWidget,
      );
      expect(find.text('3'), findsOneWidget);
      expect(find.text('Rest'), findsOneWidget);
      expect(find.text('Recovery day'), findsOneWidget);
      expect(find.text('Push Day'), findsOneWidget);
      expect(find.text('Unscheduled'), findsNWidgets(5));
    },
  );

  testWidgets(
    'WorkoutPlanWeeksEditor saves sparse fixed weekdays as manual without collisions on reload',
    (tester) async {
      final planRepo = WorkoutPlanRepository.create();
      final workoutId = (await tester.runAsync(() async {
        final db = await testDatabase.db;
        return createTestWorkout(db, name: 'Sparse Day Workout');
      }))!;
      final planCubit = WorkoutPlanCubit(workoutPlanRepository: planRepo);
      final workoutCubit = WorkoutCubit(
        workoutRepository: WorkoutRepository.create(),
      );
      addTearDown(planCubit.close);
      addTearDown(workoutCubit.close);

      // Schedule only Tuesday (day 2) and Thursday (day 4)
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<WorkoutPlanCubit>.value(value: planCubit),
            BlocProvider<WorkoutCubit>.value(value: workoutCubit),
          ],
          child: MaterialApp(
            home: WorkoutPlanWeeksEditor(
              workoutPlanId: 0,
              currentVersion: 0,
              scheduleType: WorkoutPlanScheduleType.fixed,
              initialWeeks: [
                WorkoutPlanWeekDto(
                  id: 1,
                  planVersion: 1,
                  startWeek: 1,
                  endWeek: 1,
                  totalDays: 2,
                  totalWorkouts: 2,
                  scheduleMode: WorkoutPlanWeekScheduleMode.manual,
                  days: [
                    WorkoutPlanDayDto(
                      id: 1,
                      planVersion: 1,
                      day: 2,
                      totalWorkouts: 1,
                      isRestDay: false,
                      planWorkouts: [
                        WorkoutPlanWorkoutDto(
                          id: 1,
                          planVersion: 1,
                          position: 1,
                          workoutId: workoutId,
                        ),
                      ],
                    ),
                    WorkoutPlanDayDto(
                      id: 2,
                      planVersion: 1,
                      day: 4,
                      totalWorkouts: 1,
                      isRestDay: false,
                      planWorkouts: [
                        WorkoutPlanWorkoutDto(
                          id: 2,
                          planVersion: 1,
                          position: 1,
                          workoutId: workoutId,
                        ),
                      ],
                    ),
                  ],
                ),
              ],
              creation: const WorkoutPlanInput(
                name: 'Sparse Fixed Plan',
                difficulty: Difficulty.beginner,
                scheduleType: WorkoutPlanScheduleType.fixed,
              ),
              header: const Text('Header'),
            ),
          ),
        ),
      );
      for (int i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump();
        if (find.text('SAVE').evaluate().isNotEmpty) break;
      }
      await tester.pumpAndSettle();

      // Open the Week 1 block card, change duration 1 week -> 2 weeks, tap DONE, then SAVE
      await tester.tap(find.text('Week 1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 week'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2 weeks').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('DONE'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('SAVE'));
      for (int i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump();
        if (planCubit.state.selectedWorkoutPlan != null) break;
      }
      await tester.pumpAndSettle();

      final savedId = planCubit.state.selectedWorkoutPlan!.id;
      final savedPlan = await tester.runAsync(
        () => planRepo.getWorkoutPlan(savedId),
      );
      expect(savedPlan!.isOk(), isTrue);
      final savedWeek = savedPlan.value.weeks!.single;
      expect(savedWeek.scheduleMode, WorkoutPlanWeekScheduleMode.manual);
      expect(savedWeek.days.map((d) => d.day).toList(), [1, 2, 3, 4, 5, 6, 7]);
      expect(savedWeek.days[1].isRestDay, isFalse);
      expect(savedWeek.days[1].planWorkouts, hasLength(1));
      expect(savedWeek.days[3].isRestDay, isFalse);
      expect(savedWeek.days[3].planWorkouts, hasLength(1));
      expect(savedWeek.days[0].isRestDay, isTrue);
    },
  );

  testWidgets(
    'WorkoutPlanWeeksEditor 2-level block flow fits 320px width and 2.0x text scale',
    (tester) async {
      tester.view.physicalSize = const Size(320, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final planCubit = WorkoutPlanCubit(
        workoutPlanRepository: WorkoutPlanRepository.create(),
      );
      final workoutCubit = WorkoutCubit(
        workoutRepository: WorkoutRepository.create(),
      );
      addTearDown(planCubit.close);
      addTearDown(workoutCubit.close);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 844),
            textScaler: TextScaler.linear(2.0),
          ),
          child: MultiBlocProvider(
            providers: [
              BlocProvider<WorkoutPlanCubit>.value(value: planCubit),
              BlocProvider<WorkoutCubit>.value(value: workoutCubit),
            ],
            child: MaterialApp(
              home: WorkoutPlanWeeksEditor(
                workoutPlanId: 0,
                currentVersion: 0,
                scheduleType: WorkoutPlanScheduleType.moving,
                initialWeeks: const [],
                header: const Text('Header'),
              ),
            ),
          ),
        ),
      );
      for (int i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump();
        if (find.text('ADD BLOCK').evaluate().isNotEmpty) break;
      }
      await tester.pumpAndSettle();

      await tester.tap(find.text('ADD BLOCK'));
      await tester.pumpAndSettle();
      expect(find.byType(PlanBlockOverview), findsOneWidget);
      await tester.tap(find.text('DONE'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Week 1'), findsOneWidget);
    },
  );

  testWidgets(
    'PlanBlockOverview opens Basic Day bottom sheet without Add Workout list, and Advanced Day full page with Add Workout',
    (tester) async {
      final week = WorkoutPlanWeekEditorData(
        startWeek: 1,
        endWeek: 1,
        days: [
          WorkoutPlanDayEditorData(day: 1, isRestDay: false, workouts: []),
        ],
      );

      // 1. Basic mode -> Bottom sheet with direct single-workout row (no Add Workout button)
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlanBlockOverview(
              week: week,
              advanced: false,
              moving: false,
              onChanged: (_) {},
            ),
          ),
        ),
      );
      await tester.tap(find.text('Monday'));
      await tester.pumpAndSettle();

      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.text('Add Workout'), findsNothing);
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      // 2. Advanced mode -> Full page with Add Workout list
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlanBlockOverview(
              week: week,
              advanced: true,
              moving: false,
              onChanged: (_) {},
            ),
          ),
        ),
      );
      await tester.tap(find.text('Monday'));
      await tester.pumpAndSettle();

      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('Add Workout'), findsOneWidget);
    },
  );

  testWidgets(
    'WorkoutPlanHeaderEditCard switches Basic/Advanced mode and locks when required by schedule',
    (tester) async {
      bool? submittedAdvanced;
      final plan = WorkoutPlanDto(
        id: 1,
        name: 'Plan A',
        isFavorite: false,
        difficulty: Difficulty.beginner,
        scheduleType: WorkoutPlanScheduleType.fixed,
        currentVersion: 1,
        totalWeeks: 1,
        totalDays: 1,
        totalWorkouts: 1,
        createdBy: CreatedBy.user,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: WorkoutPlanHeaderEditCard(
                plan: plan,
                isLoading: false,
                initialAdvanced: false,
                canChangeEditorMode: true,
                onAdvancedSubmitted: (v) => submittedAdvanced = v,
                onCancel: () {},
                onSubmit: ({
                  required name,
                  required isFavorite,
                  required difficulty,
                  required scheduleType,
                  description,
                }) {},
              ),
            ),
          ),
        ),
      );
      await tester.tap(
        find.byKey(const ValueKey('workout-plan-form-editor-mode')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Advanced').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('UPDATE WORKOUT PLAN'));
      await tester.pumpAndSettle();
      expect(submittedAdvanced, isTrue);

      // Locked when schedule requires Advanced
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: WorkoutPlanHeaderEditCard(
                plan: plan,
                isLoading: false,
                initialAdvanced: true,
                canChangeEditorMode: false,
                onCancel: () {},
                onSubmit: ({
                  required name,
                  required isFavorite,
                  required difficulty,
                  required scheduleType,
                  description,
                }) {},
              ),
            ),
          ),
        ),
      );
      expect(
        find.text(
          'Advanced mode is required by the current schedule (multiple workouts per day or per-workout optionality).',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'EditorWorkspace preserves base hash across resume, edit, keep draft, and reopen',
    (tester) async {
      const scope = 'workout:double-resume';
      final dataVersion = ValueNotifier<int>(0);
      addTearDown(dataVersion.dispose);
      List<Map<String, Object?>> rows = [
        {'id': 1, 'reps': 8},
      ];

      Widget buildEditor(Key key) => MaterialApp(
        home: EditorWorkspace(
          key: key,
          scope: scope,
          title: 'Test Editor',
          header: const Text('Header'),
          dataVersion: dataVersion,
          buildItems: () => rows,
          restore: (restored) => rows = restored.cast<Map<String, Object?>>(),
          add: () {},
          addLabel: 'Add item',
          save: () async => true,
          busy: false,
          sliver: const SliverToBoxAdapter(child: Text('Body')),
        ),
      );

      // 1. Open, edit, and flush draft after 400ms
      await tester.pumpWidget(buildEditor(const ValueKey('session-1')));
      for (int i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
        if (find.text('Body').evaluate().isNotEmpty) break;
      }
      rows = [
        {'id': 1, 'reps': 10},
      ];
      dataVersion.value++;
      await tester.pump(const Duration(milliseconds: 400));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );

      // 2. Reopen -> Resume -> edit again -> flush
      rows = [
        {'id': 1, 'reps': 8},
      ];
      await tester.pumpWidget(buildEditor(const ValueKey('session-2')));
      for (int i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
        if (find.text('Resume unfinished changes?').evaluate().isNotEmpty) {
          break;
        }
      }
      expect(find.text('Resume unfinished changes?'), findsOneWidget);
      await tester.tap(find.text('RESUME'));
      await tester.pumpAndSettle();

      rows = [
        {'id': 1, 'reps': 12},
      ];
      dataVersion.value++;
      await tester.pump(const Duration(milliseconds: 400));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );

      // 3. Reopen third time -> must STILL match saved base (not "Saved version changed")
      rows = [
        {'id': 1, 'reps': 8},
      ];
      await tester.pumpWidget(buildEditor(const ValueKey('session-3')));
      for (int i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
        if (find.text('Resume unfinished changes?').evaluate().isNotEmpty) {
          break;
        }
      }
      expect(find.text('Resume unfinished changes?'), findsOneWidget);
      expect(find.text('Saved version changed'), findsNothing);
    },
  );

  testWidgets(
    'PlanBlockOverview unscheduled + opens Basic sheet, guards empty Done, and avoids Rest Day warning without selected workout',
    (tester) async {
      final week = WorkoutPlanWeekEditorData(
        startWeek: 1,
        endWeek: 1,
        days: const [],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlanBlockOverview(
              week: week,
              advanced: false,
              moving: false,
              onChanged: (_) {},
            ),
          ),
        ),
      );

      // Tap the + icon directly on unscheduled Monday
      await tester.tap(find.byIcon(Icons.add).first);
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);

      // Done must be disabled when no workout is selected and not a rest day
      final doneButton = tester.widget<ElevatedButton>(
        find.ancestor(
          of: find.text('DONE'),
          matching: find.byType(ElevatedButton),
        ),
      );
      expect(doneButton.onPressed, isNull);

      // Change Time Of Day without picking a workout, then toggle Rest day ON:
      // no destructive confirmation dialog should appear.
      await tester.tap(find.text('Anytime'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Morning').last);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Rest day'));
      await tester.pumpAndSettle();
      expect(find.text('Make this a rest day?'), findsNothing);

      // Now Done is enabled for a Rest day
      final enabledDone = tester.widget<ElevatedButton>(
        find.ancestor(
          of: find.text('DONE'),
          matching: find.byType(ElevatedButton),
        ),
      );
      expect(enabledDone.onPressed, isNotNull);
    },
  );

  testWidgets(
    'WorkoutPlanBaseForm locks Editor Mode to Advanced when Moving Days is selected',
    (tester) async {
      bool? submittedAdvanced;
      final plan = WorkoutPlanDto(
        id: 1,
        name: 'Plan Lock Test',
        isFavorite: false,
        difficulty: Difficulty.beginner,
        scheduleType: WorkoutPlanScheduleType.fixed,
        currentVersion: 1,
        totalWeeks: 0,
        totalDays: 0,
        totalWorkouts: 0,
        createdBy: CreatedBy.user,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: WorkoutPlanHeaderEditCard(
                plan: plan,
                isLoading: false,
                initialAdvanced: false,
                canChangeEditorMode: true,
                onAdvancedSubmitted: (v) => submittedAdvanced = v,
                onCancel: () {},
                onSubmit: ({
                  required name,
                  required isFavorite,
                  required difficulty,
                  required scheduleType,
                  description,
                }) {},
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Fixed Weekly'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Moving Days').last);
      await tester.pumpAndSettle();

      expect(
        find.text('Advanced mode is required for moving-day cycles.'),
        findsOneWidget,
      );
      await tester.tap(find.text('UPDATE WORKOUT PLAN'));
      await tester.pumpAndSettle();
      expect(submittedAdvanced, isTrue);
    },
  );

  testWidgets(
    'Populated PlanBlockOverview moving cycle and Advanced day page fit 320px width and 2.0x text scale',
    (tester) async {
      tester.view.physicalSize = const Size(320, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final week = WorkoutPlanWeekEditorData(
        startWeek: 1,
        endWeek: 2,
        days: [
          WorkoutPlanDayEditorData(
            day: 1,
            isRestDay: false,
            workouts: [
              WorkoutPlanWorkoutEditorData(
                workoutId: 1,
                workoutName: 'Push Heavy',
              ),
            ],
          ),
          WorkoutPlanDayEditorData(day: 2, isRestDay: true, workouts: const []),
        ],
      );

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 844),
            textScaler: TextScaler.linear(2.0),
          ),
          child: MaterialApp(
            home: Scaffold(
              body: PlanBlockOverview(
                week: week,
                advanced: true,
                moving: true,
                onChanged: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Day 1'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Add Workout'), findsOneWidget);
    },
  );

  testWidgets(
    'PlanBlockOverview updates moving-cycle Add day limit immediately when Duration changes',
    (tester) async {
      var latestWeek = WorkoutPlanWeekEditorData(
        startWeek: 1,
        endWeek: 1,
        days: [
          for (int d = 1; d <= 7; d++)
            WorkoutPlanDayEditorData(
              day: d,
              isRestDay: true,
              workouts: const [],
            ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlanBlockOverview(
              week: latestWeek,
              advanced: false,
              moving: true,
              onChanged: (next) => latestWeek = next,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('Add day'), 200);
      await tester.pumpAndSettle();

      // At 1 week with 7 days, Add day is disabled and tapping it does not open Day 8.
      await tester.tap(find.text('Add day'));
      await tester.pumpAndSettle();
      expect(find.text('Day 8'), findsNothing);

      // Increase Duration to 2 weeks (limit rises from 7 to 14).
      await tester.scrollUntilVisible(find.text('1 week'), -200);
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 week'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2 weeks').last);
      await tester.pumpAndSettle();
      expect(latestWeek.endWeek, 2);

      await tester.scrollUntilVisible(find.text('Add day'), 200);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add day'));
      await tester.pumpAndSettle();
      expect(find.text('Day 8'), findsOneWidget);
    },
  );

  testWidgets(
    'EditorWorkspace resumes pending autosave after Continue editing for timer and app pause',
    (tester) async {
      final dao = EditorDraftDao();
      const scope = 'workout:resume-pending-autosave';
      final dataVersion = ValueNotifier<int>(0);
      addTearDown(dataVersion.dispose);
      addTearDown(
        () => tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        ),
      );
      List<Map<String, Object?>> rows = [
        {'id': 1, 'reps': 8},
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: EditorWorkspace(
            scope: scope,
            title: 'Test Editor',
            header: const Text('Header'),
            dataVersion: dataVersion,
            buildItems: () => rows,
            restore: (restored) => rows = restored.cast<Map<String, Object?>>(),
            add: () {},
            addLabel: 'Add item',
            save: () async => true,
            busy: false,
            sliver: const SliverToBoxAdapter(child: Text('Body')),
          ),
        ),
      );
      await pumpUntilFound(tester, find.text('Body'));

      // 1. Mutate, tap Back before 350ms debounce fires, choose Continue editing,
      //    then wait past the debounce window and verify the draft was written.
      rows = [
        {'id': 1, 'reps': 10},
      ];
      dataVersion.value++;
      await tester.pump();

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Leave editor?'), findsOneWidget);
      await tester.tap(find.text('CONTINUE EDITING'));
      await tester.pumpAndSettle();

      await tester.pump(const Duration(milliseconds: 400));
      for (int i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
        final draft = await tester.runAsync(() => dao.read(scope));
        if (draft != null && draft.contains('"reps":10')) break;
      }
      final afterTimer = await tester.runAsync(() => dao.read(scope));
      expect(afterTimer, isNotNull);
      expect(afterTimer, contains('"reps":10'));

      // 2. Mutate again, tap Back before 350ms, choose Continue editing,
      //    then immediately pause the app and verify flushPending persists it.
      rows = [
        {'id': 1, 'reps': 14},
      ];
      dataVersion.value++;
      await tester.pump();

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Leave editor?'), findsOneWidget);
      await tester.tap(find.text('CONTINUE EDITING'));
      await tester.pumpAndSettle();

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      for (int i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
        final draft = await tester.runAsync(() => dao.read(scope));
        if (draft != null && draft.contains('"reps":14')) break;
      }
      final afterPause = await tester.runAsync(() => dao.read(scope));
      expect(afterPause, isNotNull);
      expect(afterPause, contains('"reps":14'));
    },
  );

  testWidgets(
    'EditorWorkspace blocks editing on draft read failure until retry succeeds',
    (tester) async {
      final db = await testDatabase.db;
      const scope = 'workout:read-failure-retry';
      addTearDown(() async {
        await db.execute(EditorDraft.tableCreate);
      });
      await tester.runAsync(
        () => db.execute('DROP TABLE IF EXISTS ${EditorDraft.table}'),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: EditorWorkspace(
            scope: scope,
            title: 'Test Editor',
            header: const Text('Header'),
            dataVersion: ValueNotifier(0),
            buildItems: () => const [
              {'id': 1},
            ],
            restore: (_) {},
            add: () {},
            addLabel: 'Add item',
            save: () async => true,
            busy: false,
            sliver: const SliverToBoxAdapter(child: Text('Body')),
          ),
        ),
      );
      await pumpUntilFound(tester, find.text('Could not load local draft'));
      expect(find.text('Body'), findsNothing);
      expect(find.text('RETRY'), findsOneWidget);

      await tester.runAsync(() async {
        await db.execute(EditorDraft.tableCreate);
        await EditorDraftDao().write(
          scope,
          jsonEncode({
            'base': jsonEncode({
              'revision': '1',
              'details': null,
              'rows': [
                {'id': 1},
              ],
            }),
            'items': {
              'revision': '1',
              'details': null,
              'rows': [
                {'id': 99},
              ],
            },
          }),
        );
      });

      await tester.tap(find.text('RETRY'));
      await pumpUntilFound(
        tester,
        find.text('Saved version changed'),
        settle: false,
      );
      expect(find.text('Could not load local draft'), findsNothing);
      expect(find.text('Saved version changed'), findsOneWidget);
    },
  );

  testWidgets(
    'EditorWorkspace detects saved header changes via baselineMetadata when revision matches',
    (tester) async {
      final dao = EditorDraftDao();
      const scope = 'workout:baseline-metadata';
      final dataVersion = ValueNotifier<int>(0);
      addTearDown(dataVersion.dispose);
      final baseSnapshot = jsonEncode({
        'revision': '1',
        'baseDetails': {'name': 'Saved A', 'difficulty': 'beginner'},
        'details': {'name': 'Draft B', 'difficulty': 'beginner'},
        'rows': [
          {'id': 1},
        ],
      });
      await tester.runAsync(
        () => dao.write(
          scope,
          jsonEncode({
            'base': baseSnapshot,
            'items': {
              'revision': '1',
              'baseDetails': {'name': 'Saved A', 'difficulty': 'beginner'},
              'details': {'name': 'Draft B', 'difficulty': 'beginner'},
              'rows': [
                {'id': 2},
              ],
            },
          }),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: EditorWorkspace(
            scope: scope,
            revision: '1',
            baselineMetadata: const {
              'name': 'Saved C',
              'difficulty': 'beginner',
            },
            title: 'Test Editor',
            header: const Text('Header'),
            dataVersion: dataVersion,
            buildItems: () => const [
              {'id': 1},
            ],
            restore: (_) {},
            add: () {},
            addLabel: 'Add item',
            save: () async => true,
            busy: false,
            sliver: const SliverToBoxAdapter(child: Text('Body')),
          ),
        ),
      );
      await pumpUntilFound(
        tester,
        find.text('Saved version changed'),
        settle: false,
      );
      expect(find.text('Saved version changed'), findsOneWidget);
      expect(find.text('Resume unfinished changes?'), findsNothing);
    },
  );

  testWidgets(
    'EditorWorkspace retries failed autosave on lifecycle pause instead of leaving stale draft',
    (tester) async {
      final dao = EditorDraftDao();
      const scope = 'test:failed-autosave-retry';
      final dataVersion = ValueNotifier<int>(0);
      addTearDown(dataVersion.dispose);
      var currentId = 1;
      final db = await testDatabase.db;
      addTearDown(() async {
        await db.execute('DROP TRIGGER IF EXISTS fail_draft_update_test');
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
      });

      await tester.pumpWidget(
        MaterialApp(
          home: EditorWorkspace(
            scope: scope,
            title: 'Test Editor',
            header: const Text('Header'),
            dataVersion: dataVersion,
            buildItems: () => [
              {'id': currentId},
            ],
            restore: (_) {},
            add: () {},
            addLabel: 'Add item',
            save: () async => true,
            busy: false,
            sliver: const SliverToBoxAdapter(child: Text('Body')),
          ),
        ),
      );
      await pumpUntilFound(tester, find.text('Body'));

      // Save Draft v1.
      currentId = 2;
      dataVersion.value++;
      await tester.pump(const Duration(milliseconds: 450));
      await tester.runAsync(() async {
        final raw = await dao.read(scope);
        expect(raw, contains('"id":2'));
      });
      await tester.pump();
      expect(
        find.text('Unsaved changes · Draft saved locally'),
        findsOneWidget,
      );

      // Fail UPDATE for Edit v2.
      await tester.runAsync(() async {
        await db.execute('''
          CREATE TRIGGER fail_draft_update_test BEFORE UPDATE ON ${EditorDraft.table}
          BEGIN
            SELECT RAISE(ABORT, 'simulated update failure');
          END;
        ''');
      });
      currentId = 3;
      dataVersion.value++;
      await tester.pump(const Duration(milliseconds: 450));
      await pumpUntilFound(
        tester,
        find.text('Unsaved changes · Local draft failed to save'),
      );
      expect(
        find.text('Unsaved changes · Local draft failed to save'),
        findsOneWidget,
      );
      expect(await tester.runAsync(() => dao.read(scope)), contains('"id":2'));

      // Clear trigger and pause app — failed autosave must retry v2.
      await tester.runAsync(
        () => db.execute('DROP TRIGGER IF EXISTS fail_draft_update_test'),
      );
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await pumpUntilFound(
        tester,
        find.text('Unsaved changes · Draft saved locally'),
      );
      expect(await tester.runAsync(() => dao.read(scope)), contains('"id":3'));
    },
  );

  testWidgets(
    'EditorWorkspace reschedules autosave on Continue editing after failed autosave',
    (tester) async {
      final dao = EditorDraftDao();
      const scope = 'test:failed-autosave-continue';
      final dataVersion = ValueNotifier<int>(0);
      addTearDown(dataVersion.dispose);
      var currentId = 1;
      final db = await testDatabase.db;
      addTearDown(() async {
        await db.execute('DROP TRIGGER IF EXISTS fail_draft_update_continue');
      });

      await tester.pumpWidget(
        MaterialApp(
          home: EditorWorkspace(
            scope: scope,
            title: 'Test Editor',
            header: const Text('Header'),
            dataVersion: dataVersion,
            buildItems: () => [
              {'id': currentId},
            ],
            restore: (_) {},
            add: () {},
            addLabel: 'Add item',
            save: () async => true,
            busy: false,
            sliver: const SliverToBoxAdapter(child: Text('Body')),
          ),
        ),
      );
      await pumpUntilFound(tester, find.text('Body'));

      // Save Draft v1.
      currentId = 2;
      dataVersion.value++;
      await tester.pump(const Duration(milliseconds: 450));
      await tester.runAsync(() async {
        expect(await dao.read(scope), contains('"id":2'));
      });

      // Fail UPDATE for Edit v2.
      await tester.runAsync(() async {
        await db.execute('''
          CREATE TRIGGER fail_draft_update_continue BEFORE UPDATE ON ${EditorDraft.table}
          BEGIN
            SELECT RAISE(ABORT, 'simulated update failure');
          END;
        ''');
      });
      currentId = 3;
      dataVersion.value++;
      await tester.pump(const Duration(milliseconds: 450));
      await pumpUntilFound(
        tester,
        find.text('Unsaved changes · Local draft failed to save'),
      );
      expect(
        find.text('Unsaved changes · Local draft failed to save'),
        findsOneWidget,
      );

      // Clear trigger, tap Back -> Continue editing, and verify rescheduled autosave persists v2.
      await tester.runAsync(
        () => db.execute('DROP TRIGGER IF EXISTS fail_draft_update_continue'),
      );
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('CONTINUE EDITING'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 450));
      await pumpUntilFound(
        tester,
        find.text('Unsaved changes · Draft saved locally'),
      );
      expect(await tester.runAsync(() => dao.read(scope)), contains('"id":3'));
    },
  );

  testWidgets(
    'EditorWorkspace blocks exit when reverting to clean fails to delete draft',
    (tester) async {
      final dao = EditorDraftDao();
      const scope = 'test:failed-delete-exit';
      final dataVersion = ValueNotifier<int>(0);
      addTearDown(dataVersion.dispose);
      var currentId = 1;
      final db = await testDatabase.db;
      addTearDown(() async {
        await db.execute('DROP TRIGGER IF EXISTS fail_draft_delete_exit');
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => AppElevatedButton(
                label: 'Open Editor',
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => EditorWorkspace(
                        scope: scope,
                        title: 'Test Editor',
                        header: const Text('Header'),
                        dataVersion: dataVersion,
                        buildItems: () => [
                          {'id': currentId},
                        ],
                        restore: (_) {},
                        add: () {},
                        addLabel: 'Add item',
                        save: () async => true,
                        busy: false,
                        sliver: const SliverToBoxAdapter(child: Text('Body')),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('OPEN EDITOR'));
      await pumpUntilFound(tester, find.text('Body'));

      // Save Draft v1.
      currentId = 2;
      dataVersion.value++;
      await tester.pump(const Duration(milliseconds: 450));
      await tester.runAsync(() async {
        expect(await dao.read(scope), contains('"id":2'));
      });

      // Block DELETE and revert back to clean.
      await tester.runAsync(() async {
        await db.execute('''
          CREATE TRIGGER fail_draft_delete_exit BEFORE DELETE ON ${EditorDraft.table}
          BEGIN
            SELECT RAISE(ABORT, 'simulated delete failure');
          END;
        ''');
      });
      currentId = 1;
      dataVersion.value++;
      await tester.pump(const Duration(milliseconds: 450));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      expect(await tester.runAsync(() => dao.read(scope)), contains('"id":2'));

      // Back must show error and stay in the editor.
      await tester.tap(find.byTooltip('Back'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Could not update draft.'), findsOneWidget);
      expect(find.text('Local draft could not be removed'), findsOneWidget);
      expect(find.text('Body'), findsOneWidget);

      // Clear trigger and exit cleanly.
      await tester.runAsync(
        () => db.execute('DROP TRIGGER IF EXISTS fail_draft_delete_exit'),
      );
      await tester.tap(find.byTooltip('Back'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await pumpUntilFound(tester, find.text('OPEN EDITOR'));
      expect(find.text('OPEN EDITOR'), findsOneWidget);
      expect(await tester.runAsync(() => dao.read(scope)), isNull);
    },
  );

  testWidgets(
    'EditorWorkspace does not silently delete draft on pause after aborted Discard',
    (tester) async {
      final dao = EditorDraftDao();
      const scope = 'test:aborted-discard-delete';
      final dataVersion = ValueNotifier<int>(0);
      addTearDown(dataVersion.dispose);
      var currentId = 1;
      final db = await testDatabase.db;
      addTearDown(() async {
        await db.execute('DROP TRIGGER IF EXISTS fail_draft_delete_discard');
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
      });

      await tester.pumpWidget(
        MaterialApp(
          home: EditorWorkspace(
            scope: scope,
            title: 'Test Editor',
            header: const Text('Header'),
            dataVersion: dataVersion,
            buildItems: () => [
              {'id': currentId},
            ],
            restore: (_) {},
            add: () {},
            addLabel: 'Add item',
            save: () async => true,
            busy: false,
            sliver: const SliverToBoxAdapter(child: Text('Body')),
          ),
        ),
      );
      await pumpUntilFound(tester, find.text('Body'));

      // Save Draft v1.
      currentId = 2;
      dataVersion.value++;
      await tester.pump(const Duration(milliseconds: 450));
      await tester.runAsync(() async {
        expect(await dao.read(scope), contains('"id":2'));
      });

      // Block DELETE, attempt Discard via Back, and verify it fails cleanly.
      await tester.runAsync(() async {
        await db.execute('''
          CREATE TRIGGER fail_draft_delete_discard BEFORE DELETE ON ${EditorDraft.table}
          BEGIN
            SELECT RAISE(ABORT, 'simulated delete failure');
          END;
        ''');
      });
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('DISCARD'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Could not update draft.'), findsOneWidget);

      // Clear trigger and pause app — aborted Discard must NOT wipe the draft.
      await tester.runAsync(
        () => db.execute('DROP TRIGGER IF EXISTS fail_draft_delete_discard'),
      );
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      expect(await tester.runAsync(() => dao.read(scope)), contains('"id":2'));
    },
  );
}
