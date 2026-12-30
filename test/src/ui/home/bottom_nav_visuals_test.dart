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
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/repositories/foods/dtos/food_dto.dart';
import 'package:myfitnesstale/src/data/repositories/profile/dtos/profile_dto.dart';
import 'package:myfitnesstale/src/data/repositories/profile/dtos/system_dto.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/dtos/recipe_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_day_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_day_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_week_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_week_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_workout_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_workout_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/utils/workout_plan_schedule_utils.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_dto.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/core/themes/theme_generator.dart';
import 'package:myfitnesstale/src/ui/foods/widgets/food_list_item_widget.dart';
import 'package:myfitnesstale/src/ui/home/widgets/active/active_plan_widget.dart';
import 'package:myfitnesstale/src/ui/home/widgets/active/empty_active_plan.dart';
import 'package:myfitnesstale/src/ui/home/widgets/active/empty_macro_goal.dart';
import 'package:myfitnesstale/src/ui/home/widgets/profile/profile_header.dart';
import 'package:myfitnesstale/src/ui/home/widgets/quick_actions_widget.dart';
import 'package:myfitnesstale/src/ui/recipes/widgets/recipe_list_item_widget.dart';
import 'package:myfitnesstale/src/ui/workout_plans/view_models/states/workout_plan_record_state.dart';
import 'package:myfitnesstale/src/ui/workout_plans/view_models/workout_plan_record_cubit.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/active/active_plan_progress_summary.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/workout_plan_card.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

