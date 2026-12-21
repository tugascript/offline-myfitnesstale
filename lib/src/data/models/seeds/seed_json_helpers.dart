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

import '../../utils/json_data.dart';

/// Parses [raw] strictly against [values], throwing [FormatException] instead
/// of falling back to a default enum member.
T parseStrictEnum<T extends Enum>(
  Iterable<T> values,
  Object? raw,
  String field,
  Object Function(T) valueOf,
) {
  for (final candidate in values) {
    if (valueOf(candidate) == raw) return candidate;
  }
  throw FormatException('Invalid value "$raw" for seed field "$field"');
}

/// Parses a required positive integer `version` field from a seed bundle JSON.
int parsePositiveVersion(Map<String, dynamic> json) {
  final raw = json['version'];
  if (raw is! int || raw < 1) {
    throw FormatException('Invalid seed bundle version "$raw"; expected >= 1');
  }
  return raw;
}

const Set<String> _knownMicronutrientKeys = {
  'potassium_mg',
  'magnesium_mg',
  'calcium_mg',
  'iron_mg',
  'zinc_mg',
  'vitamin_a_mcg',
  'vitamin_c_mg',
  'vitamin_d_iu',
  'vitamin_e_mg',
  'vitamin_k_mcg',
  'vitamin_b6_mg',
  'vitamin_b12_mcg',
};

/// Parses a seed `micros` object strictly: every key must be a known
/// micronutrient and every value must be a positive integer.
Micronutrients? parseStrictMicronutrients(Map<String, dynamic> raw) {
  final validated = <String, Object?>{};
  for (final entry in raw.entries) {
    if (!_knownMicronutrientKeys.contains(entry.key)) {
      throw FormatException('Unknown micronutrient key "${entry.key}"');
    }
    final value = entry.value;
    if (value is! int || value <= 0) {
      throw FormatException(
        'Invalid micronutrient value "$value" for "${entry.key}"; expected positive int',
      );
    }
    validated[entry.key] = value;
  }
  return Micronutrients.fromMap(validated).nonEmptyOrNull;
}
