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
import 'package:myfitnesstale/src/data/repositories/core/inputs/page_request.dart';
import 'package:myfitnesstale/src/data/repositories/weight/dtos/weight_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/weight/weight_record_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/core/themes/theme_generator.dart';
import 'package:myfitnesstale/src/ui/core/view_models/states/common_state.dart';
import 'package:myfitnesstale/src/ui/weight/view_models/states/weight_record_state.dart';
import 'package:myfitnesstale/src/ui/weight/view_models/weight_record_cubit.dart';
import 'package:myfitnesstale/src/ui/weight/widgets/records/weight_record_card.dart';
import 'package:myfitnesstale/src/ui/weight/widgets/records/weight_records_history.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

class _SpyWeightRecordCubit extends WeightRecordCubit {
  int getWeightRecordsCalls = 0;
  final List<({int? limit, int offset})> requests = [];
  bool failLoadMore = false;
  List<WeightRecordDto> dataset = const [];

  _SpyWeightRecordCubit()
    : super(weightRecordRepository: WeightRecordRepository.create());

  @override
  Future<void> getWeightRecords({
    (DateTime start, DateTime end)? dateRange,
    PageRequest? pagination = const PageRequest(),
  }) async {
    final limit = pagination?.limit;
    final offset = pagination?.offset ?? 0;
    getWeightRecordsCalls += 1;
    requests.add((limit: limit, offset: offset));
    final dateRangeChanged = state.recordPagination.dateRange != dateRange;
    final isLoadMore = offset > 0 && !dateRangeChanged;

    emit(
      state.copyWith(
        weightRecords: offset == 0 ? const [] : null,
        isLoadingRecords: true,
        isLoadingMoreRecords: isLoadMore,
        recordsError: const Nullable(null),
      ),
    );
    await Future<void>.value();
    if (isClosed) return;

    if (isLoadMore && failLoadMore) {
      emit(
        state.copyWith(
          isLoadingRecords: false,
          isLoadingMoreRecords: false,
          recordsError: const Nullable(
            ErrorState(
              type: 'operationFailure',
              description: 'Failed to load more weight records',
            ),
          ),
        ),
      );
      return;
    }

    final slice = limit == null
        ? dataset.skip(offset).toList()
        : dataset.skip(offset).take(limit).toList();
    final nextRecords = isLoadMore ? [...state.weightRecords, ...slice] : slice;
    emit(
      state.copyWith(
        weightRecords: nextRecords,
        recordPagination: WeightRecordPaginationState(
          dateRange: dateRange,
          limit: isLoadMore
              ? state.recordPagination.limit
              : (limit ?? nextRecords.length),
          offset: offset,
          total: dataset.length,
        ),
        isLoadingRecords: false,
        isLoadingMoreRecords: false,
        recordsError: const Nullable(null),
      ),
    );
  }
}

