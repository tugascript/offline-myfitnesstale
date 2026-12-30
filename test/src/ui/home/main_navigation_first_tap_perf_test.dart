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
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_repository.dart';
import 'package:myfitnesstale/src/data/repositories/macros/macro_tracking_repository.dart';
import 'package:myfitnesstale/src/data/repositories/profile/dtos/reminders_config_dto.dart';
import 'package:myfitnesstale/src/data/repositories/profile/dtos/system_dto.dart';
import 'package:myfitnesstale/src/data/repositories/profile/profile_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_day_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_week_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_workout_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_dto.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/data/utils/time_of_day_value.dart';
import 'package:myfitnesstale/src/data/utils/weekday_time_of_day_value.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/core/themes/theme_generator.dart';
import 'package:myfitnesstale/src/ui/home/view_models/backup_cubit.dart';
import 'package:myfitnesstale/src/ui/home/view_models/crash_logs_cubit.dart';
import 'package:myfitnesstale/src/ui/home/view_models/profile_cubit.dart';
import 'package:myfitnesstale/src/ui/home/widgets/profile/about_section.dart';
import 'package:myfitnesstale/src/ui/home/widgets/profile/app_settings_config.dart';
import 'package:myfitnesstale/src/ui/home/widgets/profile/backup_settings_config.dart';
import 'package:myfitnesstale/src/ui/home/widgets/profile/crash_logs_section.dart';
import 'package:myfitnesstale/src/ui/home/widgets/profile/data_export.dart';
import 'package:myfitnesstale/src/ui/home/widgets/profile/reminders_settings_config.dart';
import 'package:myfitnesstale/src/ui/home/widgets/profile/seed_packs_settings_config.dart';
import 'package:myfitnesstale/src/ui/home/widgets/profile/settings_config.dart';
import 'package:myfitnesstale/src/ui/macros/utils/tacker_scope.dart';
import 'package:myfitnesstale/src/ui/macros/view_models/macro_tracking_cubit.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/tracker/macro_tacker_scope_widget.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/tracker/macro_tracker_content.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/tracker/macro_tracker_day_widget.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/tracker/macro_tracker_week_widget.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/active/active_workout_plan_schedule_card.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/workout_plan_week_strip.dart';
import 'package:skeletonizer/skeletonizer.dart';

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

  group('First-tap tab responsiveness', () {
    testWidgets(
      'AppBottomNavBar pre-warms all active and inactive SVG entries and omits Skeleton.replace',
      (tester) async {
        svg.cache.clear();
        addTearDown(svg.cache.clear);

        final theme = ThemeGenerator.lightTheme;
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: const SizedBox.shrink(),
              bottomNavigationBar: AppBottomNavBar(
                barKey: const ValueKey('main-bottom-navigation'),
                items: _navItems,
                currentIndex: 0,
                onTap: (_) {},
              ),
            ),
          ),
        );

        expect(
          find.descendant(
            of: find.byType(AppBottomNavBar),
            matching: find.byType(Skeleton),
          ),
          findsNothing,
        );

        // Flush post-frame callback pre-warm.
        await tester.pump();

        final colors = theme.extension<AppColorsExtension>()!;
        expect(svg.cache.count, greaterThanOrEqualTo(_navItems.length * 2));

        final cachedKeys = <Object>{};
        for (final item in _navItems) {
          final inactiveLoader = ThemedSvgLoader(
            assetName: item.svgAssetPath,
            accentColor: colors.textSubtle,
            primaryStrokeColor: colors.textSubtle,
            subtleStrokeColor: colors.textSubtle.withValues(alpha: 0.65),
            surfaceFillColor: colors.surfaceVariant,
          );
          final activeLoader = ThemedSvgLoader(
            assetName: item.svgAssetPath,
            accentColor: colors.primaryEmphasis,
            primaryStrokeColor: colors.primaryEmphasis,
            subtleStrokeColor: colors.primaryEmphasis.withValues(alpha: 0.75),
            surfaceFillColor: colors.surfaceVariant,
          );
          final beforeCount = svg.cache.count;
          await tester.runAsync(() async {
            await inactiveLoader.loadBytes(null);
            await activeLoader.loadBytes(null);
          });
          expect(svg.cache.count, beforeCount);
          cachedKeys.add(inactiveLoader.cacheKey(null));
          cachedKeys.add(activeLoader.cacheKey(null));
        }
        expect(cachedKeys.length, _navItems.length * 2);
      },
    );

    testWidgets(
      'ActiveWorkoutPlanScheduleCard mounts only the selected week on frame 0 and neighbor weeks after post-frame',
      (tester) async {
        final workout = WorkoutDto(
          id: 1,
          name: 'Upper Body Blast',
          version: 1,
          muscleGroups: const {MuscleGroup.push},
          muscles: const TargetMuscles(primary: {Muscle.chest}, secondary: {}),
          difficulty: Difficulty.beginner,
          isFavorite: false,
          totalSets: 3,
          totalReps: 30,
          editorType: EditorType.basic,
          createdBy: CreatedBy.system,
        );
        final planWorkout = WorkoutPlanWorkoutDto(
          id: 1,
          planVersion: 1,
          position: 1,
          workoutId: workout.id,
          workout: workout,
        );
        final weekBlock = WorkoutPlanWeekDto(
          id: 1,
          planVersion: 1,
          startWeek: 1,
          endWeek: 4,
          totalDays: 1,
          totalWorkouts: 1,
          scheduleMode: WorkoutPlanWeekScheduleMode.automatic,
          phase: WorkoutPhase.endurance,
          days: [
            WorkoutPlanDayDto(
              id: 1,
              planVersion: 1,
              day: 1,
              totalWorkouts: 1,
              isRestDay: false,
              planWorkouts: [planWorkout],
            ),
          ],
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeGenerator.lightTheme,
            home: Scaffold(
              body: SingleChildScrollView(
                child: ActiveWorkoutPlanScheduleCard(
                  weeks: [weekBlock],
                  currentWeekNum: 2,
                  relativeDayIndex: 1,
                  workoutPlanRecord: WorkoutPlanRecordDto.empty().copyWith(
                    id: 1,
                  ),
                ),
              ),
            ),
          ),
        );

        // Frame 0: only Week 2 is mounted.
        expect(
          find.byType(WorkoutPlanWeekStrip, skipOffstage: false),
          findsOneWidget,
        );

        // Post-frame pump: Week 1, Week 2, and Week 3 are mounted.
        await tester.pump();
        expect(
          find.byType(WorkoutPlanWeekStrip, skipOffstage: false),
          findsNWidgets(3),
        );
      },
    );

    testWidgets(
      'MacroTackerScopeWidget does not eagerly build MacroTrackerWeekWidget on frame 0',
      (tester) async {
        final macroCubit = MacroTrackingCubit(
          macroTrackingRepository: MacroTrackingRepository.create(),
        );
        final controller = PageController();
        addTearDown(() async {
          controller.dispose();
          await macroCubit.close();
        });

        await tester.pumpWidget(
          BlocProvider<MacroTrackingCubit>.value(
            value: macroCubit,
            child: MaterialApp(
              theme: ThemeGenerator.lightTheme,
              home: Scaffold(
                body: MacroTackerScopeWidget(
                  selectedDate: DateTime(2026, 12, 30),
                  onSelectDate: (_) {},
                  pageController: controller,
                  onScopeChanged: (_) {},
                  onScrollSettled: () {},
                ),
              ),
            ),
          ),
        );

        expect(find.byType(MacroTrackerDayWidget), findsOneWidget);
        expect(
          find.byType(MacroTrackerWeekWidget, skipOffstage: false),
          findsNothing,
        );
      },
    );

    testWidgets(
      'AppDatePickerField and AppTimePickerField omit EditableText/TextFormField while supporting controller, validation, and tap',
      (tester) async {
        final dateController = TextEditingController(text: '2026-12-30');
        final timeController = TextEditingController(text: '08:00');
        final formKey = GlobalKey<FormState>();
        addTearDown(() {
          dateController.dispose();
          timeController.dispose();
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeGenerator.lightTheme,
            home: Scaffold(
              body: Form(
                key: formKey,
                child: Column(
                  children: [
                    AppDatePickerField(
                      labelText: 'Date',
                      displayValue: 'ignored',
                      controller: dateController,
                      initialDate: DateTime(2026, 12, 30),
                      firstDate: DateTime(2025, 1, 1),
                      lastDate: DateTime(2027, 12, 31),
                      onDateSelected: (_) {},
                      validator: (v) =>
                          (v == null || v.isEmpty) ? 'Date required' : null,
                    ),
                    AppTimePickerField(
                      labelText: 'Time',
                      displayValue: 'ignored',
                      controller: timeController,
                      initialTime: const TimeOfDay(hour: 8, minute: 0),
                      onTimeSelected: (_) {},
                      validator: (v) =>
                          (v == null || v.isEmpty) ? 'Time required' : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        expect(find.byType(InputDecorator), findsNWidgets(2));
        expect(find.byType(EditableText), findsNothing);
        expect(find.byType(TextFormField), findsNothing);
        expect(find.text('2026-12-30'), findsOneWidget);
        expect(find.text('08:00'), findsOneWidget);
        expect(formKey.currentState!.validate(), isTrue);

        // Updating controller text updates display and live validation.
        dateController.text = '';
        await tester.pump();
        expect(formKey.currentState!.validate(), isFalse);
        await tester.pump();
        expect(find.text('Date required'), findsOneWidget);

        // Tapping date picker opens the dialog.
        await tester.tap(find.byType(AppDatePickerField));
        await tester.pumpAndSettle();
        expect(find.byType(DatePickerDialog), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        // Tapping time picker opens the dialog.
        await tester.tap(find.byType(AppTimePickerField));
        await tester.pumpAndSettle();
        expect(find.byType(TimePickerDialog), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'MacroTrackerContent skips Skeletonizer wrapper when isLoading is false',
      (tester) async {
        final macroCubit = MacroTrackingCubit(
          macroTrackingRepository: MacroTrackingRepository.create(),
        );
        addTearDown(macroCubit.close);

        Widget buildContent({required bool isLoading}) =>
            BlocProvider<MacroTrackingCubit>.value(
              value: macroCubit,
              child: MaterialApp(
                theme: ThemeGenerator.lightTheme,
                home: Scaffold(
                  body: MacroTrackerContent(
                    scope: TrackerScope.day,
                    selectedDate: DateTime(2026, 12, 30),
                    firstDate: DateTime(2025, 12, 30),
                    lastDate: DateTime(2026, 12, 30),
                    isLoading: isLoading,
                    onScopeChanged: (_) {},
                    onLoadRange: () {},
                    onPrevious: () {},
                    onNext: () {},
                    onDatePicked: (_) {},
                    onGoToToday: () {},
                    onSelectDay: (_) {},
                  ),
                ),
              ),
            );

        await tester.pumpWidget(buildContent(isLoading: false));
        expect(find.byType(Skeletonizer), findsNothing);

        await tester.pumpWidget(buildContent(isLoading: true));
        expect(
          find.byWidgetPredicate((w) => w is Skeletonizer && w.enabled),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'SettingsConfig progressively mounts one section per frame across 4 frames',
      (tester) async {
        final profileCubit = ProfileCubit(
          profileRepository: ProfileRepository.create(),
        );
        final backupCubit = BackupCubit(
          backupRepository: BackupRepository.create(),
        );
        addTearDown(() async {
          await profileCubit.close();
          await backupCubit.close();
        });

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<ProfileCubit>.value(value: profileCubit),
              BlocProvider<BackupCubit>.value(value: backupCubit),
              BlocProvider<CrashLogsCubit>(create: (_) => CrashLogsCubit()),
            ],
            child: MaterialApp(
              theme: ThemeGenerator.lightTheme,
              home: Scaffold(
                body: SingleChildScrollView(
                  child: SettingsConfig(
                    profileId: 1,
                    system: const SystemDto(
                      id: 1,
                      units: Units.metric,
                      theme: ThemeType.light,
                      initialSetup: SetUpStatus.completed,
                      notificationsOn: false,
                    ),
                    remindersConfig: const RemindersConfigDto(
                      id: 1,
                      workoutsOn: false,
                      workoutsReminderTime: TimeOfDayValue(hour: 8, minute: 0),
                      weightRecordsOn: false,
                      weightRecordsReminderTime: WeekdayTimeOfDayValue(
                        dayOfWeek: DayOfWeek.monday,
                        timeOfDay: TimeOfDayValue(hour: 8, minute: 0),
                      ),
                      macroTrackingOn: false,
                      macroTrackingReminderTime: TimeOfDayValue(
                        hour: 12,
                        minute: 0,
                      ),
                    ),
                    isLoading: false,
                  ),
                ),
              ),
            ),
          ),
        );

        // Frame 0: AppSettingsConfig only.
        expect(find.byType(AppSettingsConfig), findsOneWidget);
        expect(find.byType(RemindersSettingsConfig), findsNothing);
        expect(find.byType(SeedPacksSettingsConfig), findsNothing);
        expect(find.byType(BackupSettingsConfig), findsNothing);
        expect(find.byType(DataExport), findsNothing);
        expect(find.byType(CrashLogsSection), findsNothing);
        expect(find.byType(AboutSection), findsNothing);

        // Frame 1: +RemindersSettingsConfig.
        await tester.pump();
        expect(find.byType(RemindersSettingsConfig), findsOneWidget);
        expect(find.byType(SeedPacksSettingsConfig), findsNothing);
        expect(find.byType(BackupSettingsConfig), findsNothing);
        expect(find.byType(DataExport), findsNothing);
        expect(find.byType(CrashLogsSection), findsNothing);
        expect(find.byType(AboutSection), findsNothing);

        // Frame 2: +SeedPacksSettingsConfig.
        await tester.pump();
        expect(find.byType(SeedPacksSettingsConfig), findsOneWidget);
        expect(find.byType(BackupSettingsConfig), findsNothing);
        expect(find.byType(DataExport), findsNothing);
        expect(find.byType(CrashLogsSection), findsNothing);
        expect(find.byType(AboutSection), findsNothing);

        // Frame 3: +BackupSettingsConfig.
        await tester.pump();
        expect(find.byType(BackupSettingsConfig), findsOneWidget);
        expect(find.byType(DataExport), findsNothing);
        expect(find.byType(CrashLogsSection), findsNothing);
        expect(find.byType(AboutSection), findsNothing);

        // Frame 4: +DataExport, CrashLogsSection, and AboutSection.
        await tester.pump();
        expect(find.byType(DataExport), findsOneWidget);
        expect(find.byType(CrashLogsSection), findsOneWidget);
        expect(find.byType(AboutSection), findsOneWidget);
      },
    );
  });
}
