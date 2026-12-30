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
  test('maps all 52 seeded equipment items to exact blueprint SVGs with zero generic fallbacks', () {
    final raw = File('assets/seeds/equipment.json').readAsStringSync();
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final items = (json['items'] as List<dynamic>).cast<Map<String, dynamic>>();
    expect(items.length, 52);

    final expected = <String, String>{
      'Barbell': 'assets/svgs/equipment/barbell.svg',
      'EZ Bar': 'assets/svgs/equipment/barbell.svg',
      'Trap Bar': 'assets/svgs/equipment/barbell.svg',
      'Dumbbells': 'assets/svgs/equipment/dumbbell.svg',
      'Kettlebell': 'assets/svgs/equipment/kettlebell.svg',
      'Bench': 'assets/svgs/equipment/bench.svg',
      'Incline Bench': 'assets/svgs/equipment/bench.svg',
      'Decline Bench': 'assets/svgs/equipment/bench.svg',
      'Preacher Curl Bench': 'assets/svgs/equipment/bench.svg',
      'Back Extension Bench': 'assets/svgs/equipment/bench.svg',
      'Power Rack': 'assets/svgs/equipment/rack.svg',
      'Smith Machine': 'assets/svgs/equipment/rack.svg',
      'Cable': 'assets/svgs/equipment/cable.svg',
      'D-Handle': 'assets/svgs/equipment/cable.svg',
      'Straight Bar': 'assets/svgs/equipment/cable.svg',
      'Triceps Rope Attachment': 'assets/svgs/equipment/cable.svg',
      'EZ Bar Attachment': 'assets/svgs/equipment/cable.svg',
      'Lat Pulldown Bar': 'assets/svgs/equipment/cable.svg',
      'Wide Lat Bar': 'assets/svgs/equipment/cable.svg',
      'Double D-Handle': 'assets/svgs/equipment/cable.svg',
      'Ankle Strap': 'assets/svgs/equipment/cable.svg',
      'Machine': 'assets/svgs/equipment/machine.svg',
      'Leg Press Machine': 'assets/svgs/equipment/machine.svg',
      'Hack Squat Machine': 'assets/svgs/equipment/machine.svg',
      'Leg Extension Machine': 'assets/svgs/equipment/machine.svg',
      'Leg Curl Machine': 'assets/svgs/equipment/machine.svg',
      'Pec Deck Machine': 'assets/svgs/equipment/machine.svg',
      'Chest Press Machine': 'assets/svgs/equipment/machine.svg',
      'Shoulder Press Machine': 'assets/svgs/equipment/machine.svg',
      'Lat Pulldown Machine': 'assets/svgs/equipment/machine.svg',
      'Assisted Pull-up/Dip Machine': 'assets/svgs/equipment/machine.svg',
      'Calf Raise Machine': 'assets/svgs/equipment/machine.svg',
      'Ab Crunch Machine': 'assets/svgs/equipment/machine.svg',
      'Pull-up Bar': 'assets/svgs/equipment/pullup_bar.svg',
      'Dip Station': 'assets/svgs/equipment/pullup_bar.svg',
      'Resistance Band': 'assets/svgs/equipment/band.svg',
      'TRX': 'assets/svgs/equipment/band.svg',
      'Stepper': 'assets/svgs/equipment/cardio_machine.svg',
      'Treadmill': 'assets/svgs/equipment/cardio_machine.svg',
      'Rowing Machine': 'assets/svgs/equipment/cardio_machine.svg',
      'Bicycle': 'assets/svgs/equipment/cardio_machine.svg',
      'Stationary Bike': 'assets/svgs/equipment/cardio_machine.svg',
      'Jump Rope': 'assets/svgs/equipment/cardio_machine.svg',
      'StairMaster': 'assets/svgs/equipment/cardio_machine.svg',
      'Elliptical': 'assets/svgs/equipment/cardio_machine.svg',
      'Medicine Ball': 'assets/svgs/equipment/ball_roller.svg',
      'Plyo Box': 'assets/svgs/equipment/ball_roller.svg',
      'Ab Wheel': 'assets/svgs/equipment/ball_roller.svg',
      'Foam Roller': 'assets/svgs/equipment/ball_roller.svg',
      'Plate': 'assets/svgs/equipment/plate_belt.svg',
      'Weight Belt': 'assets/svgs/equipment/plate_belt.svg',
      'Bodyweight': 'assets/svgs/equipment/bodyweight.svg',
    };

    final usedAssets = <String>{};
    for (final item in items) {
      final name = item['name'] as String;
      final resolved = EquipmentSvgResolver.resolveAssetPath(name);
      expect(
        resolved,
        expected[name],
        reason: 'Unexpected equipment SVG for "$name"',
      );
      expect(File(resolved).existsSync(), isTrue, reason: 'Missing $resolved');
      expect(resolved, isNot(EquipmentSvgResolver.genericAssetPath));
      usedAssets.add(resolved);
    }
    expect(usedAssets.length, 13);
  });

  test('handles plurals, hyphens, collisions, and unknown custom names', () {
    expect(
      EquipmentSvgResolver.resolveAssetPath('EZ-Bar'),
      'assets/svgs/equipment/barbell.svg',
    );
    expect(
      EquipmentSvgResolver.resolveAssetPath('Medicine Balls'),
      'assets/svgs/equipment/ball_roller.svg',
    );
    expect(
      EquipmentSvgResolver.resolveAssetPath('Double D-Handles'),
      'assets/svgs/equipment/cable.svg',
    );
    expect(
      EquipmentSvgResolver.resolveAssetPath('Straight Bars'),
      'assets/svgs/equipment/cable.svg',
    );
    expect(
      EquipmentSvgResolver.resolveAssetPath('Racks'),
      'assets/svgs/equipment/rack.svg',
    );
    expect(
      EquipmentSvgResolver.resolveAssetPath('Rower'),
      'assets/svgs/equipment/cardio_machine.svg',
    );
    expect(
      EquipmentSvgResolver.resolveAssetPath('Airbike'),
      'assets/svgs/equipment/cardio_machine.svg',
    );
    expect(
      EquipmentSvgResolver.resolveAssetPath('Unknown Custom Gizmo'),
      EquipmentSvgResolver.genericAssetPath,
    );
  });
}
