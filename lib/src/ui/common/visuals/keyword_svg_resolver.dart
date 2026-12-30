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

/// Internal ordered, case-insensitive keyword-to-SVG resolver helper shared
/// by `CardioSvgResolver` and `EquipmentSvgResolver`.
final class KeywordSvgResolver {
  final String genericAssetPath;
  final List<(RegExp, String)> _rules;

  KeywordSvgResolver({
    required this.genericAssetPath,
    required List<(String, String)> rules,
  }) : _rules = [
         for (final (pattern, assetPath) in rules)
           (RegExp(pattern, caseSensitive: false), assetPath),
       ];

  String resolve(String name) {
    for (final (pattern, assetPath) in _rules) {
      if (pattern.hasMatch(name)) {
        return assetPath;
      }
    }
    return genericAssetPath;
  }
}
