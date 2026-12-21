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
import 'package:myfitnesstale/main.dart' as app_main;
import 'package:myfitnesstale/src/data/services/backup/backup_background_entrypoint.dart'
    as entrypoint;

void main() {
  test('main.dart exports runScheduledBackupEntrypoint for AOT builds', () {
    expect(
      identical(
        app_main.runScheduledBackupEntrypoint,
        entrypoint.runScheduledBackupEntrypoint,
      ),
      isTrue,
    );
  });
}