List<WeightRecordDto> _makeWeightDataset(int count) {
  final base = DateTime(2026, 12, 20, 8, 0);
  return List.generate(
    count,
    (i) => WeightRecordDto(
      id: count - i,
      weight: 80000 - (i % 20) * 100,
      fatPercentage: null,
      recordDate: base.subtract(Duration(hours: i * 4)),
    ),
  );
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  testWidgets(
    'WeightRecordsHistory loads uncapped Chart with presets, lazily renders List with 0 extra queries, and paginates List in pages of 50',
    (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      final cubit = _SpyWeightRecordCubit()..dataset = _makeWeightDataset(1001);
      addTearDown(cubit.close);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.defaultTheme,
          home: Scaffold(
            body: BlocProvider<WeightRecordCubit>.value(
              value: cubit,
              child: CustomScrollView(
                controller: controller,
                slivers: [
                  WeightRecordsHistory(
                    units: Units.metric,
                    scrollController: controller,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Single full-range query on mount (limit: null), no truncation notice.
      expect(cubit.getWeightRecordsCalls, 1);
      expect(cubit.requests.single.limit, isNull);
      expect(cubit.state.weightRecords, hasLength(1001));
      expect(
        find.byKey(const ValueKey('weight-chart-truncation-callout')),
        findsNothing,
      );
      final filterBar = tester.widget<AppDateRangeFilterBar>(
        find.byType(AppDateRangeFilterBar),
      );
      expect(filterBar.firstDate, HistoryDatePolicy.earliestDate);
      expect(filterBar.presets.map((p) => p.label).toList(), [
        '1W',
        '1M',
        '3M',
        '1Y',
        'All',
      ]);

      // Multi-year range (>365 days) is accepted.
      filterBar.onRangeSelected(
        DateTimeRange(start: DateTime(2020, 1, 1), end: DateTime(2026, 12, 20)),
      );
      await tester.pumpAndSettle();
      expect(cubit.getWeightRecordsCalls, 2);

      // Switch Chart -> List: 0 extra queries, lazy sliver virtualization.
      final callsBeforeList = cubit.getWeightRecordsCalls;
      await tester.tap(find.byType(AppIconsSwitch));
      await tester.pumpAndSettle();
      expect(cubit.getWeightRecordsCalls, callsBeforeList);
      final builtCards = tester
          .widgetList(find.byType(WeightRecordCard))
          .length;
      expect(builtCards, lessThan(25));

      // Changing preset in List mode fetches 50 rows and preserves rows on error.
      await tester.tap(find.byKey(const ValueKey('date-preset-all')));
      await tester.pumpAndSettle();
      expect(cubit.requests.last.limit, 50);
      expect(cubit.state.weightRecords, hasLength(50));
      expect(cubit.state.recordPagination.dateRange, isNull);

      cubit.failLoadMore = true;
      await cubit.getWeightRecords(
        dateRange: null,
        pagination: const PageRequest(
          limit: WeightRecordsHistory.pageSize,
          offset: 50,
        ),
      );
      await tester.pumpAndSettle();
      expect(cubit.state.weightRecords, hasLength(50));

      cubit.failLoadMore = false;
      await cubit.getWeightRecords(
        dateRange: null,
        pagination: const PageRequest(
          limit: WeightRecordsHistory.pageSize,
          offset: 50,
        ),
      );
      await tester.pumpAndSettle();
      expect(cubit.state.weightRecords, hasLength(100));

      // Switching back to Chart when records.length < total hydrates full range.
      final callsBeforeChart = cubit.getWeightRecordsCalls;
      await tester.tap(find.byType(AppIconsSwitch));
      await tester.pumpAndSettle();
      expect(cubit.getWeightRecordsCalls, callsBeforeChart + 1);
      expect(cubit.requests.last.limit, isNull);
      expect(cubit.state.weightRecords, hasLength(1001));

      await tester.runAsync(() async {
        await GoogleFonts.pendingFonts().catchError((_) => const []);
      });
      await tester.pump();
    },
  );

  testWidgets(
    're-entering WeightRecordsHistory with cached partial page reloads full chart range',
    (tester) async {
      final cubit = _SpyWeightRecordCubit()..dataset = _makeWeightDataset(1001);
      addTearDown(cubit.close);
      final cachedRange = (DateTime(2020, 1, 1), DateTime(2026, 12, 20));
      await cubit.getWeightRecords(
        dateRange: cachedRange,
        pagination: const PageRequest(limit: WeightRecordsHistory.pageSize),
      );
      expect(cubit.state.weightRecords, hasLength(50));
      expect(cubit.state.recordPagination.total, 1001);
      final callsBeforeMount = cubit.getWeightRecordsCalls;

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.defaultTheme,
          home: Scaffold(
            body: BlocProvider<WeightRecordCubit>.value(
              value: cubit,
              child: const CustomScrollView(
                slivers: [WeightRecordsHistory(units: Units.metric)],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(cubit.getWeightRecordsCalls, callsBeforeMount + 1);
      expect(cubit.requests.last.limit, isNull);
      expect(cubit.state.weightRecords, hasLength(1001));

      // Re-tapping the active rolling preset should be a no-op.
      final callsBeforeRetap = cubit.getWeightRecordsCalls;
      await tester.tap(find.byKey(const ValueKey('date-preset-3m')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('date-preset-3m')));
      await tester.pumpAndSettle();
      expect(cubit.getWeightRecordsCalls, callsBeforeRetap + 1);

      await tester.runAsync(() async {
        await GoogleFonts.pendingFonts().catchError((_) => const []);
      });
      await tester.pump();
    },
  );
}
