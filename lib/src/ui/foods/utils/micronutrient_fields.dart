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

import '../../../data/utils/json_data.dart';

final class MicronutrientFieldSpec {
  final String key;
  final String label;
  final String unit;
  final int? Function(Micronutrients micros) getValue;

  const MicronutrientFieldSpec({
    required this.key,
    required this.label,
    required this.unit,
    required this.getValue,
  });

  String get inputLabel => '$label ($unit)';
}

final List<MicronutrientFieldSpec> micronutrientFieldSpecs = [
  MicronutrientFieldSpec(
    key: 'potassium_mg',
    label: 'Potassium',
    unit: 'mg',
    getValue: (m) => m.potassiumMg,
  ),
  MicronutrientFieldSpec(
    key: 'magnesium_mg',
    label: 'Magnesium',
    unit: 'mg',
    getValue: (m) => m.magnesiumMg,
  ),
  MicronutrientFieldSpec(
    key: 'calcium_mg',
    label: 'Calcium',
    unit: 'mg',
    getValue: (m) => m.calciumMg,
  ),
  MicronutrientFieldSpec(
    key: 'iron_mg',
    label: 'Iron',
    unit: 'mg',
    getValue: (m) => m.ironMg,
  ),
  MicronutrientFieldSpec(
    key: 'zinc_mg',
    label: 'Zinc',
    unit: 'mg',
    getValue: (m) => m.zincMg,
  ),
  MicronutrientFieldSpec(
    key: 'vitamin_a_mcg',
    label: 'Vitamin A',
    unit: 'mcg',
    getValue: (m) => m.vitaminAMcg,
  ),
  MicronutrientFieldSpec(
    key: 'vitamin_c_mg',
    label: 'Vitamin C',
    unit: 'mg',
    getValue: (m) => m.vitaminCMg,
  ),
  MicronutrientFieldSpec(
    key: 'vitamin_d_iu',
    label: 'Vitamin D',
    unit: 'IU',
    getValue: (m) => m.vitaminDIu,
  ),
  MicronutrientFieldSpec(
    key: 'vitamin_e_mg',
    label: 'Vitamin E',
    unit: 'mg',
    getValue: (m) => m.vitaminEMg,
  ),
  MicronutrientFieldSpec(
    key: 'vitamin_k_mcg',
    label: 'Vitamin K',
    unit: 'mcg',
    getValue: (m) => m.vitaminKMcg,
  ),
  MicronutrientFieldSpec(
    key: 'vitamin_b6_mg',
    label: 'Vitamin B6',
    unit: 'mg',
    getValue: (m) => m.vitaminB6Mg,
  ),
  MicronutrientFieldSpec(
    key: 'vitamin_b12_mcg',
    label: 'Vitamin B12',
    unit: 'mcg',
    getValue: (m) => m.vitaminB12Mcg,
  ),
];
