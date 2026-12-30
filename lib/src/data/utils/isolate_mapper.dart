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

import 'dart:async';
import 'dart:isolate';

import 'package:flutter/foundation.dart';

/// Default isolate-decode threshold for JSON-heavy or multi-table models
/// (`Exercise`, `Workout`, `Food`, and their child detail rows).
const int kJsonModelIsolateThreshold = 64;

/// Default isolate-decode threshold for flat or light-JSON models
/// (`Equipment`, `WorkoutPlan`, `Recipe`).
const int kFlatModelIsolateThreshold = 128;

final Object _isolateMapperConfigKey = Object();

final class _IsolateMapperConfig {
  final int? threshold;
  final bool? enabled;

  const _IsolateMapperConfig({this.threshold, this.enabled});
}

/// Runs [body] with a Zone-scoped isolate-mapping override (no mutable global
/// state).
@visibleForTesting
Future<R> runWithIsolateMapperConfig<R>(
  Future<R> Function() body, {
  int? threshold,
  bool? enabled,
}) {
  final config = _IsolateMapperConfig(threshold: threshold, enabled: enabled);
  return runZoned(body, zoneValues: {_isolateMapperConfigKey: config});
}

List<T> _decodeBatch<T>(
  List<Map<String, Object?>> rows,
  T Function(Map<String, dynamic>) fromMap,
) => [for (final row in rows) fromMap(row)];

/// Decodes raw SQLite [rows] using a top-level/static [fromMap] function,
/// offloading execution to a short-lived worker isolate via [Isolate.run] when
/// [rows.length] meets or exceeds the active [threshold].
Future<List<T>> decodeRowsInIsolate<T>(
  List<Map<String, Object?>> rows,
  T Function(Map<String, dynamic>) fromMap, {
  int threshold = kJsonModelIsolateThreshold,
}) async {
  if (rows.isEmpty) {
    return <T>[];
  }
  final override = Zone.current[_isolateMapperConfigKey];
  final config = override is _IsolateMapperConfig ? override : null;
  final enabled = config?.enabled ?? true;
  final effectiveThreshold = config?.threshold ?? threshold;
  if (enabled && rows.length >= effectiveThreshold) {
    return Isolate.run(() => _decodeBatch(rows, fromMap));
  }
  return _decodeBatch(rows, fromMap);
}
