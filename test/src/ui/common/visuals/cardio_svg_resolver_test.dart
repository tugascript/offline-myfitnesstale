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
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';

void main() {
  test('maps all 7 seeded cardio exercises to exact blueprint SVGs', () {
    final raw = File('assets/seeds/exercises.json').readAsStringSync();
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final items = (json['items'] as List<dynamic>).cast<Map<String, dynamic>>();
    final cardio = items
        .where((x) => (x['type'] as String?) == 'cardio')
        .map((x) => x['name'] as String)
        .toList();
    expect(cardio.length, 7);

    const expected = <String, String>{
      'Running': 'assets/svgs/cardio/running.svg',
      'Treadmill': 'assets/svgs/cardio/running.svg',
      'Rowing Machine': 'assets/svgs/cardio/rowing.svg',
      'Cycling': 'assets/svgs/cardio/cycling.svg',
      'Indoor Cycling': 'assets/svgs/cardio/cycling.svg',
      'Skipping': 'assets/svgs/cardio/jump_rope.svg',
      'Stair Master': 'assets/svgs/cardio/stair_climber.svg',
    };

    for (final name in cardio) {
      final resolved = CardioSvgResolver.resolveAssetPath(name);
      expect(resolved, expected[name], reason: 'Unexpected SVG for "$name"');
      expect(File(resolved).existsSync(), isTrue);
    }
  });

  test(
    'prioritizes modality over sprint modifier and avoids false positives',
    () {
      expect(
        CardioSvgResolver.resolveAssetPath('Rowing 500m Sprint Intervals'),
        'assets/svgs/cardio/rowing.svg',
      );
      expect(
        CardioSvgResolver.resolveAssetPath('Zone 2 Easy Run'),
        'assets/svgs/cardio/running.svg',
      );
      expect(
        CardioSvgResolver.resolveAssetPath('5K Tempo Run'),
        'assets/svgs/cardio/running.svg',
      );
      expect(
        CardioSvgResolver.resolveAssetPath('Airbike Tabata'),
        'assets/svgs/cardio/cycling.svg',
      );
      expect(
        CardioSvgResolver.resolveAssetPath('Jump-Ropes'),
        'assets/svgs/cardio/jump_rope.svg',
      );
      expect(
        CardioSvgResolver.resolveAssetPath('Step Up'),
        CardioSvgResolver.genericAssetPath,
      );
      expect(
        CardioSvgResolver.resolveAssetPath('Weighted Crunch'),
        CardioSvgResolver.genericAssetPath,
      );
      expect(
        CardioSvgResolver.resolveAssetPath('Rowdy Circuit'),
        CardioSvgResolver.genericAssetPath,
      );
    },
  );
}
