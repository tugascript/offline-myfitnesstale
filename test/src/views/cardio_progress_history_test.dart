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
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/repositories/core/inputs/page_request.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/cardio_exercise_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/exercise_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/profile/profile_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/data/utils/strength_trend_calculator.dart';
import 'package:myfitnesstale/src/routing/routes.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/core/themes/theme_generator.dart';
import 'package:myfitnesstale/src/ui/core/view_models/states/common_state.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/exercise_progress_screen.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/exercise_record_cubit.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/states/exercise_record_state.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/cardio_records/cardio_exercise_record_card.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/cardio_records/cardio_exercise_records_history.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/cardio_records/cardio_progress_history.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/progress/exercise_progress_error_card.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/records/exercise_record_card.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/records/exercise_records_chart.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/records/exercise_records_history.dart';
import 'package:myfitnesstale/src/ui/home/view_models/profile_cubit.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

const ExerciseDto _cardioExercise = ExerciseDto(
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

const ExerciseDto _strengthExercise = ExerciseDto(
  id: 11,
  name: 'Barbell Squat',
  description: 'Compound lift',
  difficulty: Difficulty.intermediate,
  createdBy: CreatedBy.user,
  details: StrengthExerciseDetails(
    muscleGroup: MuscleGroup.legs,
    muscles: TargetMuscles(primary: {Muscle.quadriceps}, secondary: {}),
    weightProgress: ExerciseWeightProgress.positive,
  ),
);

const ExerciseDto _assistedExercise = ExerciseDto(
  id: 12,
  name: 'Assisted Pull-Up',
  description: 'Counterweight assistance',
  difficulty: Difficulty.beginner,
  createdBy: CreatedBy.user,
  details: StrengthExerciseDetails(
    muscleGroup: MuscleGroup.pull,
    muscles: TargetMuscles(primary: {Muscle.lats}, secondary: {}),
    weightProgress: ExerciseWeightProgress.negative,
  ),
);

class _SpyCardioCubit extends ExerciseRecordCubit {
  int getCardioRecordsCalls = 0;
  int getStrengthRecordsCalls = 0;
  int getLatestStrengthCalls = 0;
  final List<({int? exerciseId, int? limit, int offset})> cardioRequests = [];
  final List<({int? exerciseId, int? limit, int offset})> strengthRequests = [];

  bool failCardio = false;
  bool failStrength = false;
  bool failCardioLoadMore = false;
  List<CardioExerciseRecordDto> cardioDataset = const [];
  List<ExerciseRecordDto> strengthDataset = const [];

  _SpyCardioCubit()
    : super(exerciseRecordRepository: ExerciseRecordRepository.create());

  void seed(ExerciseRecordState next) => emit(next);

  @override
  Future<void> getLatestExerciseRecord([int? exerciseId]) async {
    getLatestStrengthCalls += 1;
    emit(state.copyWith(isLoadingLatest: false));
  }

  @override
  Future<void> getCardioExerciseRecords({
    int? exerciseId,
    (DateTime start, DateTime end)? dateRange,
    PageRequest? pagination = const PageRequest(),
  }) async {
    final limit = pagination?.limit;
    final offset = pagination?.offset ?? 0;
    getCardioRecordsCalls += 1;
    cardioRequests.add((exerciseId: exerciseId, limit: limit, offset: offset));
    final scopeChanged = state.cardioRecordPagination.exerciseId != exerciseId;
    final isLoadMore = offset > 0 && !scopeChanged;

    emit(
      state.copyWith(
        cardioRecordsRequestId: state.cardioRecordsRequestId + 1,
        requestedCardioExerciseId: Nullable(exerciseId),
        cardioRecords: offset == 0 && scopeChanged ? const [] : null,
        isLoadingCardioRecords: true,
        isLoadingMoreCardioRecords: isLoadMore,
        cardioRecordsError: const Nullable(null),
      ),
    );
    await Future<void>.value();
    if (isClosed) return;

    if (failCardio || (isLoadMore && failCardioLoadMore)) {
      emit(
        state.copyWith(
          cardioRecords: offset == 0 ? const [] : null,
          isLoadingCardioRecords: false,
          isLoadingMoreCardioRecords: false,
          cardioRecordsError: const Nullable(
            ErrorState(
              type: 'operationFailure',
              description: 'Failed to load cardio history',
            ),
          ),
        ),
      );
      return;
    }

    final slice = limit == null
        ? cardioDataset.skip(offset).toList()
        : cardioDataset.skip(offset).take(limit).toList();
    final nextRecords = isLoadMore ? [...state.cardioRecords, ...slice] : slice;
    emit(
      state.copyWith(
        cardioRecords: nextRecords,
        cardioRecordPagination: ExerciseRecordPagination(
          exerciseId: exerciseId,
          dateRange: dateRange,
          limit: isLoadMore
              ? state.cardioRecordPagination.limit
              : (limit ?? nextRecords.length),
          offset: offset,
          total: cardioDataset.length,
        ),
        isLoadingCardioRecords: false,
        isLoadingMoreCardioRecords: false,
        cardioRecordsError: const Nullable(null),
      ),
    );
  }

  @override
  Future<void> getExerciseRecords({
    PageRequest? pagination = const PageRequest(),
    (DateTime start, DateTime end)? dateRange,
    int? exerciseId,
  }) async {
    final limit = pagination?.limit;
    final offset = pagination?.offset ?? 0;
    getStrengthRecordsCalls += 1;
    strengthRequests.add((
      exerciseId: exerciseId,
      limit: limit,
      offset: offset,
    ));
    final scopeChanged = state.recordPagination.exerciseId != exerciseId;
    final isLoadMore = offset > 0 && !scopeChanged;

    emit(
      state.copyWith(
        recordsRequestId: state.recordsRequestId + 1,
        requestedRecordsExerciseId: Nullable(exerciseId),
        exerciseRecords: offset == 0 && scopeChanged ? const [] : null,
        isLoadingRecords: true,
        isLoadingMoreRecords: isLoadMore,
        recordsError: const Nullable(null),
      ),
    );
    await Future<void>.value();
    if (isClosed) return;

    if (failStrength) {
      emit(
        state.copyWith(
          exerciseRecords: offset == 0 ? const [] : null,
          isLoadingRecords: false,
          isLoadingMoreRecords: false,
          recordsError: const Nullable(
            ErrorState(
              type: 'operationFailure',
              description: 'Failed to load strength history',
            ),
          ),
        ),
      );
      return;
    }

    final slice = limit == null
        ? strengthDataset.skip(offset).toList()
        : strengthDataset.skip(offset).take(limit).toList();
    final nextRecords = isLoadMore
        ? [...state.exerciseRecords, ...slice]
        : slice;
    emit(
      state.copyWith(
        exerciseRecords: nextRecords,
        recordPagination: ExerciseRecordPagination(
          exerciseId: exerciseId,
          dateRange: dateRange,
          limit: isLoadMore
              ? state.recordPagination.limit
              : (limit ?? nextRecords.length),
          offset: offset,
          total: strengthDataset.length,
        ),
        isLoadingRecords: false,
        isLoadingMoreRecords: false,
        recordsError: const Nullable(null),
      ),
    );
  }
}

List<CardioExerciseRecordDto> _makeCardioDataset(int count) {
  final base = DateTime(2026, 12, 20, 12, 0);
  return List.generate(
    count,
    (i) => CardioExerciseRecordDto(
      id: count - i,
      exerciseId: _cardioExercise.id,
      mode: CardioBaseMode.units,
      quantity: 5 + (i % 5),
      durationSecs: 1800 + i,
      rpe: 7,
      recordDate: base.subtract(Duration(hours: i * 4)),
      exercise: _cardioExercise,
    ),
  );
}

List<ExerciseRecordDto> _makeStrengthDataset(int count) {
  final base = DateTime(2026, 12, 20, 12, 0);
  return List.generate(
    count,
    (i) => ExerciseRecordDto(
      id: count - i,
      exerciseId: _strengthExercise.id,
      weight: 80000 + (i % 10) * 2500,
      reps: 5 + (i % 5),
      maxStrength: 93333 + (i % 10) * 3000,
      recordDate: base.subtract(Duration(hours: i * 4)),
      exercise: _strengthExercise,
    ),
  );
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  testWidgets(
    'ExerciseProgressScreen is single load owner for global cardio (mount=1, fail stops, retry=1, route return=1)',
    (tester) async {
      final cubit = _SpyCardioCubit()
        ..failCardio = true
        ..seed(
          ExerciseRecordState.initial().copyWith(
            cardioRecordPagination: const ExerciseRecordPagination(
              exerciseId: 42,
              limit: 500,
              offset: 0,
              total: 1,
            ),
          ),
        );
      final profileCubit = ProfileCubit(
        profileRepository: ProfileRepository.create(),
      );
      addTearDown(cubit.close);
      addTearDown(profileCubit.close);

      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) =>
                const ExerciseProgressScreen(initialType: ExerciseType.cardio),
          ),
          GoRoute(
            path: Routes.exerciseRecords.name,
            builder: (context, _) => Scaffold(
              body: AppElevatedButton(
                label: 'Back',
                onPressed: () => context.pop(),
              ),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseRecordCubit>.value(value: cubit),
            BlocProvider<ProfileCubit>.value(value: profileCubit),
          ],
          child: MaterialApp.router(
            theme: ThemeGenerator.defaultTheme,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Single load on mount — no duplicate post-frame refetch!
      expect(cubit.getCardioRecordsCalls, 1);
      expect(find.byType(ExerciseProgressErrorCard), findsOneWidget);

      // Explicit Retry triggers exactly 1 more load.
      await tester.tap(find.byIcon(Icons.refresh));
      await tester.pumpAndSettle();
      expect(cubit.getCardioRecordsCalls, 2);

      // Load valid data, push child route, pop back -> exactly 1 reload.
      cubit.failCardio = false;
      cubit.cardioDataset = _makeCardioDataset(3);
      await tester.tap(find.byIcon(Icons.refresh));
      await tester.pumpAndSettle();
      expect(cubit.getCardioRecordsCalls, 3);

      await tester.tap(find.byType(CardioExerciseRecordCard).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('BACK'));
      await tester.pumpAndSettle();
      expect(cubit.getCardioRecordsCalls, 4);

      await tester.runAsync(() async {
        await GoogleFonts.pendingFonts().catchError((_) => const []);
      });
      await tester.pump();
    },
  );

  testWidgets(
    'Cardio history filter bars allow multi-year ranges and quick presets back to 2000',
    (tester) async {
      final cubit = _SpyCardioCubit()..failCardio = true;
      addTearDown(cubit.close);

      final now = DateTime.now();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.defaultTheme,
          home: Scaffold(
            body: BlocProvider<ExerciseRecordCubit>.value(
              value: cubit,
              child: CustomScrollView(
                slivers: [
                  CardioProgressHistory(
                    dateRange: DateTimeRange(
                      start: now.subtract(const Duration(days: 30)),
                      end: now,
                    ),
                    onDateRangeChanged: (_) {},
                    onOpenExerciseRecords: (_) {},
                  ),
                  const CardioExerciseRecordsHistory(exercise: _cardioExercise),
                ],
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
        expect(bar.firstDate, HistoryDatePolicy.earliestDate);
        expect(bar.presets.map((p) => p.label).toList(), [
          '1W',
          '1M',
          '3M',
          '1Y',
          'All',
        ]);
      }

      // Multi-year range (>365 days) is now accepted and fires 1 load.
      final callsBefore = cubit.getCardioRecordsCalls;
      filterBars.last.onRangeSelected(
        DateTimeRange(start: DateTime(2020, 1, 1), end: DateTime(2022, 1, 1)),
      );
      await tester.pumpAndSettle();
      expect(cubit.getCardioRecordsCalls, callsBefore + 1);

      // Tapping All preset fires 1 load with dateRange: null.
      final allChip = find.byKey(const ValueKey('date-preset-all')).last;
      await tester.ensureVisible(allChip);
      await tester.tap(allChip);
      await tester.pumpAndSettle();
      expect(cubit.getCardioRecordsCalls, callsBefore + 2);
      expect(cubit.state.cardioRecordPagination.dateRange, isNull);

      await tester.runAsync(() async {
        await GoogleFonts.pendingFonts().catchError((_) => const []);
      });
      await tester.pump();
    },
  );

  testWidgets(
    'CardioExerciseRecordsHistory loads uncapped full range in Chart mode, lazily renders List with 0 extra queries, and paginates List in pages of 50',
    (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      final cubit = _SpyCardioCubit()..cardioDataset = _makeCardioDataset(1001);
      addTearDown(cubit.close);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.defaultTheme,
          home: Scaffold(
            body: BlocProvider<ExerciseRecordCubit>.value(
              value: cubit,
              child: CustomScrollView(
                controller: controller,
                slivers: [
                  CardioExerciseRecordsHistory(
                    exercise: _cardioExercise,
                    scrollController: controller,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1 full-range query on Chart mount (limit: null), zero truncation notice.
      expect(cubit.getCardioRecordsCalls, 1);
      expect(cubit.cardioRequests.single.limit, isNull);
      expect(cubit.state.cardioRecords, hasLength(1001));
      expect(
        find.byKey(const ValueKey('cardio-chart-truncation-callout')),
        findsNothing,
      );

      // Switch Chart -> List: 0 extra queries, lazy sliver virtualization.
      await tester.tap(find.byType(AppIconsSwitch));
      await tester.pumpAndSettle();
      expect(cubit.getCardioRecordsCalls, 1);
      final builtCards = tester
          .widgetList(find.byType(CardioExerciseRecordCard))
          .length;
      expect(builtCards, lessThan(25));

      // Changing preset while in List mode fetches 50 rows and preserves rows on load-more error.
      await tester.tap(find.byKey(const ValueKey('date-preset-1y')));
      await tester.pumpAndSettle();
      expect(cubit.cardioRequests.last.limit, 50);
      expect(cubit.state.cardioRecords, hasLength(50));

      final activeRange = cubit.state.cardioRecordPagination.dateRange;
      cubit.failCardioLoadMore = true;
      await cubit.getCardioExerciseRecords(
        exerciseId: _cardioExercise.id,
        dateRange: activeRange,
        pagination: const PageRequest(
          limit: CardioExerciseRecordsHistory.pageSize,
          offset: 50,
        ),
      );
      await tester.pumpAndSettle();
      expect(cubit.state.cardioRecords, hasLength(50));

      // Retry succeeds and appends page.
      cubit.failCardioLoadMore = false;
      await cubit.getCardioExerciseRecords(
        exerciseId: _cardioExercise.id,
        dateRange: activeRange,
        pagination: const PageRequest(
          limit: CardioExerciseRecordsHistory.pageSize,
          offset: 50,
        ),
      );
      await tester.pumpAndSettle();
      expect(cubit.state.cardioRecords, hasLength(100));

      // Switching back to Chart when records.length < total hydrates full range.
      final callsBeforeSwitch = cubit.getCardioRecordsCalls;
      await tester.tap(find.byType(AppIconsSwitch));
      await tester.pumpAndSettle();
      expect(cubit.getCardioRecordsCalls, callsBeforeSwitch + 1);
      expect(cubit.cardioRequests.last.limit, isNull);
      expect(cubit.state.cardioRecords, hasLength(1001));

      await tester.runAsync(() async {
        await GoogleFonts.pendingFonts().catchError((_) => const []);
      });
      await tester.pump();
    },
  );

  testWidgets(
    'ExerciseRecordsHistory loads uncapped Chart with EWMA tiles, lazily renders List, and switches metrics',
    (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      final cubit = _SpyCardioCubit()
        ..strengthDataset = _makeStrengthDataset(1001);
      addTearDown(cubit.close);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.defaultTheme,
          home: Scaffold(
            body: BlocProvider<ExerciseRecordCubit>.value(
              value: cubit,
              child: CustomScrollView(
                controller: controller,
                slivers: [
                  ExerciseRecordsHistory(
                    units: Units.metric,
                    exercise: _strengthExercise,
                    scrollController: controller,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(cubit.getStrengthRecordsCalls, 1);
      expect(cubit.strengthRequests.single.limit, isNull);
      expect(cubit.state.exerciseRecords, hasLength(1001));
      expect(
        find.byKey(const ValueKey('strength-chart-truncation-callout')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('strength-peak-metric')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('strength-trend-metric')),
        findsOneWidget,
      );

      // Switch metric to Volume -> shows Avg Set tile, hides Trend tile.
      await tester.tap(find.text('Volume'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('strength-avg-volume-metric')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('strength-trend-metric')), findsNothing);

      // Switch Chart -> List: 0 extra queries, lazy sliver virtualization.
      await tester.tap(find.byType(AppIconsSwitch));
      await tester.pumpAndSettle();
      expect(cubit.getStrengthRecordsCalls, 1);
      final builtCards = tester
          .widgetList(find.byType(ExerciseRecordCard))
          .length;
      expect(builtCards, lessThan(25));

      await tester.runAsync(() async {
        await GoogleFonts.pendingFonts().catchError((_) => const []);
      });
      await tester.pump();
    },
  );

  testWidgets(
    'ExerciseRecordsChart labels lowest assistance peak on negative progression exercises',
    (tester) async {
      final records = [
        ExerciseRecordDto(
          id: 1,
          exerciseId: _assistedExercise.id,
          weight: 25000,
          reps: 8,
          maxStrength: 31667,
          recordDate: DateTime(2026, 12, 1),
          exercise: _assistedExercise,
        ),
        ExerciseRecordDto(
          id: 2,
          exerciseId: _assistedExercise.id,
          weight: 15000,
          reps: 8,
          maxStrength: 19000,
          recordDate: DateTime(2026, 12, 15),
          exercise: _assistedExercise,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.defaultTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: ExerciseRecordsChart(
                units: Units.metric,
                records: records,
                exercise: _assistedExercise,
                isLoading: false,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Lowest Assist'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('strength-trend-metric')),
        findsOneWidget,
      );
      expect(
        find.byType(AppSegmentedButton<StrengthChartMetric>),
        findsOneWidget,
      );
    },
  );
}
