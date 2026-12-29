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
import 'package:myfitnesstale/src/data/repositories/workouts/workout_record_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/core/themes/theme_generator.dart';
import 'package:myfitnesstale/src/ui/core/view_models/states/common_state.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/cardio_goal/empty_active_cardio_goal_card.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/progress/empty_exercise_progress_record.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/records/empty_exercise_record.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/strength_goal/empty_active_strength_goal_card.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/goals/empty_active_macro_goal.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/goals/macro_goal_history.dart';
import 'package:myfitnesstale/src/ui/weight/widgets/goal/active/empty_weight_goal.dart';
import 'package:myfitnesstale/src/ui/weight/widgets/records/empty_weight_record.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/history/empty_workout_plan_record.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/states/workout_record_state.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/workout_record_cubit.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/history/empty_workout_record.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/history/workout_record_history.dart';

class _FakeWorkoutRecordCubit extends WorkoutRecordCubit {
  int getWorkoutRecordsCalls = 0;

  _FakeWorkoutRecordCubit(WorkoutRecordState initialState)
    : super(workoutRecordRepository: WorkoutRecordRepository.create()) {
    emit(initialState);
  }

  @override
  Future<void> getWorkoutRecords({
    int? workoutId,
    (DateTime, DateTime)? dateRange,
    bool? skipSkipped,
    int? limit,
    int? offset,
  }) async {
    getWorkoutRecordsCalls++;
  }
}

