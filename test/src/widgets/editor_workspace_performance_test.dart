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

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myfitnesstale/src/data/models/sqlite/editor_draft_model.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';

import '../../support/test_database.dart';

int _medianMicros(List<int> samples) {
  final sorted = List<int>.of(samples)..sort();
  return sorted[sorted.length ~/ 2];
}

List<Map<String, Object?>> _buildSampleRows(int seed) => [
  for (int i = 0; i < 25; i++)
    {
      'id': i + 1,
      'position': i + 1,
      'setType': 'superSet',
      'minSets': 3,
      'maxSets': 4,
      'recommendedRestSecs': 90,
      'maxRestSecs': 120,
      'exercises': [
        {
          'id': (i * 2) + 1,
          'position': 1,
          'exerciseId': 10 + i,
          'exerciseName': 'Exercise ${i + 1}A',
          'minReps': 8 + (seed % 3),
          'maxReps': 12,
          'toMaxReps': false,
          'targets': [
            {'setNumber': null, 'targetReps': 10, 'targetWeight': 60000},
            {'setNumber': 1, 'targetReps': 12, 'targetWeight': 65000},
          ],
        },
        {
          'id': (i * 2) + 2,
          'position': 2,
          'exerciseId': 50 + i,
          'exerciseName': 'Exercise ${i + 1}B',
          'minReps': 10,
          'maxReps': 15,
          'toMaxReps': false,
          'targets': [
            {'setNumber': null, 'targetReps': 12, 'targetWeight': 40000},
          ],
        },
      ],
    },
];

