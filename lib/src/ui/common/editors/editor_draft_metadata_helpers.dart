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

import 'dart:convert';

import '../../../data/utils/json_data.dart';

/// Zero-allocation enum lookup by [Enum.name]. Returns `null` when [raw] is
/// not a matching string.
T? enumByName<T extends Enum>(List<T> values, Object? raw) {
  if (raw is! String) return null;
  for (final value in values) {
    if (value.name == raw) return value;
  }
  return null;
}

/// Trims [raw] when it is a string, returning `null` if blank or non-string.
String? normalizeOptionalText(Object? raw) {
  if (raw is! String) return null;
  final trimmed = raw.trim();
  return trimmed.isEmpty ? null : trimmed;
}

/// Encodes a canonical v1 editor draft envelope JSON string.
String encodeDraftEnvelopeJson({
  required String base,
  required Map<String, dynamic> details,
  required Map<String, dynamic> form,
}) {
  return jsonEncode({
    'v': 1,
    'base': base,
    'items': {'details': details, 'form': form},
  });
}

/// Reads a string from [raw] at [key], returning [fallback] when missing or
/// wrong type.
String jsonString(Map raw, String key, [String fallback = '']) {
  final value = raw[key];
  return value is String ? value : fallback;
}

/// Reads a bool from [raw] at [key], returning [fallback] when missing or
/// wrong type.
bool jsonBool(Map raw, String key, [bool fallback = false]) {
  final value = raw[key];
  return value is bool ? value : fallback;
}

/// Reads an int from [raw] at [key], returning `null` when missing or wrong
/// type.
int? jsonInt(Map raw, String key) {
  final value = raw[key];
  return value is int ? value : null;
}

/// Parses a JSON map into [PictureData], returning `null` if [raw] is absent,
/// not a map, or contains invalid fields/storage enum values.
PictureData? jsonPictureData(Object? raw) {
  if (raw is! Map) return null;
  try {
    return PictureData.fromMap(Map<String, dynamic>.from(raw));
  } catch (_) {
    return null;
  }
}

/// Parses a JSON list of enum names into a typed [Set], ignoring unknown or
/// non-string entries.
Set<T> jsonEnumSet<T extends Enum>(List<T> values, Object? raw) {
  if (raw is! List) return <T>{};
  return <T>{for (final item in raw) ?enumByName(values, item)};
}

/// Validates that [requestedScope] matches `<kind>:new:<token>`. Returns a
/// fresh timestamp-backed creation scope when missing or malformed so create
/// routes cannot overwrite or delete `:edit:` or foreign-kind drafts.
String resolveNewDraftScope({
  required String kind,
  required String? requestedScope,
}) {
  final prefix = '$kind:new:';
  final trimmed = requestedScope?.trim();
  if (trimmed != null &&
      trimmed.startsWith(prefix) &&
      trimmed.length > prefix.length) {
    return trimmed;
  }
  return '$prefix${DateTime.now().microsecondsSinceEpoch}';
}
