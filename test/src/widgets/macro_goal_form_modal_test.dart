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

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:myfitnesstale/src/ui/core/view_models/states/common_state.dart';
import 'package:myfitnesstale/src/ui/macros/view_models/macro_tracking_cubit.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/repositories/macros/dtos/macro_tracking_dto.dart';
import 'package:myfitnesstale/src/data/repositories/macros/inputs/week_macro_goal_input.dart';
import 'package:myfitnesstale/src/ui/core/sizes/data_display_sizes.dart';
import 'package:myfitnesstale/src/ui/core/sizes/screen_size.dart';
import 'package:myfitnesstale/src/ui/macros/utils/macro_goal_form_defaults.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/goals/macro_goal_form_modal.dart';
import 'package:myfitnesstale/src/data/repositories/macros/macro_tracking_repository.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

class _Macros extends MacroTrackingCubit {
  _Macros({
    this.nextStatus = MacroGoalSaveStatus.saved,
    this.nextRefreshResult = true,
    this.errorDescription,
    this.submitCompleter,
  }) : super(macroTrackingRepository: MacroTrackingRepository.create());

  WeekMacroGoalInput? submitted;
  int? updatedId;
  int createCalls = 0;
  int updateCalls = 0;
  int refreshCalls = 0;
  MacroGoalSaveStatus nextStatus;
  bool nextRefreshResult;
  String? errorDescription;
  Completer<MacroGoalSaveStatus>? submitCompleter;

  @override
  Future<MacroGoalSaveStatus> createMacroGoal(WeekMacroGoalInput input) async {
    createCalls++;
    submitted = input;
    final status = submitCompleter != null
        ? await submitCompleter!.future
        : nextStatus;
    if (status != MacroGoalSaveStatus.saved && errorDescription != null) {
      emit(
        state.copyWith(
          error: Nullable(
            ErrorState(type: 'storage', description: errorDescription!),
          ),
        ),
      );
    }
    return status;
  }

  @override
  Future<MacroGoalSaveStatus> updateMacroGoal(
    int id,
    WeekMacroGoalInput input,
  ) async {
    updateCalls++;
    submitted = input;
    updatedId = id;
    final status = submitCompleter != null
        ? await submitCompleter!.future
        : nextStatus;
    if (status != MacroGoalSaveStatus.saved && errorDescription != null) {
      emit(
        state.copyWith(
          error: Nullable(
            ErrorState(type: 'storage', description: errorDescription!),
          ),
        ),
      );
    }
    return status;
  }

  @override
  Future<bool> refreshMacroGoals() async {
    refreshCalls++;
    if (!nextRefreshResult && errorDescription != null) {
      emit(
        state.copyWith(
          error: Nullable(
            ErrorState(type: 'storage', description: errorDescription!),
          ),
        ),
      );
    }
    return nextRefreshResult;
  }
}

