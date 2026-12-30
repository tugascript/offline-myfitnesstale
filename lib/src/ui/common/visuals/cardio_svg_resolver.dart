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

import 'keyword_svg_resolver.dart';

/// Deterministic keyword resolver mapping cardio exercise and workout names to
/// blueprint SVGs under `assets/svgs/cardio/`.
///
/// Modality rules are ordered before generic effort modifiers like `sprint`
/// so e.g. "Rowing 500m Sprint Intervals" resolves to `rowing.svg`.
abstract final class CardioSvgResolver {
  static const String genericAssetPath =
      'assets/svgs/cardio/cardio_generic.svg';

  static final KeywordSvgResolver _resolver = KeywordSvgResolver(
    genericAssetPath: genericAssetPath,
    rules: const [
      (r'\brow(?:er|ing|s)?\b', 'assets/svgs/cardio/rowing.svg'),
      (
        r'\bcycl|\bbicycl|\bbike|\bair\s*bike|\bspin',
        'assets/svgs/cardio/cycling.svg',
      ),
      (r'\bskip|\bjump[\s-]?ropes?\b', 'assets/svgs/cardio/jump_rope.svg'),
      (r'\bstair', 'assets/svgs/cardio/stair_climber.svg'),
      (
        r'\brun(?:ning|ner|s)?\b|\btreadmills?\b|\bjog|\bsprint',
        'assets/svgs/cardio/running.svg',
      ),
    ],
  );

  static String resolveAssetPath(String name) => _resolver.resolve(name);
}