class _FakeWorkoutPlanRecordCubit extends Cubit<WorkoutPlanRecordState>
    implements WorkoutPlanRecordCubit {
  _FakeWorkoutPlanRecordCubit(super.initialState, {this.onGetTodaysWorkout});

  final VoidCallback? onGetTodaysWorkout;

  @override
  Future<void> getTodaysWorkout() async {
    onGetTodaysWorkout?.call();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  const food = FoodDto(
    id: 1,
    name: 'Greek Yogurt Plain High Protein',
    category: FoodCategory.dairyAndEggs,
    caloriesBase: 100,
    proteinBase: 17,
    carbsBase: 6,
    fatBase: 0,
    servingSizeBaseGrams: 170,
    brand: 'Farm Co',
    isFavorite: false,
    createdBy: CreatedBy.user,
    portions: [],
  );
  const recipe = RecipeDto(
    id: 1,
    name: 'High Protein Chicken Rice Bowl',
    description: null,
    servingsYield: 2,
    servingCalories: 520,
    servingProtein: 45,
    servingCarbs: 55,
    servingFat: 12,
    isFavorite: false,
    createdBy: CreatedBy.user,
    items: [],
  );
  const plan = WorkoutPlanDto(
    id: 1,
    name: '4-Day Upper Lower Split',
    difficulty: Difficulty.intermediate,
    scheduleType: WorkoutPlanScheduleType.fixed,
    totalWeeks: 8,
    totalDays: 32,
    totalWorkouts: 32,
    isFavorite: false,
    createdBy: CreatedBy.user,
    currentVersion: 1,
  );
  final profile = ProfileDto(
    id: 1,
    name: '🏋️‍♂️ Alex Rivera',
    height: 183,
    gender: Gender.other,
    birthdate: DateTime(1995, 1, 1),
  );
  const system = SystemDto(
    id: 1,
    units: Units.imperial,
    theme: ThemeType.system,
    initialSetup: SetUpStatus.completed,
    notificationsOn: false,
  );

  for (final (name, theme) in [
    ('light', ThemeGenerator.lightTheme),
    ('dark', ThemeGenerator.darkTheme),
  ]) {
    testWidgets('bottom-nav & library visuals smoke ($name, 320px/200% text)', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              disableAnimations: false,
              textScaler: TextScaler.linear(2.0),
            ),
            child: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(8),
                child: Column(
                  children: [
                    const QuickActionsWidget(),
                    const EmptyActivePlan(),
                    const EmptyMacroGoal(),
                    ProfileHeader(
                      profile: profile,
                      system: system,
                      isEditing: false,
                      editOnPress: () {},
                    ),
                    FoodListItemWidget(food: food, onTap: () {}),
                    RecipeListItemWidget(recipe: recipe, onTap: () {}),
                    WorkoutPlanCard(plan: plan, onTap: () {}),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AppIllustration), findsNWidgets(9));
      expect(find.byIcon(Icons.snooze), findsNothing);
      expect(find.byType(CircleAvatar), findsNothing);
      expect(find.text('🏋️‍♂️R'), findsOneWidget);
      expect(find.byType(MacroRatioStrip), findsNWidgets(2));
      // Static list cards must not mount TweenAnimationBuilder.
      expect(
        find.byWidgetPredicate((w) => w is TweenAnimationBuilder),
        findsNothing,
      );
      for (final emoji in const ['📅', '☀️', '🏋️']) {
        expect(find.text(emoji), findsNothing);
      }

      // Verify ActivePlanProgressSummary uses AppSegmentedGauge safely.
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const MediaQuery(
            data: MediaQueryData(
              size: Size(320, 640),
              disableAnimations: true,
              textScaler: TextScaler.linear(2.0),
            ),
            child: Scaffold(
              body: SingleChildScrollView(
                child: ActivePlanProgressSummary(
                  planName: 'Very Long Upper Lower Strength Block',
                  completedWorkouts: 120,
                  totalWorkouts: 240,
                  progressPercentage: 50,
                  completedWeeks: 12,
                  totalWeeks: 24,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AppSegmentedGauge), findsOneWidget);
      expect(find.byType(AppLinearProgressBar), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'AppEmptyState.list defaults to empty_search.svg and respects icon/illustration overrides',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                AppEmptyState.list(entityName: 'items'),
                AppEmptyState.list(
                  message: 'Custom icon',
                  icon: Icons.filter_list,
                ),
                AppEmptyState.list(
                  message: 'Custom SVG',
                  illustration: const AppIllustration.compactEmptyState(
                    assetPath: 'assets/svgs/empty_states/empty_meals.svg',
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AppIllustration), findsNWidgets(2));
      expect(find.byIcon(Icons.filter_list), findsOneWidget);
      expect(find.byIcon(Icons.search_off), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  for (final (name, theme) in [
    ('light', ThemeGenerator.lightTheme),
    ('dark', ThemeGenerator.darkTheme),
  ]) {
    testWidgets(
      'ActivePlanWidget renders cadence grid + WorkoutVisualThumbnail inside AppCarousel ($name, real 320px/200%)',
      (tester) async {
        tester.view.physicalSize = const Size(320, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final now = DateTime.now();
        final activeWorkout = const WorkoutDto(
          id: 1,
          name: 'Upper Body Strength',
          muscleGroups: {MuscleGroup.push},
          muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
          difficulty: Difficulty.intermediate,
          version: 1,
          isFavorite: false,
          totalSets: 9,
          totalReps: 72,
          editorType: EditorType.basic,
          createdBy: CreatedBy.system,
        );
        final activePlan = plan.copyWith(
          weeks: Nullable([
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
                  day: 1,
                  isRestDay: false,
                  totalWorkouts: 1,
                  planWorkouts: [
                    WorkoutPlanWorkoutDto(
                      id: 1,
                      planVersion: 1,
                      position: 0,
                      workoutId: 1,
                      workout: activeWorkout,
                    ),
                  ],
                ),
                WorkoutPlanDayDto(
                  id: 2,
                  planVersion: 1,
                  day: 2,
                  isRestDay: false,
                  totalWorkouts: 1,
                  planWorkouts: [
                    WorkoutPlanWorkoutDto(
                      id: 2,
                      planVersion: 1,
                      position: 0,
                      workoutId: 1,
                      workout: activeWorkout,
                    ),
                  ],
                ),
              ],
            ),
          ]),
        );
        final record = WorkoutPlanRecordDto(
          id: 1,
          workoutPlanId: 1,
          workoutPlanVersion: 1,
          currentWeek: 1,
          currentDay: 1,
          currentWorkoutPosition: 0,
          startedAt: now,
          status: ProgressStatus.inProgress,
          weeks: [
            WorkoutPlanWeekRecordDto(
              id: 1,
              workoutPlanRecordId: 1,
              workoutPlanWeekId: 1,
              week: 1,
              status: ProgressStatus.inProgress,
              days: [
                WorkoutPlanDayRecordDto(
                  id: 1,
                  workoutPlanRecordId: 1,
                  workoutPlanWeekRecordId: 1,
                  workoutPlanDayId: 1,
                  week: 1,
                  day: 1,
                  currentWorkoutPosition: 0,
                  status: ProgressStatus.completed,
                  completedAt: now,
                  workouts: [
                    WorkoutPlanWorkoutRecordDto(
                      id: 1,
                      workoutPlanRecordId: 1,
                      workoutPlanWeekRecordId: 1,
                      workoutPlanDayRecordId: 1,
                      workoutPlanWorkoutId: 1,
                      workoutRecordId: 1,
                      position: 0,
                      startedAt: now,
                      status: ProgressStatus.completed,
                    ),
                  ],
                ),
              ],
            ),
          ],
        );

        final cubit = _FakeWorkoutPlanRecordCubit(
          WorkoutPlanRecordState.initial().copyWith(
            currentPlanRecord: CurrentWorkoutPlanRecordState(
              currentPlanRecord: record,
              workoutPlan: activePlan,
              todaysWorkouts: [activeWorkout],
              currentWeek: 1,
              currentDay: 1,
              workoutIndex: 0,
              completedWorkouts: 1,
              totalWorkouts: 2,
            ),
          ),
        );
        addTearDown(cubit.close);

        await tester.pumpWidget(
          BlocProvider<WorkoutPlanRecordCubit>.value(
            value: cubit,
            child: MaterialApp(
              theme: theme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(2.0)),
                child: child!,
              ),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: AppCarousel(
                    labels: const ['Workout', 'Macros'],
                    children: const [
                      ActivePlanWidget(showTitle: false),
                      EmptyMacroGoal(showTitle: false),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Week 1'), findsOneWidget);
        expect(find.byType(AppCadenceGrid), findsOneWidget);
        expect(find.byType(WorkoutVisualThumbnail), findsOneWidget);
        expect(find.text('Next Workout'), findsOneWidget);
        expect(
          find.bySemanticsLabel('Week 1 Day 2, up next, scheduled'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'ActivePlanWidget keeps grid, label, and workout synced across day rollover and resume',
    (tester) async {
      final startedAt = DateTime(2026, 1, 1, 9, 0);
      var now = startedAt.add(const Duration(hours: 23, minutes: 59));
      const d1Workout = WorkoutDto(
        id: 1,
        name: 'Day One Push',
        muscleGroups: {MuscleGroup.push},
        muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
        difficulty: Difficulty.beginner,
        version: 1,
        isFavorite: false,
        totalSets: 9,
        totalReps: 72,
        editorType: EditorType.basic,
        createdBy: CreatedBy.user,
      );
      const d2Workout = WorkoutDto(
        id: 2,
        name: 'Day Two Pull',
        muscleGroups: {MuscleGroup.pull},
        muscles: TargetMuscles(primary: {Muscle.lats}, secondary: {}),
        difficulty: Difficulty.beginner,
        version: 1,
        isFavorite: false,
        totalSets: 9,
        totalReps: 72,
        editorType: EditorType.basic,
        createdBy: CreatedBy.user,
      );
      const rolloverPlan = WorkoutPlanDto(
        id: 10,
        name: 'Rollover Plan',
        difficulty: Difficulty.beginner,
        scheduleType: WorkoutPlanScheduleType.fixed,
        totalWeeks: 1,
        totalDays: 2,
        totalWorkouts: 2,
        currentVersion: 1,
        isFavorite: false,
        createdBy: CreatedBy.user,
        weeks: [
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
                day: 1,
                isRestDay: false,
                totalWorkouts: 1,
                planWorkouts: [
                  WorkoutPlanWorkoutDto(
                    id: 1,
                    planVersion: 1,
                    position: 0,
                    workoutId: 1,
                    workout: d1Workout,
                  ),
                ],
              ),
              WorkoutPlanDayDto(
                id: 2,
                planVersion: 1,
                day: 2,
                isRestDay: false,
                totalWorkouts: 1,
                planWorkouts: [
                  WorkoutPlanWorkoutDto(
                    id: 2,
                    planVersion: 1,
                    position: 0,
                    workoutId: 2,
                    workout: d2Workout,
                  ),
                ],
              ),
            ],
          ),
        ],
      );
      final record = WorkoutPlanRecordDto(
        id: 1,
        workoutPlanId: 10,
        workoutPlanVersion: 1,
        currentWeek: 1,
        currentDay: 1,
        currentWorkoutPosition: 0,
        startedAt: startedAt,
        status: ProgressStatus.inProgress,
        weeks: const [],
      );

      late _FakeWorkoutPlanRecordCubit cubit;
      cubit = _FakeWorkoutPlanRecordCubit(
        WorkoutPlanRecordState.initial().copyWith(
          currentPlanRecord: CurrentWorkoutPlanRecordState(
            currentPlanRecord: record,
            workoutPlan: rolloverPlan,
            todaysWorkouts: const [d1Workout],
            currentWeek: 1,
            currentDay: 1,
            workoutIndex: 0,
            completedWorkouts: 0,
            totalWorkouts: 2,
            snapshotAt: now,
            selectedWorkoutWeek: 1,
            selectedWorkoutDay: 1,
          ),
        ),
        onGetTodaysWorkout: () {
          final pos = WorkoutPlanScheduleUtils.calendarPosition(
            startedAt,
            now: now,
          );
          final isOverrun = pos.week > rolloverPlan.totalWeeks;
          final nextWorkouts = isOverrun
              ? const <WorkoutDto>[]
              : [pos.day == 1 ? d1Workout : d2Workout];
          cubit.emit(
            cubit.state.copyWith(
              currentPlanRecord: cubit.state.currentPlanRecord.copyWith(
                todaysWorkouts: nextWorkouts,
                snapshotAt: Nullable(now),
                selectedWorkoutWeek: Nullable(isOverrun ? null : pos.week),
                selectedWorkoutDay: Nullable(isOverrun ? null : pos.day),
              ),
            ),
          );
        },
      );
      addTearDown(cubit.close);

      await tester.pumpWidget(
        BlocProvider<WorkoutPlanRecordCubit>.value(
          value: cubit,
          child: MaterialApp(
            theme: ThemeGenerator.lightTheme,
            home: Scaffold(
              body: SingleChildScrollView(
                child: ActivePlanWidget(showTitle: false, clock: () => now),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text("Today's Workout"), findsOneWidget);
      expect(find.text('Day One Push'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Week 1 Day 1, today, scheduled'),
        findsOneWidget,
      );

      // Cross 24h boundary and resume app.
      now = startedAt.add(const Duration(hours: 24, minutes: 1));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(find.text("Today's Workout"), findsOneWidget);
      expect(find.text('Day Two Pull'), findsOneWidget);
      expect(find.text('Day One Push'), findsNothing);
      expect(
        find.bySemanticsLabel('Week 1 Day 2, today, scheduled'),
        findsOneWidget,
      );

      // Cross plan overrun boundary and resume app.
      now = startedAt.add(const Duration(days: 10));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(find.text('Day Two Pull'), findsNothing);
      expect(find.text("Today's Workout"), findsNothing);
      expect(find.text('Next Workout'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ActivePlanWidget schedules foreground rollover after delayed load, plan switch, and clears timer on null',
    (tester) async {
      final startedAt = DateTime(2026, 1, 1, 9, 0);
      var now = startedAt.add(const Duration(hours: 23, minutes: 59));
      const d1Workout = WorkoutDto(
        id: 1,
        name: 'Delayed D1 Push',
        muscleGroups: {MuscleGroup.push},
        muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
        difficulty: Difficulty.beginner,
        version: 1,
        isFavorite: false,
        totalSets: 9,
        totalReps: 72,
        editorType: EditorType.basic,
        createdBy: CreatedBy.user,
      );
      const d2Workout = WorkoutDto(
        id: 2,
        name: 'Delayed D2 Pull',
        muscleGroups: {MuscleGroup.pull},
        muscles: TargetMuscles(primary: {Muscle.lats}, secondary: {}),
        difficulty: Difficulty.beginner,
        version: 1,
        isFavorite: false,
        totalSets: 9,
        totalReps: 72,
        editorType: EditorType.basic,
        createdBy: CreatedBy.user,
      );
      const planA = WorkoutPlanDto(
        id: 20,
        name: 'Delayed Plan A',
        difficulty: Difficulty.beginner,
        scheduleType: WorkoutPlanScheduleType.fixed,
        totalWeeks: 1,
        totalDays: 2,
        totalWorkouts: 2,
        currentVersion: 1,
        isFavorite: false,
        createdBy: CreatedBy.user,
        weeks: [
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
                day: 1,
                isRestDay: false,
                totalWorkouts: 1,
                planWorkouts: [
                  WorkoutPlanWorkoutDto(
                    id: 1,
                    planVersion: 1,
                    position: 0,
                    workoutId: 1,
                    workout: d1Workout,
                  ),
                ],
              ),
              WorkoutPlanDayDto(
                id: 2,
                planVersion: 1,
                day: 2,
                isRestDay: false,
                totalWorkouts: 1,
                planWorkouts: [
                  WorkoutPlanWorkoutDto(
                    id: 2,
                    planVersion: 1,
                    position: 0,
                    workoutId: 2,
                    workout: d2Workout,
                  ),
                ],
              ),
            ],
          ),
        ],
      );
      final recordA = WorkoutPlanRecordDto(
        id: 1,
        workoutPlanId: 20,
        workoutPlanVersion: 1,
        currentWeek: 1,
        currentDay: 1,
        currentWorkoutPosition: 0,
        startedAt: startedAt,
        status: ProgressStatus.inProgress,
        weeks: const [],
      );

      final cubit = WorkoutPlanRecordCubit(
        workoutPlanRecordRepository: WorkoutPlanRecordRepository.create(),
        workoutPlanRepository: WorkoutPlanRepository.create(),
        clock: () => now,
      );
      addTearDown(cubit.close);

      // 1. Mount with empty Cubit state (like Home during initial load).
      await tester.pumpWidget(
        BlocProvider<WorkoutPlanRecordCubit>.value(
          value: cubit,
          child: MaterialApp(
            theme: ThemeGenerator.lightTheme,
            home: Scaffold(
              body: SingleChildScrollView(
                child: ActivePlanWidget(showTitle: false, clock: () => now),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(EmptyActivePlan), findsOneWidget);

      // 2. Emit loaded D1 state after mount.
      cubit.emit(
        cubit.state.copyWith(
          hasLoadedActivePlan: true,
          currentPlanRecord: CurrentWorkoutPlanRecordState(
            currentPlanRecord: recordA,
            workoutPlan: planA,
            todaysWorkouts: const [d1Workout],
            currentWeek: 1,
            currentDay: 1,
            workoutIndex: 0,
            completedWorkouts: 0,
            totalWorkouts: 2,
            snapshotAt: now,
            selectedWorkoutWeek: 1,
            selectedWorkoutDay: 1,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text("Today's Workout"), findsOneWidget);
      expect(find.text('Delayed D1 Push'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Week 1 Day 1, today, scheduled'),
        findsOneWidget,
      );

      // 3. Advance clock 2 minutes in the foreground (no resume event).
      now = now.add(const Duration(minutes: 2));
      await tester.pump(const Duration(minutes: 2));
      await tester.pumpAndSettle();
      expect(find.text("Today's Workout"), findsOneWidget);
      expect(find.text('Delayed D2 Pull'), findsOneWidget);
      expect(find.text('Delayed D1 Push'), findsNothing);
      expect(
        find.bySemanticsLabel('Week 1 Day 2, today, scheduled'),
        findsOneWidget,
      );

      // 4. Switch to a new plan with a different boundary time (1 minute away).
      final startedAtB = now.subtract(const Duration(hours: 23, minutes: 59));
      final recordB = recordA.copyWith(id: 2, startedAt: startedAtB);
      cubit.emit(
        cubit.state.copyWith(
          currentPlanRecord: cubit.state.currentPlanRecord.copyWith(
            currentPlanRecord: Nullable(recordB),
            todaysWorkouts: const [d1Workout],
            snapshotAt: Nullable(now),
            selectedWorkoutWeek: const Nullable(1),
            selectedWorkoutDay: const Nullable(1),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Delayed D1 Push'), findsOneWidget);

      now = now.add(const Duration(minutes: 2));
      await tester.pump(const Duration(minutes: 2));
      await tester.pumpAndSettle();
      expect(find.text('Delayed D2 Pull'), findsOneWidget);

      // 5. Clear the active record -> shows empty state and cancels timer cleanly.
      cubit.emit(
        cubit.state.copyWith(
          currentPlanRecord: CurrentWorkoutPlanRecordState.initial(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(EmptyActivePlan), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