void main() {
  final testDatabase = TestDatabase();

  setUpAll(() async {
    await testDatabase.initialize();
  });

  tearDown(() async {
    final db = await testDatabase.db;
    await db.delete(EditorDraft.table);
  });

  tearDownAll(() async {
    await testDatabase.destroy();
  });

  testWidgets('benchmark EditorWorkspace snapshot and rebuild hot paths', (
    tester,
  ) async {
    late void Function(VoidCallback) hostSetState;
    final dataVersion = ValueNotifier<int>(0);
    addTearDown(dataVersion.dispose);
    int metaCounter = 0;
    int noopCounter = 0;
    int buildItemsCallCount = 0;
    List<Map<String, Object?>> rows = _buildSampleRows(0);

    Widget buildHost() => StatefulBuilder(
      builder: (context, setState) {
        hostSetState = setState;
        return MaterialApp(
          home: EditorWorkspace(
            scope: 'workout:perf:1',
            title: 'Perf Workout',
            header: Text('Header $metaCounter $noopCounter'),
            revision: '1',
            metadata: {'name': 'Perf $metaCounter', 'difficulty': 1},
            dataVersion: dataVersion,
            buildItems: () {
              buildItemsCallCount++;
              return rows;
            },
            restore: (_) {},
            add: () {},
            addLabel: 'Add group',
            save: () async => true,
            busy: false,
            sliver: const SliverToBoxAdapter(child: Text('Body')),
          ),
        );
      },
    );

    final initSamples = <int>[];
    for (int run = 0; run < 5; run++) {
      await tester.pumpWidget(const SizedBox.shrink());
      final sw = Stopwatch()..start();
      await tester.pumpWidget(buildHost());
      sw.stop();
      if (run > 0) initSamples.add(sw.elapsedMicroseconds);
    }

    for (int i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
      if (find.text('Body').evaluate().isNotEmpty) break;
    }
    await tester.pumpAndSettle();

    // Warmup
    hostSetState(() => metaCounter++);
    await tester.pump();
    final callsAfterWarmup = buildItemsCallCount;

    final swMeta = Stopwatch()..start();
    for (int i = 0; i < 50; i++) {
      hostSetState(() => metaCounter++);
      await tester.pump();
    }
    swMeta.stop();
    expect(buildItemsCallCount, callsAfterWarmup);

    final swRow = Stopwatch()..start();
    for (int i = 0; i < 50; i++) {
      dataVersion.value++;
      rows = _buildSampleRows(dataVersion.value);
      await tester.pump();
    }
    swRow.stop();
    expect(buildItemsCallCount, callsAfterWarmup);

    final swNoop = Stopwatch()..start();
    for (int i = 0; i < 50; i++) {
      hostSetState(() => noopCounter++);
      await tester.pump();
    }
    swNoop.stop();
    expect(buildItemsCallCount, callsAfterWarmup);

    // Flush any pending debounce timer before teardown
    await tester.pump(const Duration(milliseconds: 400));
    expect(buildItemsCallCount, callsAfterWarmup + 1);
    expect(tester.takeException(), isNull);

    debugPrint(
      'WORKSPACE_BENCHMARK '
      'workspace_init_us=${_medianMicros(initSamples)} '
      'workspace_metadata_edit_us=${swMeta.elapsedMicroseconds} '
      'workspace_row_edit_us=${swRow.elapsedMicroseconds} '
      'workspace_noop_rebuild_us=${swNoop.elapsedMicroseconds}',
    );
  });

  for (final groupCount in [25, 100]) {
    testWidgets(
      'benchmark $groupCount-group list build, edit, reorder, add, delete',
      (tester) async {
        tester.view.physicalSize = const Size(400, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        late void Function(VoidCallback) hostSetState;
        final dataVersion = ValueNotifier<int>(0);
        addTearDown(dataVersion.dispose);
        int rowsBuilt = 0;
        final rows = List<EditorRowNotifier<Map<String, Object?>>>.generate(
          groupCount,
          (i) => EditorRowNotifier<Map<String, Object?>>({
            'id': i + 1,
            'title': 'Exercise ${i + 1}',
            'sets': 3,
            'reps': 10,
            'rest': 90,
          }),
        );
        addTearDown(() {
          for (final r in rows) {
            r.dispose();
          }
        });

        Widget buildRow(
          int index,
          EditorRowNotifier<Map<String, Object?>> row,
        ) {
          rowsBuilt++;
          final item = row.value;
          return EditorItem<Map<String, Object?>>(
            index: index + 1,
            title: item['title']! as String,
            summary:
                '${item['sets']} sets × ${item['reps']} reps · ${item['rest']}s',
            style: EditorFormStyle.sheet,
            copy: () => Map<String, Object?>.of(row.value),
            form: (_, current, _) => Text(current['title']! as String),
            commit: (updated) {
              row.update(updated);
              dataVersion.value++;
            },
          );
        }

        Widget buildHost() => StatefulBuilder(
          builder: (context, setState) {
            hostSetState = setState;
            return MaterialApp(
              home: EditorWorkspace(
                scope: 'workout:perf:$groupCount',
                title: 'Perf $groupCount',
                header: const Text('Header'),
                revision: '1',
                dataVersion: dataVersion,
                buildItems: () => rows.map((r) => r.value).toList(),
                restore: (_) {},
                add: () {
                  hostSetState(() {
                    rows.add(
                      EditorRowNotifier<Map<String, Object?>>({
                        'id': rows.length + 1,
                        'title': 'Exercise ${rows.length + 1}',
                        'sets': 3,
                        'reps': 10,
                        'rest': 90,
                      }),
                    );
                  });
                  dataVersion.value++;
                },
                addLabel: 'Add exercise',
                save: () async => true,
                busy: false,
                sliver:
                    AppDynamicListInput<
                      EditorRowNotifier<Map<String, Object?>>
                    >(
                      filled: true,
                      asSliver: true,
                      cardWrapped: true,
                      showAdd: false,
                      itemListenable: (row) => row,
                      items: rows,
                      isLoading: false,
                      addLabel: 'Add exercise',
                      onAdd: () {},
                      keyBuilder: (row) => ValueKey(row.value['id']),
                      onChanged: (next) {
                        hostSetState(() {
                          rows
                            ..clear()
                            ..addAll(next);
                        });
                        dataVersion.value++;
                      },
                      itemBuilder: (context, index, row) =>
                          buildRow(index, row),
                    ),
              ),
            );
          },
        );

        final swInit = Stopwatch()..start();
        await tester.pumpWidget(buildHost());
        for (int i = 0; i < 20; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump();
          if (find
              .byType(
                AppDynamicListInput<EditorRowNotifier<Map<String, Object?>>>,
              )
              .evaluate()
              .isNotEmpty) {
            break;
          }
        }
        await tester.pumpAndSettle();
        swInit.stop();
        final initRowsBuilt = rowsBuilt;
        expect(initRowsBuilt, lessThanOrEqualTo(16));

        // Single row edit (per-row notifier, no parent setState)
        rowsBuilt = 0;
        final swEdit = Stopwatch()..start();
        rows[0].update({...rows[0].value, 'reps': 12});
        dataVersion.value++;
        await tester.pump();
        swEdit.stop();
        final editRowsBuilt = rowsBuilt;
        expect(editRowsBuilt, 1);

        // Reorder
        rowsBuilt = 0;
        final swReorder = Stopwatch()..start();
        hostSetState(() {
          final moved = rows.removeAt(0);
          rows.insert(2, moved);
        });
        dataVersion.value++;
        await tester.pump();
        swReorder.stop();
        final reorderRowsBuilt = rowsBuilt;

        // Add
        rowsBuilt = 0;
        final swAdd = Stopwatch()..start();
        final added = EditorRowNotifier<Map<String, Object?>>({
          'id': 9999,
          'title': 'Added Exercise',
          'sets': 4,
          'reps': 8,
          'rest': 120,
        });
        addTearDown(added.dispose);
        hostSetState(() {
          rows.add(added);
        });
        dataVersion.value++;
        await tester.pump();
        swAdd.stop();
        final addRowsBuilt = rowsBuilt;

        // Delete
        rowsBuilt = 0;
        final swDelete = Stopwatch()..start();
        hostSetState(() {
          rows.removeLast();
        });
        dataVersion.value++;
        await tester.pump();
        swDelete.stop();
        final deleteRowsBuilt = rowsBuilt;

        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);

        debugPrint(
          'LIST_BENCHMARK_$groupCount '
          'init_us=${swInit.elapsedMicroseconds} init_rows=$initRowsBuilt '
          'edit_us=${swEdit.elapsedMicroseconds} edit_rows=$editRowsBuilt '
          'reorder_us=${swReorder.elapsedMicroseconds} reorder_rows=$reorderRowsBuilt '
          'add_us=${swAdd.elapsedMicroseconds} add_rows=$addRowsBuilt '
          'delete_us=${swDelete.elapsedMicroseconds} delete_rows=$deleteRowsBuilt',
        );
      },
    );
  }
}
