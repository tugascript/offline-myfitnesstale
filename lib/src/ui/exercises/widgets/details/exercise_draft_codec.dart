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

import '../../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/exercise_details.dart';
import '../../../../data/utils/json_data.dart';
import '../../../common/editors/editor_draft_metadata_helpers.dart';

final class ExerciseDraftSnapshot extends Equatable {
  final ExerciseType type;
  final String name;
  final String description;
  final String videoUrl;
  final PictureData? picture;
  final MuscleGroup? muscleGroup;
  final Set<Muscle> primaryMuscles;
  final Set<Muscle> secondaryMuscles;
  final Set<int> equipmentIds;
  final Difficulty? difficulty;
  final ExerciseWeightProgress weightProgress;
  final CardioBaseMode cardioBaseMode;
  final CardioUnitType cardioUnitType;
  final String cardioUnit;
  final bool isFavorite;

  const ExerciseDraftSnapshot({
    required this.type,
    required this.name,
    required this.description,
    required this.videoUrl,
    this.picture,
    required this.muscleGroup,
    required this.primaryMuscles,
    required this.secondaryMuscles,
    required this.equipmentIds,
    required this.difficulty,
    required this.weightProgress,
    required this.cardioBaseMode,
    required this.cardioUnitType,
    required this.cardioUnit,
    required this.isFavorite,
  });

  factory ExerciseDraftSnapshot.empty({
    ExerciseType type = ExerciseType.strength,
  }) {
    return ExerciseDraftSnapshot(
      type: type,
      name: '',
      description: '',
      videoUrl: '',
      picture: null,
      muscleGroup: null,
      primaryMuscles: const {},
      secondaryMuscles: const {},
      equipmentIds: const {},
      difficulty: null,
      weightProgress: ExerciseWeightProgress.positive,
      cardioBaseMode: CardioBaseMode.time,
      cardioUnitType: CardioUnitType.distance,
      cardioUnit: '',
      isFavorite: false,
    );
  }

  factory ExerciseDraftSnapshot.fromExercise(ExerciseDto exercise) {
    final strengthDetails = exercise.getDetails<StrengthExerciseDetails>();
    final cardioDetails = exercise.getDetails<CardioExerciseDetails>();

    return ExerciseDraftSnapshot(
      type: exercise.type,
      name: exercise.name,
      description: exercise.description,
      videoUrl: exercise.video?.platform == VideoPlatform.youtube
          ? exercise.video!.uri
          : '',
      picture: exercise.picture != null
          ? PictureData(
              storage: exercise.picture!.storage,
              uri: exercise.picture!.uri,
            )
          : null,
      muscleGroup: strengthDetails?.muscleGroup,
      primaryMuscles: strengthDetails?.muscles.primary ?? const {},
      secondaryMuscles: strengthDetails?.muscles.secondary ?? const {},
      equipmentIds: exercise.equipments?.map((e) => e.id).toSet() ?? const {},
      difficulty: exercise.difficulty,
      weightProgress:
          strengthDetails?.weightProgress ?? ExerciseWeightProgress.positive,
      cardioBaseMode: cardioDetails?.defaultMode ?? CardioBaseMode.time,
      cardioUnitType: cardioDetails?.unitType ?? CardioUnitType.distance,
      cardioUnit: cardioDetails?.unit ?? '',
      isFavorite: exercise.isFavorite,
    );
  }

  Map<String, dynamic> toJson() {
    final sortedPrimary = primaryMuscles.map((m) => m.name).toList()..sort();
    final sortedSecondary = secondaryMuscles.map((m) => m.name).toList()
      ..sort();
    final sortedEquipmentIds = equipmentIds.toList()..sort();

    return {
      'type': type.name,
      'name': name,
      'description': description,
      'videoUrl': videoUrl,
      'picture': picture?.toMap(),
      'muscleGroup': muscleGroup?.name,
      'primaryMuscles': sortedPrimary,
      'secondaryMuscles': sortedSecondary,
      'equipmentIds': sortedEquipmentIds,
      'difficulty': difficulty?.name,
      'weightProgress': weightProgress.name,
      'cardioBaseMode': cardioBaseMode.name,
      'cardioUnitType': cardioUnitType.name,
      'cardioUnit': cardioUnit,
      'isFavorite': isFavorite,
    };
  }

  String baseFingerprint() => jsonEncode(toJson());

  String encodeDraftEnvelope({required String base}) => encodeDraftEnvelopeJson(
    base: base,
    details: {
      'name': name.trim(),
      'difficulty': difficulty?.name,
      'exerciseType': type.name,
    },
    form: toJson(),
  );

  static ExerciseDraftSnapshot? fromJson(Map<String, dynamic> json) {
    final type = enumByName(ExerciseType.values, json['type']);
    if (type == null) {
      return null;
    }

    Set<int> parseIds(Object? raw) {
      if (raw is! List) return const {};
      return {
        for (final item in raw)
          if (item is int) item,
      };
    }

    PictureData? parsePicture(Object? raw) {
      if (raw is Map<String, dynamic>) {
        return PictureData.fromMap(raw);
      }
      if (raw is Map) {
        return PictureData.fromMap(Map<String, dynamic>.from(raw));
      }
      return null;
    }

    return ExerciseDraftSnapshot(
      type: type,
      name: jsonString(json, 'name'),
      description: jsonString(json, 'description'),
      videoUrl: jsonString(json, 'videoUrl'),
      picture: parsePicture(json['picture']),
      muscleGroup: enumByName(MuscleGroup.values, json['muscleGroup']),
      primaryMuscles: jsonEnumSet(Muscle.values, json['primaryMuscles']),
      secondaryMuscles: jsonEnumSet(Muscle.values, json['secondaryMuscles']),
      equipmentIds: parseIds(json['equipmentIds']),
      difficulty: enumByName(Difficulty.values, json['difficulty']),
      weightProgress:
          enumByName(ExerciseWeightProgress.values, json['weightProgress']) ??
          ExerciseWeightProgress.positive,
      cardioBaseMode:
          enumByName(CardioBaseMode.values, json['cardioBaseMode']) ??
          CardioBaseMode.time,
      cardioUnitType:
          enumByName(CardioUnitType.values, json['cardioUnitType']) ??
          CardioUnitType.distance,
      cardioUnit: jsonString(json, 'cardioUnit'),
      isFavorite: jsonBool(json, 'isFavorite'),
    );
  }

  @override
  List<Object?> get props => [
    type,
    name,
    description,
    videoUrl,
    picture,
    muscleGroup,
    primaryMuscles,
    secondaryMuscles,
    equipmentIds,
    difficulty,
    weightProgress,
    cardioBaseMode,
    cardioUnitType,
    cardioUnit,
    isFavorite,
  ];
}
