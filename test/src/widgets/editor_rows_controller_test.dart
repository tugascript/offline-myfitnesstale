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
import 'package:myfitnesstale/src/ui/common/editors/editor_rows_controller.dart';

final class _RowItem {
  const _RowItem(this.id, {this.invalid = false});

  final int id;
  final bool invalid;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  EditorRowsController<_RowItem> createController() =>
      EditorRowsController<_RowItem>(
        isInvalid: (item) => item.invalid,
        idOf: (item) => item.id,
      );

  test(
    'replaceAll, add, insertRow, and replaceRows track rows and invalidity',
    () {
      final controller = createController();
      addTearDown(controller.dispose);

      expect(controller.isEmpty, isTrue);
      expect(controller.firstInvalidIndex, isNull);

      controller.replaceAll([
        const _RowItem(1),
        const _RowItem(2, invalid: true),
        const _RowItem(3, invalid: true),
      ]);
      expect(controller.length, 3);
      expect(controller.firstInvalidIndex, 1);
      expect(controller.isRowInvalid(controller.rows[1].value), isTrue);
      expect(controller.isFirstInvalid(controller.rows[1].value), isTrue);
      expect(controller.isFirstInvalid(controller.rows[2].value), isFalse);

      controller.add(const _RowItem(4));
      expect(controller.length, 4);
      expect(controller.lastOrNull?.id, 4);
      expect(controller.dataVersion.value, 0);
      controller.bumpVersion();
      expect(controller.dataVersion.value, 1);

      final inserted = controller.createRow(const _RowItem(0, invalid: true));
      controller.insertRow(0, inserted);
      expect(controller.firstInvalidIndex, 0);
      expect(controller.isFirstInvalid(inserted.value), isTrue);

      controller.replaceRows([controller.rows[1], controller.rows[2]]);
      expect(controller.values.map((e) => e.id).toList(), [1, 2]);
      expect(controller.firstInvalidIndex, 1);
    },
  );

  test('updateRow and markRowChanged notify only affected rows on first-invalid shift', () {
    final controller = createController();
    addTearDown(controller.dispose);

    controller.replaceAll([
      const _RowItem(1),
      const _RowItem(2, invalid: true),
      const _RowItem(3),
    ]);

    final notifications = <int, int>{1: 0, 2: 0, 3: 0};
    for (final row in controller.rows) {
      final id = row.value.id;
      row.addListener(() => notifications[id] = (notifications[id] ?? 0) + 1);
    }

    // Valid edit on row 3 does not affect first invalid (row 2).
    controller.updateRow(controller.rows[2], const _RowItem(3));
    expect(notifications, {1: 0, 2: 0, 3: 1});

    // Making row 1 invalid shifts first-invalid from row 2 to row 1:
    // row 1 and row 2 must be notified, row 3 must not.
    controller.updateRow(controller.rows[0], const _RowItem(1, invalid: true));
    expect(controller.isFirstInvalid(controller.rows[0].value), isTrue);
    expect(notifications, {1: 1, 2: 1, 3: 1});

    // Making row 1 valid again shifts first-invalid back to row 2.
    controller.updateRow(controller.rows[0], const _RowItem(1));
    expect(controller.isFirstInvalid(controller.rows[1].value), isTrue);
    expect(notifications, {1: 2, 2: 2, 3: 1});
  });

  test('dispose cleans up owned notifiers and dataVersion', () {
    final controller = createController();
    controller.replaceAll([const _RowItem(1), const _RowItem(2)]);
    controller.dispose();
    expect(() => controller.dataVersion.addListener(() {}), throwsFlutterError);
  });

  test('discardRow removes ownership so subsequent dispose does not double-dispose', () {
    final controller = createController();
    final discarded = controller.createRow(const _RowItem(99));
    controller.discardRow(discarded);
    expect(() => controller.dispose(), returnsNormally);
  });
}
