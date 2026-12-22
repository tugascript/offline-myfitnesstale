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

import 'package:equatable/equatable.dart';

import '../../../../data/repositories/macros/dtos/macro_tracking_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../common/editors/editor_draft_metadata_helpers.dart';
import '../../../core/utils/converters.dart';
import '../../utils/macro_goal_form_defaults.dart';

final class MacroGoalDayGroupDraftSnapshot extends Equatable {
  final List<DayOfWeek> days;
  final String calories;
  final String protein;
  final String carbs;
  final String fat;
  final String water;
  final bool calculateCaloriesFromMacros;
  final String? preservedName;
  final int? preservedFiber;
  final int? preservedSodium;
  final WeightGoalPhase? preservedPhase;

  const MacroGoalDayGroupDraftSnapshot({
    required this.days,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.water,
    required this.calculateCaloriesFromMacros,
    this.preservedName,
    this.preservedFiber,
    this.preservedSodium,
    this.preservedPhase,
  });

  Map<String, dynamic> toJson() {
    final sortedDays = days.toSet().toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    return {
      'days': [for (final d in sortedDays) d.name],
      'calories': calories,
      'protein': protein,
      'carbs': carbs,
      'fat': fat,
      'water': water,
      'calculateCaloriesFromMacros': calculateCaloriesFromMacros,
      if (preservedName != null) 'preservedName': preservedName,
      if (preservedFiber != null) 'preservedFiber': preservedFiber,
      if (preservedSodium != null) 'preservedSodium': preservedSodium,
      if (preservedPhase != null) 'preservedPhase': preservedPhase!.name,
    };
  }

  static MacroGoalDayGroupDraftSnapshot? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final rawDays = raw['days'];
    final parsedDays = <DayOfWeek>{
      if (rawDays is List)
        for (final item in rawDays) ?enumByName(DayOfWeek.values, item),
    }.toList()..sort((a, b) => a.value.compareTo(b.value));
    return MacroGoalDayGroupDraftSnapshot(
      days: parsedDays,
      calories: raw['calories'] is String ? raw['calories'] as String : '2000',
      protein: raw['protein'] is String ? raw['protein'] as String : '150',
      carbs: raw['carbs'] is String ? raw['carbs'] as String : '200',
      fat: raw['fat'] is String ? raw['fat'] as String : '65',
      water: raw['water'] is String ? raw['water'] as String : '',
      calculateCaloriesFromMacros: raw['calculateCaloriesFromMacros'] is bool
          ? raw['calculateCaloriesFromMacros'] as bool
          : true,
      preservedName: raw['preservedName'] is String
          ? raw['preservedName'] as String
          : null,
      preservedFiber: raw['preservedFiber'] is int
          ? raw['preservedFiber'] as int
          : null,
      preservedSodium: raw['preservedSodium'] is int
          ? raw['preservedSodium'] as int
          : null,
      preservedPhase: enumByName(WeightGoalPhase.values, raw['preservedPhase']),
    );
  }

  @override
  List<Object?> get props => [
    days,
    calories,
    protein,
    carbs,
    fat,
    water,
    calculateCaloriesFromMacros,
    preservedName,
    preservedFiber,
    preservedSodium,
    preservedPhase,
  ];
}

final class MacroGoalDraftSnapshot extends Equatable {
  final MacroGoalType goalType;
  final WeightGoalPhase phase;
  final String name;
  final String calories;
  final String protein;
  final String carbs;
  final String fat;
  final String water;
  final bool calculateCaloriesFromMacros;
  final List<MacroGoalDayGroupDraftSnapshot> dayGroups;

  const MacroGoalDraftSnapshot({
    required this.goalType,
    required this.phase,
    required this.name,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.water,
    required this.calculateCaloriesFromMacros,
    required this.dayGroups,
  });

