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

import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:myfitnesstale/src/utils/nullable.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/equipment_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/exercise_cubit.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/exercise_detail_screen.dart';

class _StubExerciseCubit extends ExerciseCubit {
  _StubExerciseCubit(ExerciseDto exercise)
    : super(exerciseRepository: ExerciseRepository.create()) {
    emit(state.copyWith(selectedExercise: Nullable(exercise)));
  }

  @override
  Future<void> getExercise(int id) async {}
}

void main() {
  late String rawSvg;
  late String rawFrontBackSvg;

  setUpAll(() {
    rawSvg = File(MusclesDiagram.assetPath).readAsStringSync();
    rawFrontBackSvg = File(MusclesDiagram.frontBackAssetPath)
        .readAsStringSync();
  });

  group('MusclesSvgLoader', () {
    test('maps every Muscle enum value to valid path IDs in muscles.svg and muscles-front-back.svg', () {
      for (final muscle in Muscle.values) {
        final regionIds = MusclesSvgLoader.muscleToSvgRegionIds[muscle];
        expect(
          regionIds,
          isNotNull,
          reason: 'Missing mapping for ${muscle.name}',
        );
        expect(regionIds, isNotEmpty);
        for (final id in regionIds!) {
          expect(
            rawSvg,
            contains('id="$id" fill="#616161"'),
            reason:
                'muscles.svg is missing path with id="$id" for ${muscle.name}',
          );
          expect(
            rawFrontBackSvg,
            contains('id="$id" fill="#454545"'),
            reason:
                'muscles-front-back.svg is missing path with id="$id" for ${muscle.name}',
          );
        }
      }
    });

    test('ColorMapper substitutes primary, secondary with precedence, and ignores non-fill/unmapped attributes', () {
      final loader = MusclesSvgLoader(
        muscles: const TargetMuscles(
          primary: {Muscle.upperChest, Muscle.lats},
          secondary: {Muscle.chest, Muscle.triceps, Muscle.frontDelts},
        ),
        packageName: 'my_pkg',
      );
      expect(loader.packageName, 'my_pkg');
      final mapper = loader.colorMapper!;
      const base = Color(0xFF616161);

      expect(
        mapper.substitute('chest', 'path', 'fill', base),
        MusclesDiagram.defaultPrimaryColor,
      );
      expect(
        mapper.substitute('lats', 'path', 'fill', base),
        MusclesDiagram.defaultPrimaryColor,
      );
      expect(
        mapper.substitute('triceps', 'path', 'fill', base),
        MusclesDiagram.defaultSecondaryColor,
      );
      expect(
        mapper.substitute('front_delts', 'path', 'fill', base),
        MusclesDiagram.defaultSecondaryColor,
      );
      expect(mapper.substitute('biceps', 'path', 'fill', base), base);
      expect(mapper.substitute(null, 'path', 'fill', base), base);
      expect(mapper.substitute('chest', 'path', 'stroke', base), base);
      expect(mapper.substitute('unknown_region', 'path', 'fill', base), base);
    });

    test('every Muscle enum highlights its exact mapped regions via ColorMapper and respects cacheKey dimensions', () async {
      const base = Color(0xFF616161);
      for (final muscle in Muscle.values) {
        final expectedRegions = MusclesSvgLoader.muscleToSvgRegionIds[muscle]!;
        final loader = MusclesSvgLoader(
          muscles: TargetMuscles(primary: {muscle}, secondary: const {}),
        );
        final mapper = loader.colorMapper!;
        for (final regionId in expectedRegions) {
          expect(
            mapper.substitute(regionId, 'path', 'fill', base),
            MusclesDiagram.defaultPrimaryColor,
            reason: '${muscle.name} should highlight $regionId',
          );
        }
        expect(
          mapper.substitute('nonexistent', 'path', 'fill', base),
          base,
          reason: '${muscle.name} should ignore unknown regions',
        );
      }

      const muscles = TargetMuscles(
        primary: {Muscle.chest},
        secondary: {Muscle.triceps},
      );
      final baseLoader = MusclesSvgLoader(muscles: muscles);
      final frontBackLoader = MusclesSvgLoader(
        muscles: muscles,
        assetName: MusclesSvgLoader.frontBackAssetPath,
      );
      final pkgLoader = MusclesSvgLoader(muscles: muscles, packageName: 'pkg');
      final primaryColorLoader = MusclesSvgLoader(
        muscles: muscles,
        primaryColor: const Color(0xFF112233),
      );
      final secondaryColorLoader = MusclesSvgLoader(
        muscles: muscles,
        secondaryColor: const Color(0xFF445566),
      );

      expect(baseLoader.cacheKey(null), isNot(frontBackLoader.cacheKey(null)));
      expect(baseLoader.cacheKey(null), isNot(pkgLoader.cacheKey(null)));
      expect(
        baseLoader.cacheKey(null),
        isNot(primaryColorLoader.cacheKey(null)),
      );
      expect(
        baseLoader.cacheKey(null),
        isNot(secondaryColorLoader.cacheKey(null)),
      );
    });

    test('canonicalizes equivalent muscle regions and differentiates distinct ones', () async {
      final chestLoader = MusclesSvgLoader(
        muscles: const TargetMuscles(
          primary: {Muscle.chest},
          secondary: {Muscle.triceps},
        ),
      );
      final upperChestLoader = MusclesSvgLoader(
        muscles: const TargetMuscles(
          primary: {Muscle.upperChest},
          secondary: {Muscle.triceps},
        ),
      );
      final legsLoader = MusclesSvgLoader(
        muscles: const TargetMuscles(
          primary: {Muscle.quadriceps},
          secondary: {Muscle.calves},
        ),
      );

      expect(chestLoader, equals(upperChestLoader));
      expect(chestLoader.cacheKey(null), upperChestLoader.cacheKey(null));
      expect(
        chestLoader.cacheKey(null),
        isNot(equals(legsLoader.cacheKey(null))),
      );

      final chestBytes = await chestLoader.loadBytes(null);
      final legsBytes = await legsLoader.loadBytes(null);

      expect(
        chestBytes.buffer.asUint8List(),
        isNot(equals(legsBytes.buffer.asUint8List())),
      );
    });

    test('compiles restyled muscles-front-back.svg and substitutes neutral/outline colors', () async {
      const muscles = TargetMuscles(
        primary: {Muscle.chest},
        secondary: {Muscle.triceps},
      );
      final defaultLoader = MusclesSvgLoader(
        muscles: muscles,
        assetName: MusclesSvgLoader.frontBackAssetPath,
      );
      final themedLoader = MusclesSvgLoader(
        muscles: muscles,
        assetName: MusclesSvgLoader.frontBackAssetPath,
        primaryColor: AppColorsExtension.dark.musclePrimary,
        secondaryColor: AppColorsExtension.dark.muscleSecondary,
        neutralMuscleColor: AppColorsExtension.dark.muscleNeutral,
        outlineColor: AppColorsExtension.dark.muscleOutline,
      );

      final neutralOnlyLoader = MusclesSvgLoader(
        muscles: muscles,
        assetName: MusclesSvgLoader.frontBackAssetPath,
        neutralMuscleColor: AppColorsExtension.dark.muscleNeutral,
      );
      final outlineOnlyLoader = MusclesSvgLoader(
        muscles: muscles,
        assetName: MusclesSvgLoader.frontBackAssetPath,
        outlineColor: AppColorsExtension.dark.muscleOutline,
      );

      expect(defaultLoader.cacheKey(null), isNot(themedLoader.cacheKey(null)));
      expect(
        defaultLoader.cacheKey(null),
        isNot(neutralOnlyLoader.cacheKey(null)),
      );
      expect(
        defaultLoader.cacheKey(null),
        isNot(outlineOnlyLoader.cacheKey(null)),
      );

      final mapper = themedLoader.colorMapper!;
      expect(
        mapper.substitute('biceps', 'path', 'fill', const Color(0xFF454545)),
        equals(AppColorsExtension.dark.muscleNeutral),
      );
      expect(
        mapper.substitute(null, 'path', 'stroke', const Color(0xFF737373)),
        equals(AppColorsExtension.dark.muscleOutline),
      );
      expect(
        mapper.substitute(null, 'path', 'fill', const Color(0xFF9E9E9E)),
        equals(AppColorsExtension.dark.muscleOutline),
      );

      final defaultBytes = await defaultLoader.loadBytes(null);
      final themedBytes = await themedLoader.loadBytes(null);
      expect(defaultBytes.lengthInBytes, greaterThan(0));
      expect(themedBytes.lengthInBytes, greaterThan(0));
      expect(
        defaultBytes.buffer.asUint8List(),
        isNot(equals(themedBytes.buffer.asUint8List())),
      );
    });
  });

  group('MusclesDiagram & ExerciseDetailScreen widget tests', () {
    testWidgets(
      'renders MusclesDiagram in ExerciseDetailScreen at 320px width and 200% text scaling without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(320, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        const exercise = ExerciseDto(
          id: 1,
          name: 'Incline Barbell Bench Press',
          description: 'Press the barbell upward from an incline bench.',
          details: StrengthExerciseDetails(
            muscleGroup: MuscleGroup.push,
            muscles: TargetMuscles(
              primary: {Muscle.upperChest, Muscle.chest},
              secondary: {Muscle.triceps, Muscle.frontDelts},
            ),
            weightProgress: ExerciseWeightProgress.positive,
          ),
          equipments: [
            EquipmentDto(id: 1, name: 'Barbell', createdBy: CreatedBy.system),
          ],
          difficulty: Difficulty.intermediate,
          createdBy: CreatedBy.system,
        );

        final cubit = _StubExerciseCubit(exercise);
        addTearDown(cubit.close);

        await tester.pumpWidget(
          BlocProvider<ExerciseCubit>.value(
            value: cubit,
            child: MaterialApp(
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(2.0)),
                child: child!,
              ),
              home: const ExerciseDetailScreen(exerciseId: 1),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(MusclesDiagram), findsOneWidget);
        expect(find.byType(SvgPicture), findsWidgets);
        expect(find.text('Primary'), findsOneWidget);
        expect(find.text('Secondary'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('configures SvgPicture with MusclesSvgLoader', (tester) async {
      const muscles = TargetMuscles(
        primary: {Muscle.quadriceps},
        secondary: {Muscle.glutes, Muscle.calves},
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => const MusclesDiagram(muscles: muscles),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final svgPicture = tester.widget<SvgPicture>(find.byType(SvgPicture));
      expect(svgPicture.bytesLoader, isA<MusclesSvgLoader>());
      final loader = svgPicture.bytesLoader as MusclesSvgLoader;
      expect(loader.muscles, equals(muscles));
      expect(loader.primaryColor, equals(MusclesDiagram.defaultPrimaryColor));
      expect(
        loader.secondaryColor,
        equals(MusclesDiagram.defaultSecondaryColor),
      );
    });
  });
}
