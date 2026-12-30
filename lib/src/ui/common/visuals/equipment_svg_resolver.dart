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

/// Deterministic keyword resolver mapping equipment names to blueprint SVGs
/// under `assets/svgs/equipment/`.
///
/// Covers all 52 seeded items in `assets/seeds/equipment.json` with zero
/// generic fallbacks. Specific categories (cable attachments, cardio machines,
/// racks, machines) precede broader keywords (`bar`, `pull-up`).
abstract final class EquipmentSvgResolver {
  static const String genericAssetPath =
      'assets/svgs/equipment/equipment_generic.svg';

  static final KeywordSvgResolver _resolver = KeywordSvgResolver(
    genericAssetPath: genericAssetPath,
    rules: const [
      (
        r'\battachment|\bd-handles?\b|\bstraight\s+bars?\b|\blat\s+pulldown\s+bar|\bwide\s+lat\s+bar|\bankle\s+strap|\bcable',
        'assets/svgs/equipment/cable.svg',
      ),
      (
        r'\btreadmills?\b|\browing\s+machine|\brower\b|\b(?:bi)?cycl|\b(?:air\s*)?bike|\bjump[\s-]?ropes?\b|\bstair\s*master|\bstepper|\belliptical',
        'assets/svgs/equipment/cardio_machine.svg',
      ),
      (
        r'\bpower\s+rack|\bsmith\s+machine|\bsquat\s+rack|\bracks?\b',
        'assets/svgs/equipment/rack.svg',
      ),
      (
        r'\bmachine|\bleg\s+press|\bhack\s+squat|\bpec\s+deck|\blat\s+pulldown',
        'assets/svgs/equipment/machine.svg',
      ),
      (
        r'\bpull[\s-]?up|\bdip\s+station|\bchin[\s-]?up',
        'assets/svgs/equipment/pullup_bar.svg',
      ),
      (r'\bbench', 'assets/svgs/equipment/bench.svg'),
      (
        r'\bbarbell|\bez[\s-]?bar|\btrap\s+bar',
        'assets/svgs/equipment/barbell.svg',
      ),
      (r'\bdumbbell', 'assets/svgs/equipment/dumbbell.svg'),
      (r'\bkettlebell', 'assets/svgs/equipment/kettlebell.svg'),
      (r'\bband|\btrx\b', 'assets/svgs/equipment/band.svg'),
      (
        r'\bballs?\b|\bfoam\s+roller|\bab\s+wheel|\bplyo\s+box',
        'assets/svgs/equipment/ball_roller.svg',
      ),
      (r'\bplate|\bweight\s+belt', 'assets/svgs/equipment/plate_belt.svg'),
      (r'\bbodyweight', 'assets/svgs/equipment/bodyweight.svg'),
    ],
  );

  static String resolveAssetPath(String name) => _resolver.resolve(name);
}
