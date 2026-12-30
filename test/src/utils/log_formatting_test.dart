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
import 'package:logging/logging.dart';
import 'package:myfitnesstale/src/utils/log_formatting.dart';

void main() {
  test('formatLogRecord includes level, time, loggerName, and message', () {
    final record = LogRecord(Level.INFO, 'Database opened', 'Database');
    final formatted = formatLogRecord(record);

    expect(formatted, 'INFO: ${record.time}: Database: Database opened');
  });

  test('formatLogRecord appends error and stackTrace when present', () {
    final error = StateError('boom');
    final stackTrace = StackTrace.fromString('#0 foo (package:app/foo.dart:1)');
    final record = LogRecord(
      Level.SEVERE,
      'Migration failed',
      'Database',
      error,
      stackTrace,
    );
    final formatted = formatLogRecord(record);

    expect(
      formatted,
      contains('SEVERE: ${record.time}: Database: Migration failed'),
    );
    expect(formatted, contains('\nError: Bad state: boom'));
    expect(formatted, contains('\n#0 foo (package:app/foo.dart:1)'));
  });
}
