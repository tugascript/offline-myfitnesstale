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
    int dataVersion = 0;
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
            child: const Text('Body'),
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
      hostSetState(() {
        dataVersion++;
        rows = _buildSampleRows(dataVersion);
      });
      await tester.pump();
    }
    swRow.stop();
    expect(buildItemsCallCount, callsAfterWarmup + 50);

    final swNoop = Stopwatch()..start();
    for (int i = 0; i < 50; i++) {
      hostSetState(() => noopCounter++);
      await tester.pump();
    }
    swNoop.stop();
    expect(buildItemsCallCount, callsAfterWarmup + 50);

    // Flush any pending debounce timer before teardown
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);

    debugPrint(
      'WORKSPACE_BENCHMARK '
      'workspace_init_us=${_medianMicros(initSamples)} '
      'workspace_metadata_edit_us=${swMeta.elapsedMicroseconds} '
      'workspace_row_edit_us=${swRow.elapsedMicroseconds} '
      'workspace_noop_rebuild_us=${swNoop.elapsedMicroseconds}',
    );
  });
}