const List<AppBottomNavItem> _navItems = [
  AppBottomNavItem.svg(
    label: 'Home',
    svgAssetPath: 'assets/svgs/navigation/nav_home.svg',
  ),
  AppBottomNavItem.svg(
    label: 'Plan',
    svgAssetPath: 'assets/svgs/navigation/nav_plan.svg',
  ),
  AppBottomNavItem.svg(
    label: 'Macros',
    svgAssetPath: 'assets/svgs/navigation/nav_macros.svg',
  ),
  AppBottomNavItem.svg(
    label: 'Profile',
    svgAssetPath: 'assets/svgs/navigation/nav_profile.svg',
  ),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  group('AppBottomNavBar', () {
    testWidgets(
      'forwards barKey to inner BottomNavigationBar and handles taps',
      (tester) async {
        const barKey = ValueKey('main-bottom-navigation');
        var selected = 0;

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeGenerator.lightTheme,
            home: StatefulBuilder(
              builder: (context, setState) => Scaffold(
                body: const SizedBox.shrink(),
                bottomNavigationBar: AppBottomNavBar(
                  barKey: barKey,
                  items: _navItems,
                  currentIndex: selected,
                  onTap: (index) => setState(() => selected = index),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final innerBar = tester.widget<BottomNavigationBar>(find.byKey(barKey));
        expect(innerBar.currentIndex, 0);
        expect(innerBar.type, BottomNavigationBarType.fixed);

        // Indicator CustomPaint is isolated in a RepaintBoundary above BottomNavigationBar.
        final indicatorPaint = find.descendant(
          of: find.byType(AppBottomNavBar),
          matching: find.byType(CustomPaint),
        );
        expect(
          find.ancestor(
            of: indicatorPaint.first,
            matching: find.byType(RepaintBoundary),
          ),
          findsWidgets,
        );
        final indicatorRect = tester.getRect(indicatorPaint.first);
        final barRect = tester.getRect(find.byKey(barKey));
        expect(indicatorRect.bottom, lessThanOrEqualTo(barRect.top + 0.01));

        await tester.tap(find.text('Macros'));
        await tester.pumpAndSettle();

        expect(selected, 2);
        expect(
          tester.widget<BottomNavigationBar>(find.byKey(barKey)).currentIndex,
          2,
        );
      },
    );

    testWidgets('renders cleanly in RTL and clamps out-of-range index', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.darkTheme,
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: const SizedBox.shrink(),
              bottomNavigationBar: AppBottomNavBar(
                barKey: const ValueKey('rtl-nav'),
                items: _navItems,
                currentIndex: 99,
                onTap: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final innerBar = tester.widget<BottomNavigationBar>(
        find.byKey(const ValueKey('rtl-nav')),
      );
      expect(innerBar.currentIndex, _navItems.length - 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('returns SizedBox.shrink when items has fewer than 2 entries', (
      tester,
    ) async {
      for (final items in [
        const <AppBottomNavItem>[],
        [_navItems.first],
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeGenerator.lightTheme,
            home: Scaffold(
              body: AppBottomNavBar(
                items: items,
                currentIndex: 0,
                onTap: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(BottomNavigationBar), findsNothing);
      }
    });

    testWidgets(
      'bypasses TweenAnimationBuilder when disableAnimations is true',
      (tester) async {
        Widget buildApp({required bool disableAnimations, required int index}) {
          return MaterialApp(
            theme: ThemeGenerator.lightTheme,
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: disableAnimations),
              child: Scaffold(
                body: const SizedBox.shrink(),
                bottomNavigationBar: AppBottomNavBar(
                  items: _navItems,
                  currentIndex: index,
                  onTap: (_) {},
                ),
              ),
            ),
          );
        }

        await tester.pumpWidget(buildApp(disableAnimations: true, index: 1));
        expect(
          find.descendant(
            of: find.byType(AppBottomNavBar),
            matching: find.byType(TweenAnimationBuilder<double>),
          ),
          findsNothing,
        );

        // Start an animation, then flip disableAnimations to true mid-flight.
        await tester.pumpWidget(buildApp(disableAnimations: false, index: 0));
        await tester.pump();
        await tester.pumpWidget(buildApp(disableAnimations: false, index: 3));
        await tester.pump(const Duration(milliseconds: 50));
        expect(
          find.descendant(
            of: find.byType(AppBottomNavBar),
            matching: find.byType(TweenAnimationBuilder<double>),
          ),
          findsOneWidget,
        );

        await tester.pumpWidget(buildApp(disableAnimations: true, index: 3));
        await tester.pump();
        expect(
          find.descendant(
            of: find.byType(AppBottomNavBar),
            matching: find.byType(TweenAnimationBuilder<double>),
          ),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );

    for (final (name, theme) in [
      ('light', ThemeGenerator.lightTheme),
      ('dark', ThemeGenerator.darkTheme),
    ]) {
      testWidgets('no overflow at 320px / 200% text scale ($name)', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(2.0),
              ),
              child: Scaffold(
                body: const SizedBox.shrink(),
                bottomNavigationBar: AppBottomNavBar(
                  items: _navItems,
                  currentIndex: 1,
                  onTap: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      });
    }
  });

  group('Centered Empty History & Primary Empty Cards', () {
    for (final (name, theme) in [
      ('light', ThemeGenerator.lightTheme),
      ('dark', ThemeGenerator.darkTheme),
    ]) {
      testWidgets(
        'MacroGoalHistory(fillRemaining: true) centers empty state with zero spurious scroll ($name)',
        (tester) async {
          final controller = ScrollController();
          addTearDown(controller.dispose);

          tester.view.physicalSize = const Size(390, 844);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Scaffold(
                body: CustomScrollView(
                  controller: controller,
                  slivers: const [
                    SliverToBoxAdapter(child: SizedBox(height: 200)),
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: 10),
                      sliver: MacroGoalHistory(
                        goals: [],
                        hasLoaded: true,
                        fillRemaining: true,
                        bottomClearance: 96,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(controller.position.maxScrollExtent, 0.0);

          final emptyRect = tester.getRect(find.byType(AppEmptyState));
          final headerRect = tester.getRect(find.text('Macro Goals History'));
          expect(emptyRect.center.dx, closeTo(195.0, 2.0));
          expect(emptyRect.top, greaterThan(headerRect.bottom));
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'all primary empty cards render AppIllustration at 320px / 200% text scale ($name)',
        (tester) async {
          tester.view.physicalSize = const Size(320, 800);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          const cards = [
            EmptyWeightGoal(),
            EmptyWeightRecord(),
            EmptyExerciseProgressRecord(isLoading: false),
            EmptyExerciseRecord(
              exerciseName: 'Bench Press',
              units: Units.metric,
              exerciseId: 1,
            ),
            EmptyActiveStrengthGoalCard(isLoading: false),
            EmptyActiveCardioGoalCard(isLoading: false),
            EmptyActiveMacroGoal(),
            EmptyWorkoutRecord(
              isLoading: false,
              workoutId: 1,
              workoutVersion: 1,
            ),
            EmptyWorkoutPlanRecord(isLoading: false, workoutPlanId: 1),
          ];

          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: MediaQuery(
                data: const MediaQueryData(
                  size: Size(320, 800),
                  textScaler: TextScaler.linear(2.0),
                ),
                child: Scaffold(
                  body: SingleChildScrollView(
                    padding: const EdgeInsets.all(8),
                    child: Column(children: cards),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byType(AppIllustration), findsNWidgets(cards.length));
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'WorkoutRecordHistory renders AppErrorState and invokes retry key',
      (tester) async {
        final cubit = _FakeWorkoutRecordCubit(
          WorkoutRecordState.initial().copyWith(
            isLoadingRecords: false,
            recordsError: const Nullable(
              ErrorState(
                type: 'test',
                description: 'Network-free DB read failed',
              ),
            ),
          ),
        );
        addTearDown(cubit.close);

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeGenerator.lightTheme,
            home: BlocProvider<WorkoutRecordCubit>.value(
              value: cubit,
              child: const Scaffold(
                body: CustomScrollView(
                  slivers: [WorkoutRecordHistory(units: Units.metric)],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AppErrorState), findsOneWidget);
        final callsBeforeRetry = cubit.getWorkoutRecordsCalls;
        await tester.tap(
          find.byKey(const ValueKey('workout-records-history-retry')),
        );
        await tester.pump();
        expect(cubit.getWorkoutRecordsCalls, callsBeforeRetry + 1);
      },
    );

    testWidgets(
      'WorkoutRecordHistory centers empty state with zero spurious scroll',
      (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);
        final cubit = _FakeWorkoutRecordCubit(
          WorkoutRecordState.initial().copyWith(isLoadingRecords: false),
        );
        addTearDown(cubit.close);

        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeGenerator.darkTheme,
            home: BlocProvider<WorkoutRecordCubit>.value(
              value: cubit,
              child: Scaffold(
                body: CustomScrollView(
                  controller: controller,
                  slivers: [
                    const SliverToBoxAdapter(child: SizedBox(height: 180)),
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      sliver: WorkoutRecordHistory(
                        units: Units.metric,
                        scrollController: controller,
                        bottomClearance: 96,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(controller.position.maxScrollExtent, 0.0);
        final emptyRect = tester.getRect(find.byType(AppEmptyState));
        expect(emptyRect.center.dx, closeTo(195.0, 2.0));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
