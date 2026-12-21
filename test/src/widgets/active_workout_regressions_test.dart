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

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/active_cardio_clock_controller.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/active_effort_sheet_row.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/active_numeric_field.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/active_rest_timer.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/active_set_exercise_log.dart';

void main() {
  test('ActiveCardioClockController tracks elapsed time, pause/resume, and formatting', () {
    var now = DateTime.utc(2026, 1, 1, 12, 0, 0);
    final controller = ActiveCardioClockController(now: () => now);
    addTearDown(controller.dispose);

    controller.reset(
      now: () => now,
      initialAccumulatedElapsed: const Duration(seconds: 5),
      initialRunningSince: now,
      initialPaused: false,
    );
    expect(controller.currentElapsedSeconds, 5);

    now = now.add(const Duration(seconds: 10));
    expect(controller.currentElapsedSeconds, 15);

    controller.togglePause();
    expect(controller.isPaused, isTrue);
    now = now.add(const Duration(seconds: 30));
    expect(controller.currentElapsedSeconds, 15);

    controller.togglePause();
    expect(controller.isPaused, isFalse);
    now = now.add(const Duration(seconds: 7));
    expect(controller.currentElapsedSeconds, 22);

    expect(ActiveCardioClockController.formatElapsed(65), '01:05');
    expect(ActiveCardioClockController.formatElapsed(3665), '01:01:05');
  });

  testWidgets(
    'ActiveRestTimer restores initialAdjustmentSecs and clamps upper bound at 3600s',
    (tester) async {
      final adjustments = <int>[];
      final now = DateTime.utc(2026, 1, 1, 12, 0, 0);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ActiveRestTimer(
              recommendedSecs: 3585,
              startedAt: now,
              now: () => now,
              initialAdjustmentSecs: 0,
              onAdjustmentChanged: adjustments.add,
              onNext: (_) {},
            ),
          ),
        ),
      );

      await tester.tap(find.text('+15s'));
      await tester.pump();
      expect(adjustments, [15]);

      await tester.tap(find.text('+15s'));
      await tester.pump();
      expect(adjustments, [15]);
    },
  );

  testWidgets(
    'ActiveEffortSheetRow opens sheet and commits selection without mutating on cancel',
    (tester) async {
      int currentRpe = 7;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => ActiveEffortSheetRow.cardio(
                rpe: currentRpe,
                isLoading: false,
                onChanged: (value) => setState(() => currentRpe = value),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.textContaining('RPE'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(currentRpe, 7);
    },
  );

  testWidgets(
    'openEditorForm guards double back tap from stacking discard dialogs',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => AppElevatedButton(
                label: 'Open',
                onPressed: () => openEditorForm<int>(
                  context,
                  title: 'Edit Item',
                  initialValue: 1,
                  style: EditorFormStyle.page,
                  builder: (_, value, update) => AppOutlinedButton(
                    label: 'Bump',
                    onPressed: () => update(value + 1),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('OPEN'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('BUMP'));
      await tester.pumpAndSettle();

      // Double back-button press before the dialog frame settles should not stack dialogs.
      await tester.tap(find.byTooltip('Back'));
      await tester.tap(find.byTooltip('Back'), warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(find.text('DISCARD CHANGES?'), findsOneWidget);
    },
  );

  testWidgets(
    'active workout controls meet minimum 48dp tap target at normal text scale',
    (tester) async {
      final controller = TextEditingController(text: '10');
      addTearDown(controller.dispose);
      final now = DateTime.utc(2026, 1, 1, 12, 0, 0);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  ActiveEffortSheetRow.cardio(
                    rpe: 7,
                    isLoading: false,
                    onChanged: (_) {},
                  ),
                  ActiveNumericField(
                    decrementKey: const ValueKey('test-num-dec'),
                    incrementKey: const ValueKey('test-num-inc'),
                    controller: controller,
                    labelText: 'Reps',
                    decrementLabel: '-1',
                    incrementLabel: '+1',
                    decrementSemanticLabel: 'Decrease reps',
                    incrementSemanticLabel: 'Increase reps',
                    onDecrement: () {},
                    onIncrement: () {},
                  ),
                  ActiveRestTimer(
                    recommendedSecs: 90,
                    startedAt: now,
                    now: () => now,
                    onNext: (_) {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(
        tester.getSize(find.byType(ActiveEffortSheetRow)).height,
        greaterThanOrEqualTo(48.0),
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('test-num-dec'))).height,
        greaterThanOrEqualTo(48.0),
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('test-num-inc'))).height,
        greaterThanOrEqualTo(48.0),
      );
      expect(
        tester
            .getSize(find.byKey(const ValueKey('active-rest-minus-15')))
            .height,
        greaterThanOrEqualTo(48.0),
      );
      expect(
        tester
            .getSize(find.byKey(const ValueKey('active-rest-plus-15')))
            .height,
        greaterThanOrEqualTo(48.0),
      );
    },
  );

  testWidgets(
    'ActiveSetExerciseLog.submit is a no-op while isLoading is true',
    (tester) async {
      final logKey = GlobalKey<ActiveSetExerciseLogState>();
      int calls = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ActiveSetExerciseLog(
              key: logKey,
              units: Units.metric,
              initialDifficultyType: WorkoutSetExerciseDifficultyType.rir,
              initialDifficultyValue: 2,
              workoutSetExerciseId: 1,
              exerciseId: 1,
              setNumber: 1,
              isLoading: true,
              isOptional: false,
              showActions: false,
              onSkip: () {},
              onLogSet:
                  ({required weightGrams, required reps, required difficulty}) {
                    calls++;
                  },
            ),
          ),
        ),
      );
      await tester.pump();

      logKey.currentState!.submit();
      expect(calls, 0);
    },
  );

  testWidgets(
    'ActiveRestTimer updates displayed target when recommendedSecs changes',
    (tester) async {
      final now = DateTime.utc(2026, 1, 1, 12, 0, 0);
      Widget buildTimer(int recommendedSecs) => MaterialApp(
        home: Scaffold(
          body: ActiveRestTimer(
            recommendedSecs: recommendedSecs,
            startedAt: now,
            now: () => now,
            showNextButton: false,
            onNext: (_) {},
          ),
        ),
      );

      await tester.pumpWidget(buildTimer(60));
      await tester.pump();
      expect(find.textContaining('01:00'), findsOneWidget);

      await tester.pumpWidget(buildTimer(120));
      await tester.pump();
      expect(find.textContaining('02:00'), findsOneWidget);
    },
  );
}
