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

import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/utils/enums.dart';
import '../../../data/utils/json_data.dart';
import '../../core/design_system/design_system.dart';

class MusclesSvgLoader extends SvgAssetLoader {
  static const String defaultAssetPath = 'assets/svgs/muscles.svg';
  static const String frontBackAssetPath = 'assets/svgs/muscles-front-back.svg';
  static const Color defaultPrimaryColor = kPrimaryOrange900;
  static const Color defaultSecondaryColor = kPrimaryOrange200;

  static final Expando<Map<String, Future<ByteData>>> _rawBytesCache =
      Expando<Map<String, Future<ByteData>>>('MusclesSvgRawBytesCache');

  static const Map<Muscle, Set<String>> muscleToSvgRegionIds = {
    Muscle.chest: {'chest'},
    Muscle.upperChest: {'chest'},
    Muscle.lowerChest: {'chest'},
    Muscle.innerChest: {'chest'},
    Muscle.shoulders: {'front_delts', 'rear_delts'},
    Muscle.frontDelts: {'front_delts'},
    Muscle.sideDelts: {'front_delts'},
    Muscle.rearDelts: {'rear_delts'},
    Muscle.triceps: {'triceps'},
    Muscle.neck: {'neck'},
    Muscle.trapezius: {'trapezius'},
    Muscle.upperTrapezius: {'trapezius'},
    Muscle.middleTrapezius: {'trapezius'},
    Muscle.lowerTrapezius: {'trapezius'},
    Muscle.rhomboids: {'trapezius'},
    Muscle.lats: {'lats'},
    Muscle.biceps: {'biceps'},
    Muscle.brachialis: {'biceps'},
    Muscle.forearms: {'forearms'},
    Muscle.quadriceps: {'quadriceps'},
    Muscle.hamstrings: {'hamstrings'},
    Muscle.glutes: {'glutes'},
    Muscle.calves: {'calves'},
    Muscle.tibialis: {'tibialis'},
    Muscle.adductors: {'adductors'},
    Muscle.abdominals: {'upper_abs', 'lower_abs'},
    Muscle.upperAbs: {'upper_abs'},
    Muscle.lowerAbs: {'lower_abs'},
    Muscle.obliques: {'obliques'},
    Muscle.lowerBack: {'lower_back'},
  };

  static const Map<String, int> _regionBitById = {
    'chest': 1 << 0,
    'front_delts': 1 << 1,
    'rear_delts': 1 << 2,
    'triceps': 1 << 3,
    'neck': 1 << 4,
    'trapezius': 1 << 5,
    'lats': 1 << 6,
    'biceps': 1 << 7,
    'forearms': 1 << 8,
    'quadriceps': 1 << 9,
    'hamstrings': 1 << 10,
    'glutes': 1 << 11,
    'calves': 1 << 12,
    'tibialis': 1 << 13,
    'adductors': 1 << 14,
    'upper_abs': 1 << 15,
    'lower_abs': 1 << 16,
    'obliques': 1 << 17,
    'lower_back': 1 << 18,
  };

  static int _maskFor(Set<Muscle> muscles) {
    var mask = 0;
    for (final muscle in muscles) {
      final regions = muscleToSvgRegionIds[muscle];
      if (regions == null) continue;
      for (final regionId in regions) {
        mask |= _regionBitById[regionId] ?? 0;
      }
    }
    return mask;
  }

  final TargetMuscles muscles;
  final int primaryMask;
  final int secondaryMask;
  final Color primaryColor;
  final Color secondaryColor;
  final Color? neutralMuscleColor;
  final Color? outlineColor;

  MusclesSvgLoader._({
    required this.muscles,
    required this.primaryMask,
    required this.secondaryMask,
    required this.primaryColor,
    required this.secondaryColor,
    this.neutralMuscleColor,
    this.outlineColor,
    required String assetName,
    super.assetBundle,
    super.packageName,
  }) : super(
         assetName,
         colorMapper: _MusclesColorMapper(
           primaryMask: primaryMask,
           secondaryMask: secondaryMask,
           primaryColor: primaryColor,
           secondaryColor: secondaryColor,
           neutralMuscleColor: neutralMuscleColor,
           outlineColor: outlineColor,
         ),
       );

  factory MusclesSvgLoader({
    required TargetMuscles muscles,
    Color primaryColor = defaultPrimaryColor,
    Color secondaryColor = defaultSecondaryColor,
    Color? neutralMuscleColor,
    Color? outlineColor,
    String assetName = defaultAssetPath,
    AssetBundle? assetBundle,
    String? packageName,
  }) {
    final primaryMask = _maskFor(muscles.primary);
    final secondaryMask = _maskFor(muscles.secondary) & ~primaryMask;
    return MusclesSvgLoader._(
      muscles: muscles,
      primaryMask: primaryMask,
      secondaryMask: secondaryMask,
      primaryColor: primaryColor,
      secondaryColor: secondaryColor,
      neutralMuscleColor: neutralMuscleColor,
      outlineColor: outlineColor,
      assetName: assetName,
      assetBundle: assetBundle,
      packageName: packageName,
    );
  }

  @override
  Future<ByteData?> prepareMessage(BuildContext? context) {
    final bundle =
        assetBundle ??
        (context != null ? DefaultAssetBundle.of(context) : rootBundle);
    final key = packageName == null
        ? assetName
        : 'packages/$packageName/$assetName';
    final bundleCache = _rawBytesCache[bundle] ??= <String, Future<ByteData>>{};
    return bundleCache.putIfAbsent(key, () {
      final future = bundle.load(key);
      future.catchError((Object _) {
        bundleCache.remove(key);
        return ByteData(0);
      });
      return future;
    });
  }
}

@immutable
final class _MusclesColorMapper extends ColorMapper {
  final int primaryMask;
  final int secondaryMask;
  final Color primaryColor;
  final Color secondaryColor;
  final Color? neutralMuscleColor;
  final Color? outlineColor;

  const _MusclesColorMapper({
    required this.primaryMask,
    required this.secondaryMask,
    required this.primaryColor,
    required this.secondaryColor,
    this.neutralMuscleColor,
    this.outlineColor,
  });

  @override
  Color substitute(
    String? id,
    String elementName,
    String attributeName,
    Color color,
  ) {
    if (id == null) {
      if (outlineColor != null &&
          (attributeName == 'stroke' || attributeName == 'fill')) {
        return outlineColor!;
      }
      return color;
    }
    if (attributeName != 'fill') return color;
    final bit = MusclesSvgLoader._regionBitById[id];
    if (bit == null) return color;
    if ((primaryMask & bit) != 0) return primaryColor;
    if ((secondaryMask & bit) != 0) return secondaryColor;
    return neutralMuscleColor ?? color;
  }

  @override
  bool operator ==(Object other) =>
      other is _MusclesColorMapper &&
      other.primaryMask == primaryMask &&
      other.secondaryMask == secondaryMask &&
      other.primaryColor == primaryColor &&
      other.secondaryColor == secondaryColor &&
      other.neutralMuscleColor == neutralMuscleColor &&
      other.outlineColor == outlineColor;

  @override
  int get hashCode => Object.hash(
    primaryMask,
    secondaryMask,
    primaryColor,
    secondaryColor,
    neutralMuscleColor,
    outlineColor,
  );
}
