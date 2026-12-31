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
import 'package:myfitnesstale/src/ui/common/editors/editor_draft_session.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/workout_plans/view_models/workout_plan_cubit.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/editor/weeks/plan_block_overview.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/editor/weeks/workout_plan_editor_data.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/editor/weeks/workout_plan_editor_rules.dart';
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

  Widget buildWorkspace({
    Key? key,
    required String scope,
    String title = 'Test Editor',
    String revision = '',
    Map<String, Object?>? metadata,
    Map<String, Object?>? baselineMetadata,
    bool autoResume = false,
    bool isUnpublished = false,
    bool startsDirty = false,
    String? sectionTitle,
    int? itemCount,
    ValueNotifier<int>? dataVersion,
    List<Map<String, Object?>> Function()? buildItems,
    List<Map<String, Object?>> Function()? buildBaselineItems,
    void Function(List<Map<String, dynamic>>)? restore,
    void Function(Map<String, dynamic>)? restoreMetadata,
    Future<bool> Function()? save,
    Widget? sliver,
    String addLabel = 'Add item',
  }) => EditorWorkspace(
    key: key,
    scope: scope,
    title: title,
    revision: revision,
    metadata: metadata,
    baselineMetadata: baselineMetadata,
    autoResume: autoResume,
    isUnpublished: isUnpublished,
    startsDirty: startsDirty,
    sectionTitle: sectionTitle,
    itemCount: itemCount,
    header: const Text('Header'),
    dataVersion: dataVersion ?? ValueNotifier(0),
    buildItems:
        buildItems ??
        () => const [
          {'id': 1},
        ],
    buildBaselineItems: buildBaselineItems,
    restore: restore ?? (_) {},
    restoreMetadata: restoreMetadata,
    add: () {},
    addLabel: addLabel,
    save: save ?? () async => true,
    busy: false,
    sliver: sliver ?? const SliverToBoxAdapter(child: Text('Body')),
  );

  Future<String?> waitForDraft(
    WidgetTester tester,
    EditorDraftDao dao,
    String scope,
    String expectedSubstring,
  ) async {
    String? draft;
    for (int i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
      draft = await tester.runAsync<String?>(() => dao.read(scope));
      if (draft != null && draft.contains(expectedSubstring)) return draft;
    }
    return draft;
  }

  String draftEnvelope({
    String revision = '',
    Map<String, Object?>? baseDetails,
    Map<String, Object?>? details,
    List<Map<String, Object?>> baseRows = const [
      {'id': 1},
    ],
    List<Map<String, Object?>> itemRows = const [
      {'id': 99},
    ],
  }) => jsonEncode({
    'base': jsonEncode({
      'revision': revision,
      'baseDetails': ?baseDetails,
      'details': baseDetails,
      'rows': baseRows,
    }),
    'items': {
      'revision': revision,
      'baseDetails': ?baseDetails,
      'details': details,
      'rows': itemRows,
    },
  });

  testWidgets(
    'EditorWorkspace clears corrupt draft, respects autoResume, and does not freeze when !canPop',
    (tester) async {
      final dao = EditorDraftDao();
      const scope = 'test:workspace';
      await tester.runAsync(() => dao.write(scope, '{corrupt'));

      await tester.pumpWidget(MaterialApp(home: buildWorkspace(scope: scope)));
      await pumpUntilFound(tester, find.text('Body'));

      expect(await tester.runAsync(() => dao.read(scope)), isNull);
      expect(find.text('Body'), findsOneWidget);

      // Verify !canPop() back tap does not freeze the editor
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Body'), findsOneWidget);

      // Verify autoResume restores directly without a second prompt
      await tester.runAsync(() => dao.write(scope, draftEnvelope()));
      List<Map<String, dynamic>>? restored;
      await tester.pumpWidget(
        MaterialApp(
          home: buildWorkspace(
            key: const ValueKey('auto'),
            scope: scope,
            autoResume: true,
            restore: (rows) => restored = rows,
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

  Widget buildBlockApp(
    WorkoutPlanWeekEditorData week, {
    bool advanced = false,
    bool moving = false,
    ValueChanged<WorkoutPlanWeekEditorData>? onChanged,
    bool scale2x = false,
  }) {
    final body = Scaffold(
      body: PlanBlockOverview(
        week: week,
        advanced: advanced,
        moving: moving,
        onChanged: onChanged ?? (_) {},
      ),
    );
    return MaterialApp(
      builder: scale2x
          ? (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            )
          : null,
      home: body,
    );
  }

  testWidgets(
    'PlanBlockOverview handles >12 week duration at 320px/200% scale and uses week-agnostic day labels',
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
        buildBlockApp(week, onChanged: (next) => week = next, scale2x: true),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('16 weeks'), findsOneWidget);
      expect(
        find.text('Days 1–7 repeat weekly from the day you start the plan.'),
        findsOneWidget,
      );

      await tester.ensureVisible(find.byTooltip('Day actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Day actions'));
      await tester.pumpAndSettle();
      expect(find.text('Copy to Day 2'), findsOneWidget);
      expect(find.text('Copy to Tuesday'), findsNothing);
    },
  );

  Future<WorkoutPlanCubit> pumpWeeksEditor(
    WidgetTester tester, {
    required int workoutPlanId,
    int currentVersion = 1,
    WorkoutPlanScheduleType scheduleType = WorkoutPlanScheduleType.fixed,
    List<WorkoutPlanWeekDto> initialWeeks = const [],
    WorkoutPlanInput? creation,
    WorkoutPlanRepository? planRepo,
    MediaQueryData? mediaQuery,
    String waitFor = 'SAVE',
  }) async {
    final planCubit = WorkoutPlanCubit(
      workoutPlanRepository: planRepo ?? WorkoutPlanRepository.create(),
    );
    final workoutCubit = WorkoutCubit(
      workoutRepository: WorkoutRepository.create(),
    );
    addTearDown(() async {
      await planCubit.close();
      await workoutCubit.close();
    });
    Widget app = MultiBlocProvider(
      providers: [
        BlocProvider<WorkoutPlanCubit>.value(value: planCubit),
        BlocProvider<WorkoutCubit>.value(value: workoutCubit),
      ],
      child: MaterialApp(
        home: WorkoutPlanWeeksEditor(
          workoutPlanId: workoutPlanId,
          currentVersion: currentVersion,
          scheduleType: scheduleType,
          initialWeeks: initialWeeks,
          creation: creation,
          header: const Text('Header'),
        ),
      ),
    );
    if (mediaQuery != null) app = MediaQuery(data: mediaQuery, child: app);
    await tester.pumpWidget(app);
    await pumpUntilFound(tester, find.text(waitFor));
    return planCubit;
  }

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
      await pumpWeeksEditor(
        tester,
        workoutPlanId: planId!,
        creation: const WorkoutPlanInput(
          name: 'Renamed Plan Header',
          difficulty: Difficulty.intermediate,
        ),
      );

      await tester.tap(find.text('SAVE'));
      await pumpUntilFound(tester, find.text('SAVE'));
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
          draftEnvelope(
            baseDetails: const {'name': 'Original Draft Name'},
            details: const {'name': 'Renamed Draft Name'},
            baseRows: const [],
            itemRows: const [
              {'id': 42},
            ],
          ),
        ),
      );

      List<Map<String, dynamic>>? restoredRows;
      Map<String, dynamic>? restoredMeta;
      await tester.pumpWidget(
        MaterialApp(
          home: buildWorkspace(
            scope: scope,
            isUnpublished: true,
            autoResume: true,
            title: 'Unpublished Editor',
            metadata: const {'name': 'Renamed Draft Name'},
            restoreMetadata: (meta) => restoredMeta = meta,
            buildItems: () => const [],
            restore: (rows) => restoredRows = rows,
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
          home: buildWorkspace(
            key: const ValueKey('force-save'),
            scope: 'workout:999',
            startsDirty: true,
            title: 'Upgraded Editor',
            save: () async {
              saveCalls++;
              return true;
            },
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
          home: buildWorkspace(
            scope: 'test:polish-state',
            startsDirty: true,
            title: 'Edit Workout',
            sectionTitle: 'Exercises',
            itemCount: 3,
            addLabel: 'Add exercise',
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
      await pumpUntilFound(tester, find.text('Recovery day'));

      expect(tester.takeException(), isNull);
      expect(
        find.text('Unsaved changes · Draft saved locally'),
        findsOneWidget,
      );
      expect(find.text('3'), findsOneWidget);
      expect(find.text('Rest', skipOffstage: false), findsOneWidget);
      expect(find.text('Recovery day', skipOffstage: false), findsOneWidget);
      expect(find.text('Push Day', skipOffstage: false), findsOneWidget);
      expect(find.text('Unscheduled', skipOffstage: false), findsNWidgets(5));
    },
  );

  testWidgets(
    'WorkoutPlanWeeksEditor saves sparse fixed 7-day schedules as manual without collisions on reload',
    (tester) async {
      final planRepo = WorkoutPlanRepository.create();
      final workoutId = (await tester.runAsync(() async {
        final db = await testDatabase.db;
        return createTestWorkout(db, name: 'Sparse Day Workout');
      }))!;
      WorkoutPlanDayDto dayWithWorkout(int id, int day) => WorkoutPlanDayDto(
        id: id,
        planVersion: 1,
        day: day,
        totalWorkouts: 1,
        isRestDay: false,
        planWorkouts: [
          WorkoutPlanWorkoutDto(
            id: id,
            planVersion: 1,
            position: 1,
            workoutId: workoutId,
          ),
        ],
      );
      // Schedule only Day 2 and Day 4
      final planCubit = await pumpWeeksEditor(
        tester,
        workoutPlanId: 0,
        currentVersion: 0,
        planRepo: planRepo,
        initialWeeks: [
          WorkoutPlanWeekDto(
            id: 1,
            planVersion: 1,
            startWeek: 1,
            endWeek: 1,
            totalDays: 2,
            totalWorkouts: 2,
            scheduleMode: WorkoutPlanWeekScheduleMode.manual,
            days: [dayWithWorkout(1, 2), dayWithWorkout(2, 4)],
          ),
        ],
        creation: const WorkoutPlanInput(
          name: 'Sparse Fixed Plan',
          difficulty: Difficulty.beginner,
          scheduleType: WorkoutPlanScheduleType.fixed,
        ),
      );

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

      await pumpWeeksEditor(
        tester,
        workoutPlanId: 0,
        currentVersion: 0,
        scheduleType: WorkoutPlanScheduleType.moving,
        mediaQuery: const MediaQueryData(
          size: Size(320, 844),
          textScaler: TextScaler.linear(2.0),
        ),
        waitFor: 'ADD BLOCK',
      );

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
      await tester.pumpWidget(buildBlockApp(week));
      await tester.tap(find.text('Day 1'));
      await tester.pumpAndSettle();

      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.text('Add Workout'), findsNothing);
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      // 2. Advanced mode -> Full page with Add Workout list
      await tester.pumpWidget(buildBlockApp(week, advanced: true));
      await tester.tap(find.text('Day 1'));
      await tester.pumpAndSettle();

      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('Add Workout'), findsOneWidget);
    },
  );

  Future<void> pumpHeaderCard(
    WidgetTester tester, {
    required WorkoutPlanDto plan,
    required bool initialAdvanced,
    required bool canChangeEditorMode,
    ValueChanged<bool>? onAdvancedSubmitted,
  }) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: WorkoutPlanHeaderEditCard(
            plan: plan,
            isLoading: false,
            initialAdvanced: initialAdvanced,
            canChangeEditorMode: canChangeEditorMode,
            onAdvancedSubmitted: onAdvancedSubmitted,
            onCancel: () {},
            onSubmit: ({
              required name,
              required isFavorite,
              required difficulty,
              required scheduleType,
              description,
              picture,
              uploadedPictureBytes,
            }) {},
          ),
        ),
      ),
    ),
  );

  testWidgets(
    'WorkoutPlanHeaderEditCard switches Basic/Advanced mode and locks when required by schedule',
    (tester) async {
      bool? submittedAdvanced;
      const plan = WorkoutPlanDto(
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

      await pumpHeaderCard(
        tester,
        plan: plan,
        initialAdvanced: false,
        canChangeEditorMode: true,
        onAdvancedSubmitted: (v) => submittedAdvanced = v,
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

      await pumpHeaderCard(
        tester,
        plan: plan,
        initialAdvanced: true,
        canChangeEditorMode: false,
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
        home: buildWorkspace(
          key: key,
          scope: scope,
          dataVersion: dataVersion,
          buildItems: () => rows,
          restore: (restored) => rows = restored.cast<Map<String, Object?>>(),
        ),
      );

      // 1. Open, edit, and flush draft after 400ms
      await tester.pumpWidget(buildEditor(const ValueKey('session-1')));
      await pumpUntilFound(tester, find.text('Body'), settle: false);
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
      await pumpUntilFound(
        tester,
        find.text('Resume unfinished changes?'),
        settle: false,
      );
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
      await pumpUntilFound(
        tester,
        find.text('Resume unfinished changes?'),
        settle: false,
      );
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

      await tester.pumpWidget(buildBlockApp(week));

      // Tap the + icon directly on unscheduled Day 1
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

      await pumpHeaderCard(
        tester,
        plan: plan,
        initialAdvanced: false,
        canChangeEditorMode: true,
        onAdvancedSubmitted: (v) => submittedAdvanced = v,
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
        buildBlockApp(week, advanced: true, moving: true, scale2x: true),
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
        buildBlockApp(
          latestWeek,
          moving: true,
          onChanged: (next) => latestWeek = next,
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
          home: buildWorkspace(
            scope: scope,
            dataVersion: dataVersion,
            buildItems: () => rows,
            restore: (restored) => rows = restored.cast<Map<String, Object?>>(),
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
      expect(
        await waitForDraft(tester, dao, scope, '"reps":10'),
        contains('"reps":10'),
      );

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
      expect(
        await waitForDraft(tester, dao, scope, '"reps":14'),
        contains('"reps":14'),
      );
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

      await tester.pumpWidget(MaterialApp(home: buildWorkspace(scope: scope)));
      await pumpUntilFound(tester, find.text('Could not load local draft'));
      expect(find.text('Body'), findsNothing);
      expect(find.text('RETRY'), findsOneWidget);

      await tester.runAsync(() async {
        await db.execute(EditorDraft.tableCreate);
        await EditorDraftDao().write(scope, draftEnvelope(revision: '1'));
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
      await tester.runAsync(
        () => dao.write(
          scope,
          draftEnvelope(
            revision: '1',
            baseDetails: const {'name': 'Saved A', 'difficulty': 'beginner'},
            details: const {'name': 'Draft B', 'difficulty': 'beginner'},
            itemRows: const [
              {'id': 2},
            ],
          ),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: buildWorkspace(
            scope: scope,
            revision: '1',
            baselineMetadata: const {
              'name': 'Saved C',
              'difficulty': 'beginner',
            },
            dataVersion: dataVersion,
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

  Future<void> setDraftTrigger(
    WidgetTester tester,
    String name,
    String event,
  ) async {
    final db = await testDatabase.db;
    await tester.runAsync(() async {
      await db.execute('''
        CREATE TRIGGER $name BEFORE $event ON ${EditorDraft.table}
        BEGIN SELECT RAISE(ABORT, 'simulated $event failure'); END;
      ''');
    });
  }

  Future<void> dropDraftTrigger(WidgetTester tester, String name) async {
    final db = await testDatabase.db;
    await tester.runAsync(() => db.execute('DROP TRIGGER IF EXISTS $name'));
  }

  Future<
    ({
      EditorDraftDao dao,
      ValueNotifier<int> dataVersion,
      void Function(int) setId,
    })
  >
  startDraftTriggerTest(
    WidgetTester tester, {
    required String scope,
    required String trigger,
    bool resetLifecycle = false,
    bool wrapInNavigator = false,
  }) async {
    final dao = EditorDraftDao();
    final dataVersion = ValueNotifier<int>(0);
    addTearDown(dataVersion.dispose);
    addTearDown(() async {
      await dropDraftTrigger(tester, trigger);
      if (resetLifecycle) {
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
      }
    });
    var currentId = 1;
    Widget workspace() => buildWorkspace(
      scope: scope,
      dataVersion: dataVersion,
      buildItems: () => [
        {'id': currentId},
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: wrapInNavigator
            ? Scaffold(
                body: Builder(
                  builder: (context) => AppElevatedButton(
                    label: 'Open Editor',
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => workspace()),
                    ),
                  ),
                ),
              )
            : workspace(),
      ),
    );
    if (wrapInNavigator) await tester.tap(find.text('OPEN EDITOR'));
    await pumpUntilFound(tester, find.text('Body'));
    currentId = 2;
    dataVersion.value++;
    await tester.pump(const Duration(milliseconds: 450));
    expect(await tester.runAsync(() => dao.read(scope)), contains('"id":2'));
    return (dao: dao, dataVersion: dataVersion, setId: (id) => currentId = id);
  }

  testWidgets(
    'EditorWorkspace retries failed autosave on lifecycle pause instead of leaving stale draft',
    (tester) async {
      const scope = 'test:failed-autosave-retry';
      const trigger = 'fail_draft_update_test';
      final h = await startDraftTriggerTest(
        tester,
        scope: scope,
        trigger: trigger,
        resetLifecycle: true,
      );
      await tester.pump();
      expect(
        find.text('Unsaved changes · Draft saved locally'),
        findsOneWidget,
      );

      await setDraftTrigger(tester, trigger, 'UPDATE');
      h.setId(3);
      h.dataVersion.value++;
      await tester.pump(const Duration(milliseconds: 450));
      await pumpUntilFound(
        tester,
        find.text('Unsaved changes · Local draft failed to save'),
      );
      expect(
        await tester.runAsync(() => h.dao.read(scope)),
        contains('"id":2'),
      );

      await dropDraftTrigger(tester, trigger);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await pumpUntilFound(
        tester,
        find.text('Unsaved changes · Draft saved locally'),
      );
      expect(
        await tester.runAsync(() => h.dao.read(scope)),
        contains('"id":3'),
      );
    },
  );

  testWidgets(
    'EditorWorkspace reschedules autosave on Continue editing after failed autosave',
    (tester) async {
      const scope = 'test:failed-autosave-continue';
      const trigger = 'fail_draft_update_continue';
      final h = await startDraftTriggerTest(
        tester,
        scope: scope,
        trigger: trigger,
      );

      await setDraftTrigger(tester, trigger, 'UPDATE');
      h.setId(3);
      h.dataVersion.value++;
      await tester.pump(const Duration(milliseconds: 450));
      await pumpUntilFound(
        tester,
        find.text('Unsaved changes · Local draft failed to save'),
      );

      await dropDraftTrigger(tester, trigger);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('CONTINUE EDITING'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 450));
      await pumpUntilFound(
        tester,
        find.text('Unsaved changes · Draft saved locally'),
      );
      expect(
        await tester.runAsync(() => h.dao.read(scope)),
        contains('"id":3'),
      );
    },
  );

  testWidgets(
    'EditorWorkspace blocks exit when reverting to clean fails to delete draft',
    (tester) async {
      const scope = 'test:failed-delete-exit';
      const trigger = 'fail_draft_delete_exit';
      final h = await startDraftTriggerTest(
        tester,
        scope: scope,
        trigger: trigger,
        wrapInNavigator: true,
      );

      await setDraftTrigger(tester, trigger, 'DELETE');
      h.setId(1);
      h.dataVersion.value++;
      await tester.pump(const Duration(milliseconds: 450));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      expect(
        await tester.runAsync(() => h.dao.read(scope)),
        contains('"id":2'),
      );

      await tester.tap(find.byTooltip('Back'));
      await pumpUntilFound(tester, find.text('Could not update draft.'));
      expect(find.text('Local draft could not be removed'), findsOneWidget);
      expect(find.text('Body'), findsOneWidget);

      await dropDraftTrigger(tester, trigger);
      await tester.tap(find.byTooltip('Back'));
      await pumpUntilFound(tester, find.text('OPEN EDITOR'));
      expect(await tester.runAsync(() => h.dao.read(scope)), isNull);
    },
  );

  testWidgets(
    'EditorWorkspace does not silently delete draft on pause after aborted Discard',
    (tester) async {
      const scope = 'test:aborted-discard-delete';
      const trigger = 'fail_draft_delete_discard';
      final h = await startDraftTriggerTest(
        tester,
        scope: scope,
        trigger: trigger,
        resetLifecycle: true,
      );

      await setDraftTrigger(tester, trigger, 'DELETE');
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('DISCARD'));
      await pumpUntilFound(tester, find.text('Could not update draft.'));

      await dropDraftTrigger(tester, trigger);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      expect(
        await tester.runAsync(() => h.dao.read(scope)),
        contains('"id":2'),
      );
    },
  );

  testWidgets(
    'EditorWorkspace keeps stable saved-template fingerprint when startsDirty is true and detects stale favorite on reopen',
    (tester) async {
      final dao = EditorDraftDao();
      const scope = 'workout:upgrade-fingerprint';
      final dataVersion = ValueNotifier<int>(0);
      addTearDown(dataVersion.dispose);

      // Session 1: Basic -> Advanced upgrade with staged metadata and unsaved rows
      await tester.pumpWidget(
        MaterialApp(
          home: buildWorkspace(
            key: const ValueKey('upgrade-1'),
            scope: scope,
            revision: '1',
            startsDirty: true,
            baselineMetadata: const {
              'name': 'Push Day',
              'isFavorite': false,
              'editorType': 'basic',
            },
            metadata: const {
              'name': 'Push Day',
              'isFavorite': false,
              'editorType': 'advanced',
            },
            dataVersion: dataVersion,
            buildBaselineItems: () => const [
              {'id': 1, 'reps': 8},
            ],
            buildItems: () => const [
              {'id': 1, 'reps': 10},
            ],
          ),
        ),
      );
      await pumpUntilFound(tester, find.text('Body'));
      await tester.pump(const Duration(milliseconds: 450));
      final savedRaw = await waitForDraft(
        tester,
        dao,
        scope,
        '"editorType":"advanced"',
      );
      expect(savedRaw, isNotNull);
      final savedBase =
          (jsonDecode(savedRaw!) as Map<String, dynamic>)['base'] as String;
      expect(savedBase, isNotEmpty);

      // Session 2: Reopen with identical saved baseline -> matches and offers Resume
      await tester.pumpWidget(
        MaterialApp(
          home: buildWorkspace(
            key: const ValueKey('upgrade-2'),
            scope: scope,
            revision: '1',
            startsDirty: true,
            baselineMetadata: const {
              'name': 'Push Day',
              'isFavorite': false,
              'editorType': 'basic',
            },
            dataVersion: dataVersion,
            buildItems: () => const [
              {'id': 1, 'reps': 8},
            ],
          ),
        ),
      );
      await pumpUntilFound(
        tester,
        find.text('Resume unfinished changes?'),
        settle: false,
      );
      expect(find.text('Resume unfinished changes?'), findsOneWidget);
      expect(find.text('Saved version changed'), findsNothing);

      // Session 3: Saved workout favorite changed externally -> must warn instead of Resume
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.pumpWidget(
        MaterialApp(
          home: buildWorkspace(
            key: const ValueKey('upgrade-3'),
            scope: scope,
            revision: '1',
            startsDirty: true,
            baselineMetadata: const {
              'name': 'Push Day',
              'isFavorite': true,
              'editorType': 'basic',
            },
            dataVersion: dataVersion,
            buildItems: () => const [
              {'id': 1, 'reps': 8},
            ],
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
    'EditorDraftSession catches buildPayload exceptions and marks write failure',
    (tester) async {
      late EditorDraftSession session;
      final errors = <FlutterErrorDetails>[];
      final originalOnError = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = originalOnError);

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              session = EditorDraftSession(
                scope: 'test:throwing-builder',
                context: context,
              );
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      session.scheduleLazy(() => throw StateError('boom'));
      final ok = await tester.runAsync(session.flushPending);
      final hasFailure = session.hasWriteFailure;
      await tester.runAsync(session.dispose);
      FlutterError.onError = originalOnError;

      expect(ok, isFalse);
      expect(hasFailure, isTrue);
      expect(errors, isNotEmpty);
    },
  );

  testWidgets(
    'EditorWorkspace on !canPop route resets baseline metadata on save',
    (tester) async {
      final dataVersion = ValueNotifier<int>(0);
      addTearDown(dataVersion.dispose);
      var name = 'Edited';
      var saveCalls = 0;

      final metadataNotifier = ValueNotifier<Map<String, Object?>>({
        'name': name,
      });
      addTearDown(metadataNotifier.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: ValueListenableBuilder<Map<String, Object?>>(
            valueListenable: metadataNotifier,
            builder: (context, currentMeta, _) => EditorWorkspace(
              scope: 'test:root-save-baseline',
              title: 'Root Editor',
              header: const Text('Header'),
              dataVersion: dataVersion,
              metadata: currentMeta,
              baselineMetadata: const {'name': 'Original'},
              buildItems: () => const [
                {'id': 1},
              ],
              restore: (_) {},
              add: () {},
              addLabel: 'Add',
              saveMetadata: () async {
                saveCalls++;
                return true;
              },
              save: () async {
                saveCalls++;
                return true;
              },
              busy: false,
              sliver: const SliverToBoxAdapter(child: Text('Body')),
            ),
          ),
        ),
      );
      await pumpUntilFound(tester, find.text('SAVE'));
      await tester.tap(find.text('SAVE'));
      await tester.pump();
      for (int i = 0; i < 40; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump();
        if (find.textContaining('Unsaved changes').evaluate().isEmpty) break;
      }
      await tester.pumpAndSettle();
      expect(saveCalls, 1);
      expect(find.textContaining('Unsaved changes'), findsNothing);

      // Edit then revert to the newly saved metadata -> should not stay dirty.
      name = 'Temp';
      metadataNotifier.value = {'name': name};
      dataVersion.value++;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(find.textContaining('Unsaved changes'), findsOneWidget);

      name = 'Edited';
      metadataNotifier.value = {'name': name};
      dataVersion.value++;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(find.textContaining('Unsaved changes'), findsNothing);
    },
  );

  testWidgets(
    'EditorWorkspace resumes pre-photo draft whose base hash omitted picture',
    (tester) async {
      final dao = EditorDraftDao();
      const scope = 'workout:legacy-photo-test';
      final legacyBaselineSnapshot =
          '{"revision":"1","baseDetails":{"name":"Leg Day"},"details":null,"rows":[{"id":1}]}';
      int h1 = 0x811c9dc5;
      int h2 = 0x9e3779b9;
      for (int i = 0; i < legacyBaselineSnapshot.length; i++) {
        final c = legacyBaselineSnapshot.codeUnitAt(i);
        h1 = ((h1 ^ c) * 0x01000193) & 0xffffffff;
        h2 = ((h2 ^ (c + i)) * 0x85ebca6b) & 0xffffffff;
      }
      final legacyHash =
          'h1:${h1.toRadixString(16).padLeft(8, '0')}${h2.toRadixString(16).padLeft(8, '0')}';

      await tester.runAsync(
        () => dao.write(
          scope,
          jsonEncode({
            'base': legacyHash,
            'items': {
              'revision': '1',
              'details': {'name': 'Leg Day Draft'},
              'rows': [
                {'id': 1},
              ],
            },
          }),
        ),
      );

      Map<String, dynamic>? restoredDetails;
      await tester.pumpWidget(
        MaterialApp(
          home: buildWorkspace(
            scope: scope,
            revision: '1',
            metadata: const {
              'name': 'Leg Day',
              'picture': {'storage': 'files', 'uri': 'saved_leg.jpg'},
            },
            baselineMetadata: const {
              'name': 'Leg Day',
              'picture': {'storage': 'files', 'uri': 'saved_leg.jpg'},
            },
            restoreMetadata: (details) => restoredDetails = details,
          ),
        ),
      );

      for (int i = 0; i < 40; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump();
        if (find.text('Resume unfinished changes?').evaluate().isNotEmpty) {
          break;
        }
      }
      expect(find.text('Resume unfinished changes?'), findsOneWidget);
      expect(find.text('Saved version changed'), findsNothing);
      await tester.tap(find.text('RESUME'));
      await tester.pumpAndSettle();
      expect(restoredDetails?['name'], 'Leg Day Draft');
    },
  );

  testWidgets(
    'Unscheduled Advanced day starts empty (0/3) with Done disabled and clean Back',
    (tester) async {
      var week = WorkoutPlanWeekEditorData(
        startWeek: 1,
        endWeek: 1,
        days: const [],
      );

      await tester.pumpWidget(
        buildBlockApp(week, advanced: true, onChanged: (next) => week = next),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Day 1'));
      await tester.pumpAndSettle();

      expect(find.text(' Day 1'), findsOneWidget);
      expect(find.text('0/3'), findsOneWidget);
      expect(find.text('No workouts scheduled yet'), findsOneWidget);
      expect(find.text('Add Workout'), findsOneWidget);

      final doneButton = tester.widget<TextButton>(
        find.ancestor(of: find.text('DONE'), matching: find.byType(TextButton)),
      );
      expect(doneButton.onPressed, isNull);

      // Backing out without edits pops immediately with no discard dialog
      // and leaves Day 1 unscheduled.
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('DISCARD CHANGES?'), findsNothing);
      expect(find.text('Weekly Schedule'), findsOneWidget);
      expect(week.days, isEmpty);
    },
  );

  testWidgets('Canceling Add day on moving cycle leaves count unchanged', (
    tester,
  ) async {
    var week = WorkoutPlanWeekEditorData(
      startWeek: 1,
      endWeek: 1,
      days: [
        WorkoutPlanDayEditorData(day: 1, isRestDay: true, workouts: const []),
      ],
    );

    await tester.pumpWidget(
      buildBlockApp(
        week,
        advanced: true,
        moving: true,
        onChanged: (next) => week = next,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add day'));
    await tester.pumpAndSettle();
    expect(find.text(' Day 2'), findsOneWidget);
    expect(find.text('0/3'), findsOneWidget);
    expect(find.text('No workouts scheduled yet'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('DISCARD CHANGES?'), findsNothing);
    expect(find.text('Cycle Days'), findsOneWidget);
    expect(week.days.length, 1);
  });

  testWidgets(
    'Malformed >3 workout day flags error in PlanBlockOverview and disables Done',
    (tester) async {
      final week = WorkoutPlanWeekEditorData(
        startWeek: 1,
        endWeek: 1,
        days: [
          WorkoutPlanDayEditorData(
            day: 1,
            isRestDay: false,
            workouts: [
              WorkoutPlanWorkoutEditorData(workoutId: 1, workoutName: 'W1'),
              WorkoutPlanWorkoutEditorData(workoutId: 2, workoutName: 'W2'),
              WorkoutPlanWorkoutEditorData(workoutId: 3, workoutName: 'W3'),
              WorkoutPlanWorkoutEditorData(workoutId: 4, workoutName: 'W4'),
            ],
          ),
        ],
      );

      await tester.pumpWidget(buildBlockApp(week, advanced: true));
      await tester.pumpAndSettle();

      expect(find.text('A day can have at most 3 workouts'), findsOneWidget);
      await tester.tap(find.text('Day 1'));
      await tester.pumpAndSettle();
      expect(find.text('4/3'), findsOneWidget);
      final doneButton = tester.widget<TextButton>(
        find.ancestor(of: find.text('DONE'), matching: find.byType(TextButton)),
      );
      expect(doneButton.onPressed, isNull);
    },
  );

  test('WorkoutPlanDayEditorData.fromDraft normalizes malformed rest days', () {
    final normalized = WorkoutPlanDayEditorData.fromDraft({
      'id': 5,
      'day': 2,
      'isRestDay': true,
      'isOptional': true,
      'workouts': [
        {
          'id': 1,
          'workoutId': 42,
          'workoutName': 'Push',
          'isCardio': false,
          'isOptional': false,
          'timeOfDay': 'morning',
        },
      ],
    });

    expect(normalized.isRestDay, isTrue);
    expect(normalized.isOptional, isFalse);
    expect(normalized.workouts, isEmpty);
    expect(normalized.isValidForSubmit, isTrue);
  });

  test('WorkoutPlanWeekEditorData draft round-trip preserves order, timeOfDay, and optionality', () {
    final original = WorkoutPlanWeekEditorData(
      startWeek: 1,
      endWeek: 2,
      days: [
        WorkoutPlanDayEditorData(
          day: 1,
          isRestDay: false,
          isOptional: false,
          workouts: [
            WorkoutPlanWorkoutEditorData(
              workoutId: 10,
              workoutName: 'Evening Pull',
              timeOfDay: WorkoutTimeOfDay.evening,
              isOptional: true,
            ),
            WorkoutPlanWorkoutEditorData(
              workoutId: 20,
              workoutName: 'Morning Push',
              timeOfDay: WorkoutTimeOfDay.morning,
              isOptional: false,
            ),
          ],
        ),
      ],
    );

    final restored = WorkoutPlanWeekEditorData.fromDraft(original.toDraft());
    final workouts = restored.days.single.workouts;
    expect(workouts.map((w) => w.workoutId).toList(), [10, 20]);
    expect(workouts.map((w) => w.timeOfDay).toList(), [
      WorkoutTimeOfDay.evening,
      WorkoutTimeOfDay.morning,
    ]);
    expect(workouts.map((w) => w.isOptional).toList(), [true, false]);
  });
}
