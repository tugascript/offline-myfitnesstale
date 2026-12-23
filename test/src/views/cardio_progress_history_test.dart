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
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_record_repository.dart';
import 'package:myfitnesstale/src/data/services/common.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/core/themes/theme_generator.dart';
import 'package:myfitnesstale/src/ui/core/view_models/states/common_state.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/exercise_record_cubit.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/states/exercise_record_state.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/cardio_records/cardio_exercise_records_history.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/cardio_records/cardio_progress_history.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/progress/exercise_progress_error_card.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

class _FailingCardioCubit extends ExerciseRecordCubit {
  int getCardioRecordsCalls = 0;

  _FailingCardioCubit()
    : super(exerciseRecordRepository: ExerciseRecordRepository.create());

  void seed(ExerciseRecordState next) => emit(next);

  @override
  Future<void> getCardioExerciseRecords({
    int? exerciseId,
    (DateTime start, DateTime end)? dateRange,
    int limit = kDefaultLimit,
    int offset = kDefaultOffset,
  }) async {
    getCardioRecordsCalls += 1;
    emit(
      state.copyWith(
        cardioRecordsRequestId: state.cardioRecordsRequestId + 1,
        isLoadingCardioRecords: true,
        cardioRecordsError: const Nullable(null),
      ),
    );
    await Future<void>.delayed(Duration.zero);
    if (isClosed) return;
    emit(
      state.copyWith(
        isLoadingCardioRecords: false,
        cardioRecordsError: const Nullable(
          ErrorState(
            type: 'operationFailure',
            description: 'Failed to load cardio history',
          ),
        ),
      ),
    );
  }
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  testWidgets(
    'CardioProgressHistory does not retry forever when scoped refetch fails',
    (tester) async {
      final cubit = _FailingCardioCubit();
      addTearDown(cubit.close);

      // Start scoped to a single exercise (simulating returning from detail).
      cubit.seed(
        ExerciseRecordState.initial().copyWith(
          cardioRecordPagination: const ExerciseRecordPagination(
            exerciseId: 42,
            limit: 1000,
            offset: 0,
            total: 1,
          ),
        ),
      );

      final now = DateTime.now();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.defaultTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: BlocProvider<ExerciseRecordCubit>.value(
                value: cubit,
                child: CardioProgressHistory(
                  dateRange: DateTimeRange(
                    start: now.subtract(const Duration(days: 30)),
                    end: now,
                  ),
                  onDateRangeChanged: (_) {},
                  onOpenExerciseRecords: (_) {},
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // initState triggers 1 load; returning with scoped pagination schedules
      // at most 1 post-frame refetch, then stops on error.
      expect(cubit.getCardioRecordsCalls, 2);
      expect(find.byType(ExerciseProgressErrorCard), findsOneWidget);
      expect(find.text('Failed to load cardio history'), findsOneWidget);

      // Tapping Retry explicitly attempts one more load.
      await tester.tap(find.byIcon(Icons.refresh));
      await tester.pumpAndSettle();
      expect(cubit.getCardioRecordsCalls, 3);
      expect(find.byType(ExerciseProgressErrorCard), findsOneWidget);
      await tester.runAsync(() async {
        await GoogleFonts.pendingFonts().catchError((_) => const []);
      });
      await tester.pump();
    },
  );

  testWidgets(
    'Cardio history filter bars allow selecting historical dates back to 2000 while rejecting ranges > 365 days',
    (tester) async {
      final cubit = _FailingCardioCubit();
      addTearDown(cubit.close);

      final exercise = const ExerciseDto(
        id: 7,
        name: 'Running',
        description: 'Outdoor running',
        difficulty: Difficulty.beginner,
        createdBy: CreatedBy.user,
        details: CardioExerciseDetails(
          defaultMode: CardioBaseMode.units,
          unitType: CardioUnitType.distance,
          unit: 'km',
        ),
      );

      final now = DateTime.now();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.defaultTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: BlocProvider<ExerciseRecordCubit>.value(
                value: cubit,
                child: Column(
                  children: [
                    CardioProgressHistory(
                      dateRange: DateTimeRange(
                        start: now.subtract(const Duration(days: 30)),
                        end: now,
                      ),
                      onDateRangeChanged: (_) {},
                      onOpenExerciseRecords: (_) {},
                    ),
                    CardioExerciseRecordsHistory(exercise: exercise),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final filterBars = tester
          .widgetList<AppDateRangeFilterBar>(find.byType(AppDateRangeFilterBar))
          .toList();
      expect(filterBars, hasLength(2));
      for (final bar in filterBars) {
        expect(bar.firstDate, DateTime(2000));
      }

      final callsBefore = cubit.getCardioRecordsCalls;
      filterBars.first.onRangeSelected(
        DateTimeRange(start: DateTime(2020, 1, 1), end: DateTime(2022, 1, 1)),
      );
      await tester.pump();
      expect(cubit.getCardioRecordsCalls, callsBefore);

      filterBars.first.onRangeSelected(
        DateTimeRange(start: DateTime(2024, 1, 1), end: DateTime(2024, 6, 1)),
      );
      await tester.pumpAndSettle();
      expect(cubit.getCardioRecordsCalls, callsBefore + 1);

      await tester.runAsync(() async {
        await GoogleFonts.pendingFonts().catchError((_) => const []);
      });
      await tester.pump();
    },
  );
}