  factory MacroGoalDraftSnapshot.empty({MacroGoalFormDefaults? defaults}) {
    final protein = defaults?.targetProtein ?? 150;
    final carbs = defaults?.targetCarbs ?? 200;
    final fat = defaults?.targetFat ?? 65;
    final calculatedCalories = Converters.macrosToCalories(
      protein: protein,
      carbs: carbs,
      fats: fat,
    );
    final calories = defaults?.targetCalories ?? calculatedCalories;
    final calcFromMacros = defaults?.targetCalories == null
        ? true
        : calories == calculatedCalories;
    return MacroGoalDraftSnapshot(
      goalType: MacroGoalType.flat,
      phase: defaults?.phase ?? WeightGoalPhase.maintain,
      name: defaults?.name ?? 'Daily Target',
      calories: calories.toString(),
      protein: protein.toString(),
      carbs: carbs.toString(),
      fat: fat.toString(),
      water: defaults?.targetWaterIntakeMl?.toString() ?? '2500',
      calculateCaloriesFromMacros: calcFromMacros,
      dayGroups: const [],
    );
  }

  factory MacroGoalDraftSnapshot.fromGoal(MacroGoalDto goal) {
    final calcFromMacros =
        goal.targetCalories ==
        Converters.macrosToCalories(
          protein: goal.targetProtein,
          carbs: goal.targetCarbs,
          fats: goal.targetFat,
        );
    return MacroGoalDraftSnapshot(
      goalType: goal.goalType,
      phase: goal.phase,
      name: goal.name,
      calories: goal.targetCalories.toString(),
      protein: goal.targetProtein.toString(),
      carbs: goal.targetCarbs.toString(),
      fat: goal.targetFat.toString(),
      water: goal.targetWaterIntakeMl?.toString() ?? '2500',
      calculateCaloriesFromMacros: calcFromMacros,
      dayGroups: [
        if (goal.goalType == MacroGoalType.calorieCycling)
          for (final d in goal.days)
            MacroGoalDayGroupDraftSnapshot(
              days: d.days.toSet().toList()
                ..sort((a, b) => a.value.compareTo(b.value)),
              calories: d.targetCalories.toString(),
              protein: d.targetProtein.toString(),
              carbs: d.targetCarbs.toString(),
              fat: d.targetFat.toString(),
              water: d.targetWaterIntakeMl?.toString() ?? '',
              calculateCaloriesFromMacros:
                  d.targetCalories ==
                  Converters.macrosToCalories(
                    protein: d.targetProtein,
                    carbs: d.targetCarbs,
                    fats: d.targetFat,
                  ),
              preservedName: d.name,
              preservedFiber: d.targetFiber,
              preservedSodium: d.targetSodium,
              preservedPhase: d.phase,
            ),
      ],
    );
  }

  Map<String, dynamic> toJson() => {
    'goalType': goalType.name,
    'phase': phase.name,
    'name': name,
    'calories': calories,
    'protein': protein,
    'carbs': carbs,
    'fat': fat,
    'water': water,
    'calculateCaloriesFromMacros': calculateCaloriesFromMacros,
    'dayGroups': [for (final g in dayGroups) g.toJson()],
  };

  String baseFingerprint() => jsonEncode(toJson());

  String encodeDraftEnvelope({required String base}) => encodeDraftEnvelopeJson(
    base: base,
    details: {'name': name.trim(), 'macroGoalType': goalType.name},
    form: toJson(),
  );

  static MacroGoalDraftSnapshot? fromJson(Map<String, dynamic> json) {
    final goalType =
        enumByName(MacroGoalType.values, json['goalType']) ??
        MacroGoalType.flat;
    final phase =
        enumByName(WeightGoalPhase.values, json['phase']) ??
        WeightGoalPhase.maintain;
    final rawGroups = json['dayGroups'];
    final parsedGroups = <MacroGoalDayGroupDraftSnapshot>[
      if (rawGroups is List)
        for (final item in rawGroups)
          ?MacroGoalDayGroupDraftSnapshot.fromJson(item),
    ];
    return MacroGoalDraftSnapshot(
      goalType: goalType,
      phase: phase,
      name: jsonString(json, 'name', 'Daily Target'),
      calories: jsonString(json, 'calories', '2000'),
      protein: jsonString(json, 'protein', '150'),
      carbs: jsonString(json, 'carbs', '200'),
      fat: jsonString(json, 'fat', '65'),
      water: jsonString(json, 'water', '2500'),
      calculateCaloriesFromMacros: jsonBool(
        json,
        'calculateCaloriesFromMacros',
        true,
      ),
      dayGroups: parsedGroups,
    );
  }

  @override
  List<Object?> get props => [
    goalType,
    phase,
    name,
    calories,
    protein,
    carbs,
    fat,
    water,
    calculateCaloriesFromMacros,
    dayGroups,
  ];
}
