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

void main() {
  final lightTheme = ThemeData.light().copyWith(
    extensions: [AppColorsExtension.light],
  );
  final darkTheme = ThemeData.dark().copyWith(
    extensions: [AppColorsExtension.dark],
  );

  group('Common Domain Layer', () {
    testWidgets('LatestRecordCard & ActiveGoalCard render titles and actions', (
      tester,
    ) async {
      var edited = false;
      var deleted = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  LatestRecordCard(
                    title: 'Latest Weight Log',
                    onEdit: () => edited = true,
                    child: const Text('75.0 kg'),
                  ),
                  ActiveGoalCard(
                    title: 'Active Goal',
                    badge: const GoalPhaseBadge(phase: WeightGoalPhase.cut),
                    onDelete: () => deleted = true,
                    child: const Text('Target 70 kg'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Latest Weight Log'), findsOneWidget);
      expect(find.text('75.0 kg'), findsOneWidget);
      expect(find.text('Active Goal'), findsOneWidget);

      await tester.tap(find.byTooltip('Edit'));
      await tester.tap(find.byTooltip('Delete'));
      await tester.pumpAndSettle();
      expect(edited, isTrue);
      expect(deleted, isTrue);
    });

    testWidgets('ExerciseTypeToggle switches between strength and cardio', (
      tester,
    ) async {
      var current = ExerciseType.strength;
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => ExerciseTypeToggle(
                selectedType: current,
                onChanged: (next) => setState(() => current = next),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Cardio'));
      await tester.pumpAndSettle();
      expect(current, ExerciseType.cardio);
    });

    testWidgets('RecordHistorySection toggles chart and list mode', (
      tester,
    ) async {
      var showChart = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => RecordHistorySection(
                title: 'History',
                showChart: showChart,
                onShowChartChanged: (next) => setState(() => showChart = next),
                child: Text(showChart ? 'Chart View' : 'List View'),
              ),
            ),
          ),
        ),
      );

      expect(find.text('List View'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.show_chart));
      await tester.pumpAndSettle();
      expect(find.text('Chart View'), findsOneWidget);
    });

    testWidgets('Domain badges render without errors', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: darkTheme,
          home: const Scaffold(
            body: Wrap(
              spacing: 8,
              children: [
                DifficultyBadge(difficulty: Difficulty.intermediate),
                SetTypeBadge(setType: WorkoutSetType.superSet),
                CardioSetTypeBadge(setType: CardioSetType.interval),
                GoalPhaseBadge(phase: WeightGoalPhase.bulk),
                ProgressStatusBadge(status: ProgressStatus.completed),
                OptionalBadge(),
                MuscleBadge(muscle: Muscle.chest),
                MuscleGroupBadge(muscleGroup: MuscleGroup.legs),
              ],
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'LatestRecordCard and ActiveGoalCard ignore onTap when loading',
      (tester) async {
        var latestTapped = false;
        var goalTapped = false;

        await tester.pumpWidget(
          MaterialApp(
            theme: lightTheme,
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    LatestRecordCard(
                      title: 'Latest Weight Log',
                      isLoading: true,
                      onTap: () => latestTapped = true,
                      child: const Text('75.0 kg'),
                    ),
                    ActiveGoalCard(
                      title: 'Active Goal',
                      isLoading: true,
                      onTap: () => goalTapped = true,
                      child: const Text('Target 70 kg'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Latest Weight Log'));
        await tester.tap(find.text('Active Goal'));
        await tester.pump();
        expect(latestTapped, isFalse);
        expect(goalTapped, isFalse);
      },
    );
  });
}
