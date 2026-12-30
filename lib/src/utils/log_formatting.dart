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

import 'package:logging/logging.dart';

/// Formats a [LogRecord] including attached [LogRecord.error] and
/// [LogRecord.stackTrace] so diagnostic details are never silently dropped.
String formatLogRecord(LogRecord record) {
  final base =
      '${record.level.name}: ${record.time}: ${record.loggerName}: ${record.message}';
  final error = record.error;
  final stackTrace = record.stackTrace;
  if (error == null && stackTrace == null) {
    return base;
  }
  final buffer = StringBuffer(base);
  if (error != null) {
    buffer
      ..write('\nError: ')
      ..write(error);
  }
  if (stackTrace != null) {
    buffer
      ..write('\n')
      ..write(stackTrace);
  }
  return buffer.toString();
}