void main() {
  final sizes = DataDisplaySizes.getDataDisplaySizes(ScreenSize.xs);
  final checkbox = find.byKey(
    const ValueKey('macro-goal-calculate-calories-checkbox'),
  );
  Finder field(String name) => find.descendant(
    of: find.byKey(ValueKey('macro-goal-$name-input')),
    matching: find.byType(TextFormField),
  );
  String calories(WidgetTester tester) =>
      tester.widget<TextFormField>(field('calories')).controller!.text;

  Future<_Macros> open(
    WidgetTester tester, {
    MacroGoalDto? goal,
    MacroGoalFormDefaults? defaults,
    _Macros? cubit,
  }) async {
    tester.view.physicalSize = const Size(600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final macros = cubit ?? _Macros();
    addTearDown(macros.close);
    await tester.pumpWidget(
      BlocProvider<MacroTrackingCubit>.value(
        value: macros,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return TextButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => BlocProvider<MacroTrackingCubit>.value(
                      value: macros,
                      child: MacroGoalFormModal(
                        sizes: sizes,
                        existingGoal: goal,
                        defaults: defaults,
                      ),
                    ),
                  ),
                  child: const Text('Open'),
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    return macros;
  }

  testWidgets(
    'calculation defaults on, updates live, and saves calculated calories',
    (tester) async {
      final macros = await open(tester);
      final dialog = tester.widget<Dialog>(find.byType(Dialog));
      expect(
        dialog.backgroundColor,
        Theme.of(tester.element(find.byType(Dialog))).cardColor,
      );
      expect(tester.widget<CheckboxListTile>(checkbox).value, isTrue);
      expect(
        tester
            .widget<TextField>(
              find.descendant(
                of: field('calories'),
                matching: find.byType(TextField),
              ),
            )
            .readOnly,
        isTrue,
      );
      expect(calories(tester), '1985');
      await tester.enterText(field('protein'), '100');
      await tester.enterText(field('carbs'), '250');
      await tester.enterText(field('fat'), '50');
      await tester.pump();
      expect(calories(tester), '1850');
      await tester.tap(find.byKey(const ValueKey('macro-goal-submit-button')));
      await tester.pumpAndSettle();
      expect(macros.submitted?.targetCalories, 1850);
      expect(macros.submitted?.targetProtein, 100);
      expect(macros.submitted?.targetCarbs, 250);
      expect(macros.submitted?.targetFat, 50);
    },
  );

  testWidgets(
    'existing goals preserve manual calories and can toggle calculation',
    (tester) async {
      final macros = await open(
        tester,
        goal: const MacroGoalDto(
          id: 9,
          name: 'Existing goal',
          targetCalories: 2000,
          targetProtein: 100,
          targetCarbs: 100,
          targetFat: 50,
          isActive: true,
          phase: WeightGoalPhase.maintain,
        ),
      );
      expect(calories(tester), '2000');
      expect(macros.submitted, isNull);
      expect(
        tester
            .widget<TextField>(
              find.descendant(
                of: field('calories'),
                matching: find.byType(TextField),
              ),
            )
            .readOnly,
        isFalse,
      );
      await tester.enterText(field('calories'), '1800');
      await tester.enterText(field('protein'), '150');
      expect(calories(tester), '1800');
      await tester.tap(checkbox);
      await tester.pump();
      expect(calories(tester), '1450');
      await tester.tap(checkbox);
      await tester.pump();
      await tester.enterText(field('calories'), '1900');
      await tester.tap(find.byKey(const ValueKey('macro-goal-submit-button')));
      await tester.pumpAndSettle();
      expect(macros.updatedId, 9);
      expect(macros.submitted?.targetCalories, 1900);
    },
  );

  testWidgets('invalid macros cannot save a misleading calculated total', (
    tester,
  ) async {
    final macros = await open(tester);
    for (final value in ['', '-1', 'abc', '1.5']) {
      await tester.enterText(field('protein'), value);
      await tester.pump();
      expect(calories(tester), isEmpty);
      final submit = find.byKey(const ValueKey('macro-goal-submit-button'));
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pump();
      expect(macros.submitted, isNull);
    }
    await tester.ensureVisible(field('protein'));
    await tester.enterText(field('protein'), '0');
    await tester.pump();
    expect(calories(tester), '1385');
  });

  testWidgets(
    'switches to calorie cycling, validates 7-day coverage, and submits day groups',
    (tester) async {
      final macros = await open(tester);
      await tester.tap(find.byKey(const ValueKey('macro-goal-type-cycling')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('macro-goal-day-group-0')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('macro-goal-day-group-1')),
        findsOneWidget,
      );

      // Unselect Sunday (day 7) from group 1 -> missing day validation prevents submit
      final sundayChip = find.byKey(const ValueKey('macro-goal-group-1-day-7'));
      await tester.ensureVisible(sundayChip);
      await tester.tap(sundayChip);
      await tester.pump();

      final submit = find.byKey(const ValueKey('macro-goal-submit-button'));
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pump();
      expect(macros.submitted, isNull);
      expect(
        find.byKey(const ValueKey('macro-goal-days-error')),
        findsOneWidget,
      );

      // Re-select Sunday in group 1 and submit
      await tester.ensureVisible(sundayChip);
      await tester.tap(sundayChip);
      await tester.pump();

      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();

      expect(macros.submitted, isNotNull);
      expect(macros.submitted!.goalType, MacroGoalType.calorieCycling);
      expect(macros.submitted!.days.length, 2);
      expect(macros.submitted!.days[0].days.length, 5);
      expect(macros.submitted!.days[1].days.length, 2);
    },
  );

  testWidgets(
    'switching from flat to cycling seeds cycling groups with edited flat values',
    (tester) async {
      final macros = await open(tester);
      await tester.enterText(field('protein'), '222');
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('macro-goal-type-cycling')));
      await tester.pumpAndSettle();

      // Switch back to flat, edit protein again, and switch back to cycling
      await tester.tap(find.byKey(const ValueKey('macro-goal-type-flat')));
      await tester.pumpAndSettle();
      await tester.enterText(field('protein'), '240');
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('macro-goal-type-cycling')));
      await tester.pumpAndSettle();

      final submit = find.byKey(const ValueKey('macro-goal-submit-button'));
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();

      expect(macros.submitted, isNotNull);
      expect(macros.submitted!.goalType, MacroGoalType.calorieCycling);
      expect(macros.submitted!.days[0].targetProtein, 240);
      expect(macros.submitted!.days[1].targetProtein, 240);
    },
  );

  testWidgets(
    'editing existing flat and cycling goals preserves unexposed metadata (name, fiber, sodium)',
    (tester) async {
      // 1. Flat goal edit preserves fiber and sodium
      final flatMacros = await open(
        tester,
        goal: const MacroGoalDto(
          id: 11,
          name: 'Flat With Micros',
          targetCalories: 2000,
          targetProtein: 160,
          targetCarbs: 200,
          targetFat: 60,
          targetFiber: 35,
          targetSodium: 2300,
          targetWaterIntakeMl: 2500,
          goalType: MacroGoalType.flat,
          days: [
            DayMacroGoalDto(
              id: 1,
              weekMacroGoalId: 11,
              days: DayOfWeek.values,
              name: 'Flat With Micros',
              targetCalories: 2000,
              targetProtein: 160,
              targetCarbs: 200,
              targetFat: 60,
              targetFiber: 35,
              targetSodium: 2300,
              targetWaterIntakeMl: 2500,
            ),
          ],
          isActive: true,
          phase: WeightGoalPhase.cut,
        ),
      );
      final submitFlat = find.byKey(const ValueKey('macro-goal-submit-button'));
      await tester.ensureVisible(submitFlat);
      await tester.tap(submitFlat);
      await tester.pumpAndSettle();

      expect(flatMacros.updatedId, 11);
      expect(flatMacros.submitted?.targetFiber.value, 35);
      expect(flatMacros.submitted?.targetSodium.value, 2300);
      expect(flatMacros.submitted?.days.first.targetFiber.value, 35);
      expect(flatMacros.submitted?.days.first.targetSodium.value, 2300);

      // 2. Cycling goal edit preserves day group name, fiber, sodium, and phase
      final cyclingMacros = await open(
        tester,
        goal: const MacroGoalDto(
          id: 12,
          name: 'Cycling With Metadata',
          targetCalories: 2000,
          targetProtein: 160,
          targetCarbs: 193,
          targetFat: 63,
          targetFiber: 32,
          targetSodium: 2400,
          targetWaterIntakeMl: 2500,
          goalType: MacroGoalType.calorieCycling,
          days: [
            DayMacroGoalDto(
              id: 10,
              weekMacroGoalId: 12,
              days: [
                DayOfWeek.monday,
                DayOfWeek.tuesday,
                DayOfWeek.wednesday,
                DayOfWeek.thursday,
                DayOfWeek.friday,
              ],
              name: 'Training Days',
              targetCalories: 1800,
              targetProtein: 160,
              targetCarbs: 150,
              targetFat: 60,
              targetFiber: 30,
              targetSodium: 2200,
              phase: WeightGoalPhase.cut,
            ),
            DayMacroGoalDto(
              id: 11,
              weekMacroGoalId: 12,
              days: [DayOfWeek.saturday, DayOfWeek.sunday],
              name: 'Refeed Days',
              targetCalories: 2500,
              targetProtein: 160,
              targetCarbs: 300,
              targetFat: 70,
              targetFiber: 38,
              targetSodium: 2900,
              phase: WeightGoalPhase.cut,
            ),
          ],
          isActive: true,
          phase: WeightGoalPhase.cut,
        ),
      );

      final submitCycling = find.byKey(
        const ValueKey('macro-goal-submit-button'),
      );
      await tester.ensureVisible(submitCycling);
      await tester.tap(submitCycling);
      await tester.pumpAndSettle();

      expect(cyclingMacros.updatedId, 12);
      expect(cyclingMacros.submitted?.days[0].name, 'Training Days');
      expect(cyclingMacros.submitted?.days[0].targetCalories, 1800);
      expect(cyclingMacros.submitted?.days[0].targetFiber.value, 30);
      expect(cyclingMacros.submitted?.days[0].targetSodium.value, 2200);
      expect(cyclingMacros.submitted?.days[1].name, 'Refeed Days');
      expect(cyclingMacros.submitted?.days[1].targetCalories, 2500);
      expect(cyclingMacros.submitted?.days[1].targetFiber.value, 38);
      expect(cyclingMacros.submitted?.days[1].targetSodium.value, 2900);
      expect(cyclingMacros.submitted?.targetFiber.value, 32);
      expect(cyclingMacros.submitted?.targetSodium.value, 2400);
    },
  );

  testWidgets('manual cycling calories reject non-integer or negative values', (
    tester,
  ) async {
    final macros = await open(tester);
    await tester.tap(find.byKey(const ValueKey('macro-goal-type-cycling')));
    await tester.pumpAndSettle();

    final group0Checkbox = find.byKey(
      const ValueKey('macro-goal-group-0-calculate-calories-checkbox'),
    );
    await tester.ensureVisible(group0Checkbox);
    await tester.tap(group0Checkbox);
    await tester.pump();

    final group0Calories = find.descendant(
      of: find.byKey(const ValueKey('macro-goal-group-0-calories-input')),
      matching: find.byType(TextFormField),
    );
    final submit = find.byKey(const ValueKey('macro-goal-submit-button'));

    for (final invalid in ['1800.5', '-100', 'abc', '']) {
      await tester.ensureVisible(group0Calories);
      await tester.enterText(group0Calories, invalid);
      await tester.pump();

      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pump();
      expect(macros.submitted, isNull);
    }

    await tester.ensureVisible(group0Calories);
    await tester.enterText(group0Calories, '1850');
    await tester.pump();

    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(macros.submitted, isNotNull);
    expect(macros.submitted!.days[0].targetCalories, 1850);
  });

  testWidgets(
    'passing recommended2000Kcal defaults prefills exact 2000 kcal macros and note',
    (tester) async {
      final macros = await open(
        tester,
        defaults: MacroGoalFormDefaults.recommended2000Kcal,
      );

      expect(
        find.byKey(const ValueKey('macro-goal-recommended-note')),
        findsOneWidget,
      );
      expect(find.textContaining('2000 kcal'), findsOneWidget);
      expect(tester.widget<CheckboxListTile>(checkbox).value, isTrue);
      expect(calories(tester), '2000');
      expect(
        tester.widget<TextFormField>(field('protein')).controller!.text,
        '150',
      );
      expect(
        tester.widget<TextFormField>(field('carbs')).controller!.text,
        '215',
      );
      expect(tester.widget<TextFormField>(field('fat')).controller!.text, '60');
      expect(
        tester.widget<TextFormField>(field('water')).controller!.text,
        '2500',
      );

      final submit = find.byKey(const ValueKey('macro-goal-submit-button'));
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();

      expect(macros.submitted?.targetCalories, 2000);
      expect(macros.submitted?.targetProtein, 150);
      expect(macros.submitted?.targetCarbs, 215);
      expect(macros.submitted?.targetFat, 60);
      expect(macros.submitted?.targetWaterIntakeMl.value, 2500);
    },
  );

  testWidgets(
    'existingGoal takes precedence over passed defaults and hides recommended note',
    (tester) async {
      await open(
        tester,
        defaults: MacroGoalFormDefaults.recommended2000Kcal,
        goal: const MacroGoalDto(
          id: 42,
          name: 'Cut Plan',
          targetCalories: 1700,
          targetProtein: 140,
          targetCarbs: 150,
          targetFat: 60,
          isActive: true,
          phase: WeightGoalPhase.cut,
        ),
      );

      expect(
        find.byKey(const ValueKey('macro-goal-recommended-note')),
        findsNothing,
      );
      expect(calories(tester), '1700');
      expect(
        tester.widget<TextFormField>(field('protein')).controller!.text,
        '140',
      );
      expect(
        tester.widget<TextFormField>(field('carbs')).controller!.text,
        '150',
      );
    },
  );

  testWidgets('close button dismisses modal without submitting', (
    tester,
  ) async {
    final macros = await open(
      tester,
      defaults: MacroGoalFormDefaults.recommended2000Kcal,
    );

    expect(find.byType(MacroGoalFormModal), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('macro-goal-modal-close-btn')));
    await tester.pumpAndSettle();

    expect(find.byType(MacroGoalFormModal), findsNothing);
    expect(macros.submitted, isNull);
  });

  testWidgets(
    'create failure keeps modal open, preserves 2000 kcal defaults, and pops on retry success',
    (tester) async {
      final macros = await open(
        tester,
        defaults: MacroGoalFormDefaults.recommended2000Kcal,
        cubit: _Macros(
          nextStatus: MacroGoalSaveStatus.failed,
          errorDescription: 'Database write failed',
        ),
      );

      final submit = find.byKey(const ValueKey('macro-goal-submit-button'));
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();

      expect(find.byType(MacroGoalFormModal), findsOneWidget);
      expect(
        find.byKey(const ValueKey('macro-goal-submit-error')),
        findsOneWidget,
      );
      expect(find.text('Database write failed'), findsOneWidget);
      expect(calories(tester), '2000');
      expect(
        tester.widget<TextFormField>(field('protein')).controller!.text,
        '150',
      );
      expect(
        tester.widget<TextFormField>(field('carbs')).controller!.text,
        '215',
      );
      expect(tester.widget<TextFormField>(field('fat')).controller!.text, '60');
      expect(macros.createCalls, 1);

      macros.nextStatus = MacroGoalSaveStatus.saved;
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();

      expect(find.byType(MacroGoalFormModal), findsNothing);
      expect(macros.createCalls, 2);
    },
  );

  testWidgets(
    'update failure keeps modal open, preserves edited fields, and pops on retry success',
    (tester) async {
      final macros = await open(
        tester,
        goal: const MacroGoalDto(
          id: 77,
          name: 'Lean Bulk',
          targetCalories: 2400,
          targetProtein: 180,
          targetCarbs: 270,
          targetFat: 67,
          isActive: true,
          phase: WeightGoalPhase.bulk,
        ),
        cubit: _Macros(
          nextStatus: MacroGoalSaveStatus.failed,
          errorDescription: 'Update failed',
        ),
      );

      await tester.enterText(field('protein'), '190');
      await tester.pump();

      final submit = find.byKey(const ValueKey('macro-goal-submit-button'));
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();

      expect(find.byType(MacroGoalFormModal), findsOneWidget);
      expect(find.text('Update failed'), findsOneWidget);
      expect(
        tester.widget<TextFormField>(field('protein')).controller!.text,
        '190',
      );
      expect(macros.updatedId, 77);
      expect(macros.updateCalls, 1);

      macros.nextStatus = MacroGoalSaveStatus.saved;
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();

      expect(find.byType(MacroGoalFormModal), findsNothing);
      expect(macros.updateCalls, 2);
    },
  );

  testWidgets(
    'modal awaits in-flight submission, blocks barrier/back/close dismissal, and prevents duplicate taps',
    (tester) async {
      final completer = Completer<MacroGoalSaveStatus>();
      final macros = await open(
        tester,
        defaults: MacroGoalFormDefaults.recommended2000Kcal,
        cubit: _Macros(submitCompleter: completer),
      );

      final submit = find.byKey(const ValueKey('macro-goal-submit-button'));
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pump();

      expect(find.byType(MacroGoalFormModal), findsOneWidget);
      expect(macros.createCalls, 1);

      final closeBtnFinder = find.byKey(
        const ValueKey('macro-goal-modal-close-btn'),
      );
      expect(tester.widget<IconButton>(closeBtnFinder).onPressed, isNull);
      await tester.tap(closeBtnFinder, warnIfMissed: false);
      await tester.pump();
      expect(find.byType(MacroGoalFormModal), findsOneWidget);

      // Barrier tap and back navigation are blocked by PopScope while submitting.
      await tester.tapAt(const Offset(5, 5));
      await tester.pump();
      expect(find.byType(MacroGoalFormModal), findsOneWidget);

      await Navigator.of(tester.element(find.byType(MacroGoalFormModal)))
          .maybePop();
      await tester.pump();
      expect(find.byType(MacroGoalFormModal), findsOneWidget);

      // Second tap while submitting is ignored.
      await tester.tap(submit, warnIfMissed: false);
      await tester.pump();
      expect(macros.createCalls, 1);

      completer.complete(MacroGoalSaveStatus.saved);
      await tester.pumpAndSettle();

      expect(find.byType(MacroGoalFormModal), findsNothing);
    },
  );

  testWidgets(
    'refresh failure after save reports error and offers reload without retrying write',
    (tester) async {
      final macros = await open(
        tester,
        defaults: MacroGoalFormDefaults.recommended2000Kcal,
        cubit: _Macros(
          nextStatus: MacroGoalSaveStatus.savedRefreshFailed,
          nextRefreshResult: false,
          errorDescription: 'Active goal read failed',
        ),
      );

      final submit = find.byKey(const ValueKey('macro-goal-submit-button'));
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();

      expect(find.byType(MacroGoalFormModal), findsOneWidget);
      expect(macros.createCalls, 1);
      expect(submit, findsNothing);
      expect(
        find.textContaining('Macro goal saved, but failed to refresh goals'),
        findsOneWidget,
      );
      expect(find.textContaining('Active goal read failed'), findsOneWidget);

      final reload = find.byKey(const ValueKey('macro-goal-reload-button'));
      expect(reload, findsOneWidget);

      // First reload attempt fails -> modal stays open, no duplicate write.
      await tester.tap(reload);
      await tester.pumpAndSettle();
      expect(find.byType(MacroGoalFormModal), findsOneWidget);
      expect(macros.createCalls, 1);
      expect(macros.refreshCalls, 1);

      // Second reload succeeds -> modal closes without retrying create.
      macros.nextRefreshResult = true;
      await tester.tap(reload);
      await tester.pumpAndSettle();
      expect(find.byType(MacroGoalFormModal), findsNothing);
      expect(macros.createCalls, 1);
      expect(macros.refreshCalls, 2);
    },
  );

  testWidgets(
    'phase dropdown defaults to Maintain, respects defaults.phase, and submits chosen phase for flat and cycling goals',
    (tester) async {
      // 1. Default new goal -> Maintain, then select Cut and submit flat goal.
      final flatMacros = await open(tester);
      final phaseDropdown = find.byKey(
        const ValueKey('macro-goal-phase-dropdown'),
      );
      expect(phaseDropdown, findsOneWidget);
      expect(find.text('Maintain'), findsOneWidget);

      await tester.tap(phaseDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cut').last);
      await tester.pumpAndSettle();

      final submit = find.byKey(const ValueKey('macro-goal-submit-button'));
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();

      expect(flatMacros.submitted?.phase, WeightGoalPhase.cut);
      expect(flatMacros.submitted?.days.single.phase, WeightGoalPhase.cut);

      // 2. Custom defaults.phase prefills Cut, then switch to Bulk + Calorie Cycling.
      final cyclingMacros = await open(
        tester,
        defaults: const MacroGoalFormDefaults(phase: WeightGoalPhase.cut),
      );
      expect(find.text('Cut'), findsOneWidget);

      await tester.tap(phaseDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bulk').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('macro-goal-type-cycling')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();

      expect(cyclingMacros.submitted?.phase, WeightGoalPhase.bulk);
      expect(cyclingMacros.submitted?.days, hasLength(2));
      for (final day in cyclingMacros.submitted!.days) {
        expect(day.phase, WeightGoalPhase.bulk);
      }
    },
  );

  testWidgets(
    'editing existing goal prefills existing phase and updates week and day phases',
    (tester) async {
      final macros = await open(
        tester,
        goal: const MacroGoalDto(
          id: 33,
          name: 'Cycling Cut',
          targetCalories: 2000,
          targetProtein: 160,
          targetCarbs: 193,
          targetFat: 63,
          goalType: MacroGoalType.calorieCycling,
          days: [
            DayMacroGoalDto(
              id: 1,
              weekMacroGoalId: 33,
              days: [
                DayOfWeek.monday,
                DayOfWeek.tuesday,
                DayOfWeek.wednesday,
                DayOfWeek.thursday,
                DayOfWeek.friday,
              ],
              name: 'Weekdays',
              targetCalories: 1800,
              targetProtein: 160,
              targetCarbs: 150,
              targetFat: 60,
              phase: WeightGoalPhase.cut,
            ),
            DayMacroGoalDto(
              id: 2,
              weekMacroGoalId: 33,
              days: [DayOfWeek.saturday, DayOfWeek.sunday],
              name: 'Weekend',
              targetCalories: 2500,
              targetProtein: 160,
              targetCarbs: 300,
              targetFat: 70,
              phase: WeightGoalPhase.cut,
            ),
          ],
          isActive: true,
          phase: WeightGoalPhase.cut,
        ),
      );

      expect(find.text('Cut'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('macro-goal-phase-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bulk').last);
      await tester.pumpAndSettle();

      final submit = find.byKey(const ValueKey('macro-goal-submit-button'));
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();

      expect(macros.updatedId, 33);
      expect(macros.submitted?.phase, WeightGoalPhase.bulk);
      for (final day in macros.submitted!.days) {
        expect(day.phase, WeightGoalPhase.bulk);
      }
    },
  );
}
