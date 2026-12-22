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
import 'package:myfitnesstale/src/data/repositories/backup/backup_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/cardio_exercise_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/training_analytics_dto.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/common/muscles/muscles_diagram.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/cardio_records/cardio_exercise_record_card.dart';
import 'package:myfitnesstale/src/ui/home/view_models/backup_cubit.dart';
import 'package:myfitnesstale/src/ui/home/view_models/crash_logs_cubit.dart';
import 'package:myfitnesstale/src/ui/home/widgets/profile/crash_logs_section.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/analytics/training_analytics_summary_cards.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/analytics/training_muscle_volume_section.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/analytics/training_weekly_volume_chart.dart';

Widget _wrapWithApp(Widget child, {double textScale = 1.0}) => MaterialApp(
  theme: ThemeData.light().copyWith(extensions: [AppColorsExtension.light]),
  home: MediaQuery(
    data: MediaQueryData(
      size: const Size(320, 640),
      textScaler: TextScaler.linear(textScale),
    ),
    child: AppSizesScope(
      sizes: AppSizes.forScreenSize(AppScreenSize.xs),
      appBarTokens: AppBarTokens.forScreenSize(AppScreenSize.xs),
      child: Scaffold(
        body: SingleChildScrollView(child: Center(child: child)),
      ),
    ),
  ),
);

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('AppLineChart exposes accessible point-count summary label', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _wrapWithApp(
        AppLineChart<int>(
          points: [
            AppLineChartPoint(
              date: DateTime(2026, 12, 1),
              value: 70,
              payload: 1,
            ),
            AppLineChartPoint(
              date: DateTime(2026, 12, 2),
              value: 71,
              payload: 2,
            ),
          ],
          overlayPoints: [
            (date: DateTime(2026, 12, 1), value: 70.0),
            (date: DateTime(2026, 12, 2), value: 70.2),
          ],
          overlaySemanticsLabel: 'EWMA trendline',
          defaultXAxisTitle: 'Date',
          emptyMessage: 'Empty',
          yAxisLabel: const Text('Weight'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.bySemanticsLabel('Line chart with 2 data points and EWMA trendline'),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('MusclesDiagram exposes deduplicated muscle names in semantics', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _wrapWithApp(
        const MusclesDiagram(
          muscles: TargetMuscles(
            primary: {Muscle.chest},
            secondary: {Muscle.chest, Muscle.triceps, Muscle.frontDelts},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.bySemanticsLabel(
        RegExp(
          'Anatomical muscle diagram highlighting 1 primary \\(.*\\) and 2 secondary',
        ),
      ),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets(
    'CrashLogsSection meets tap target guidelines and handles 320px at 200% text scale',
    (tester) async {
      final handle = tester.ensureSemantics();
      final backupRepo = BackupRepository.create();
      addTearDown(backupRepo.dispose);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<CrashLogsCubit>(create: (_) => CrashLogsCubit()),
            BlocProvider<BackupCubit>(
              create: (_) => BackupCubit(backupRepository: backupRepo),
            ),
          ],
          child: _wrapWithApp(
            const Padding(
              padding: EdgeInsets.all(12),
              child: CrashLogsSection(isLoading: false),
            ),
            textScale: 2.0,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    },
  );

  testWidgets(
    'CardioExerciseRecordCard renders cleanly at 320px and 200% text scale',
    (tester) async {
      await tester.pumpWidget(
        _wrapWithApp(
          SizedBox(
            width: 296,
            child: CardioExerciseRecordCard(
              record: CardioExerciseRecordDto(
                id: 1,
                exerciseId: 10,
                mode: CardioBaseMode.units,
                quantity: 5000,
                durationSecs: 1500,
                rpe: 8,
                recordDate: DateTime(2026, 12, 20),
              ),
              unit: 'm',
              onEdit: () {},
              onDelete: () {},
            ),
          ),
          textScale: 2.0,
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Training analytics widgets render cleanly at 320px and 200% text scale',
    (tester) async {
      final analytics = TrainingAnalyticsDto(
        weeks: 4,
        totalSessions: 8,
        strengthSessions: 6,
        cardioSessions: 2,
        avgSessionsPerWeek: 2.0,
        totalStrengthSets: 48,
        totalTonnageGrams: 12000000,
        totalCardioDurationSecs: 3600,
        weeklyBuckets: [
          for (var i = 0; i < 4; i++)
            WeeklyTrainingVolumeDto(
              weekStart: DateTime(2026, 11, 30 + i * 7),
              sessions: 2,
              strengthSets: 12,
              tonnageGrams: 3000000,
              cardioDurationSecs: 900,
            ),
        ],
        muscleGroupVolumes: const [
          MuscleGroupVolumeDto(
            muscleGroup: MuscleGroup.push,
            totalSets: 24,
            avgWeeklySets: 6.0,
          ),
          MuscleGroupVolumeDto(
            muscleGroup: MuscleGroup.legs,
            totalSets: 16,
            avgWeeklySets: 4.0,
          ),
        ],
        muscleWeeklySets: const {Muscle.chest: 6.0, Muscle.triceps: 3.0},
        heatmapMuscles: const TargetMuscles(
          primary: {Muscle.chest},
          secondary: {Muscle.triceps},
        ),
      );

      await tester.pumpWidget(
        _wrapWithApp(
          SizedBox(
            width: 296,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TrainingAnalyticsSummaryCards(
                  analytics: analytics,
                  units: Units.metric,
                ),
                TrainingWeeklyVolumeChart(
                  buckets: analytics.weeklyBuckets,
                  units: Units.metric,
                ),
                TrainingMuscleVolumeSection(analytics: analytics),
              ],
            ),
          ),
          textScale: 2.0,
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    },
  );
}
