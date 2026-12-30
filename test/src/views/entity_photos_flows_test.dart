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

import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/repositories/core/dtos/picture_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/equipment_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_dto.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/core/themes/theme_generator.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/details/exercise_draft_codec.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/details/exercise_header_card.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/equipments/equipment_card.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/exercise_card.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/details/workout_plan_header.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/editor/workout_plan_base_form.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/editor/workout_plan_draft_metadata.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/workout_plan_card.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/editors/workout_draft_metadata.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/workout_base_form.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/workout_header_card.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/active_cardio_exercise_card.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/active_exercise_card.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/workout_card.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

Widget _wrapNarrow(
  Widget child, {
  required ThemeData theme,
  double textScale = 2.0,
}) {
  return MaterialApp(
    theme: theme,
    home: MediaQuery(
      data: MediaQueryData(
        size: const Size(320, 800),
        textScaler: TextScaler.linear(textScale),
        disableAnimations: true,
      ),
      child: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(8),
          child: child,
        ),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  const localPic = PictureDto(
    storage: PictureStorage.files,
    uri: 'entity_photo_local.jpg',
  );
  const networkPic = PictureDto(
    storage: PictureStorage.network,
    uri: 'https://example.invalid/photo.jpg',
  );

  group('Photo-only metadata & draft codec checks', () {
    test(
      'ExerciseDraftSnapshot tracks picture equality and JSON round-trip',
      () {
        const base = ExerciseDto(
          id: 1,
          name: 'Bench Press',
          description: 'Barbell press',
          details: StrengthExerciseDetails(
            muscleGroup: MuscleGroup.push,
            muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
            weightProgress: ExerciseWeightProgress.positive,
          ),
          createdBy: CreatedBy.user,
        );
        final snapA = ExerciseDraftSnapshot.fromExercise(base);
        final snapB = ExerciseDraftSnapshot.fromExercise(
          base.copyWith(picture: Nullable(localPic)),
        );
        expect(snapA, isNot(equals(snapB)));

        final decoded = ExerciseDraftSnapshot.fromJson(snapB.toJson());
        expect(decoded?.picture?.uri, localPic.uri);
        expect(decoded?.picture?.storage, PictureStorage.files);

        final legacyJson = snapB.toJson()..remove('picture');
        expect(ExerciseDraftSnapshot.fromJson(legacyJson)?.picture, isNull);
        expect(
          ExerciseDraftSnapshot.fromJson(
            legacyJson,
            fallbackPicture: localPic.toModel(),
          )?.picture,
          localPic.toModel(),
        );
        final clearedJson = snapB.toJson()..['picture'] = null;
        expect(
          ExerciseDraftSnapshot.fromJson(
            clearedJson,
            fallbackPicture: localPic.toModel(),
          )?.picture,
          isNull,
        );
      },
    );

    test(
      'isWorkoutMetadataUnchanged detects photo-only changes when requested',
      () {
        const workout = WorkoutDto(
          id: 1,
          name: 'Push Day',
          muscleGroups: {MuscleGroup.push},
          muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
          difficulty: Difficulty.beginner,
          version: 1,
          isFavorite: false,
          totalSets: 3,
          totalReps: 30,
          editorType: EditorType.basic,
          createdBy: CreatedBy.user,
        );
        expect(
          isWorkoutMetadataUnchanged(
            workout,
            name: workout.name,
            isFavorite: workout.isFavorite,
            difficulty: workout.difficulty,
            editorType: workout.editorType,
            description: workout.description,
            comparePicture: true,
            picture: PictureData(storage: localPic.storage, uri: localPic.uri),
          ),
          isFalse,
        );
        expect(
          isWorkoutMetadataUnchanged(
            workout,
            name: workout.name,
            isFavorite: workout.isFavorite,
            difficulty: workout.difficulty,
            editorType: workout.editorType,
            description: workout.description,
            comparePicture: true,
            picture: null,
          ),
          isTrue,
        );
      },
    );

    test(
      'isPlanMetadataUnchanged detects photo-only changes when requested',
      () {
        const plan = WorkoutPlanDto(
          id: 1,
          name: 'Hypertrophy Block',
          currentVersion: 1,
          totalWeeks: 4,
          totalDays: 16,
          totalWorkouts: 16,
          scheduleType: WorkoutPlanScheduleType.fixed,
          difficulty: Difficulty.intermediate,
          isFavorite: false,
          createdBy: CreatedBy.user,
        );
        expect(
          isPlanMetadataUnchanged(
            plan,
            name: plan.name,
            isFavorite: plan.isFavorite,
            difficulty: plan.difficulty,
            scheduleType: plan.scheduleType,
            description: plan.description,
            comparePicture: true,
            picture: PictureData(storage: localPic.storage, uri: localPic.uri),
          ),
          isFalse,
        );
      },
    );
  });

  group('List cards suppress network photos & render local thumbnails safely', () {
    for (final mode in const ['light', 'dark']) {
      testWidgets('renders all 4 list cards at 320px / 200% scale ($mode)', (
        tester,
      ) async {
        final theme = mode == 'light'
            ? ThemeGenerator.lightTheme
            : ThemeGenerator.darkTheme;
        const equipLocal = EquipmentDto(
          id: 1,
          name: 'Kettlebell Pro Competition',
          picture: localPic,
          createdBy: CreatedBy.user,
        );
        const equipNet = EquipmentDto(
          id: 2,
          name: 'Network Rack',
          picture: networkPic,
          createdBy: CreatedBy.user,
        );
        const exLocal = ExerciseDto(
          id: 1,
          name: 'Incline Dumbbell Press',
          description: 'Upper chest focus',
          picture: localPic,
          details: StrengthExerciseDetails(
            muscleGroup: MuscleGroup.push,
            muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
            weightProgress: ExerciseWeightProgress.positive,
          ),
          createdBy: CreatedBy.user,
        );
        const workoutLocal = WorkoutDto(
          id: 1,
          name: 'Upper Body Strength',
          picture: localPic,
          muscleGroups: {MuscleGroup.push, MuscleGroup.pull},
          muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
          difficulty: Difficulty.intermediate,
          version: 1,
          isFavorite: false,
          totalSets: 12,
          totalReps: 100,
          editorType: EditorType.basic,
          createdBy: CreatedBy.user,
        );
        const planLocal = WorkoutPlanDto(
          id: 1,
          name: '12 Week Strength',
          picture: localPic,
          currentVersion: 1,
          totalWeeks: 12,
          totalDays: 48,
          totalWorkouts: 48,
          scheduleType: WorkoutPlanScheduleType.fixed,
          difficulty: Difficulty.advanced,
          isFavorite: true,
          createdBy: CreatedBy.user,
        );

        await tester.pumpWidget(
          _wrapNarrow(
            Column(
              children: [
                EquipmentCard(equipment: equipLocal, onTap: () {}),
                EquipmentCard(equipment: equipNet, onTap: () {}),
                ExerciseCard(exercise: exLocal, onTap: () {}),
                WorkoutCard(workout: workoutLocal, onTap: () {}),
                WorkoutPlanCard(plan: planLocal, onTap: () {}),
              ],
            ),
            theme: theme,
          ),
        );
        await tester.pump();
        await tester.runAsync(() => GoogleFonts.pendingFonts());
        await tester.pump();

        // 4 local thumbnails (EntityThumbnail) + 1 network-only equipment card
        // falling back to its blueprint SVG frame (5 AppThumbnailFrames total,
        // zero network image loads).
        expect(find.byType(EntityThumbnail), findsNWidgets(4));
        expect(find.byType(AppThumbnailFrame), findsNWidgets(5));
        expect(find.byType(AppIllustration), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets(
        'headers allow network photos while live player suppresses them ($mode)',
        (tester) async {
          final theme = mode == 'light'
              ? ThemeGenerator.lightTheme
              : ThemeGenerator.darkTheme;
          const exNet = ExerciseDto(
            id: 10,
            name: 'Cable Fly',
            description: 'Chest isolation',
            picture: networkPic,
            details: StrengthExerciseDetails(
              muscleGroup: MuscleGroup.push,
              muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
              weightProgress: ExerciseWeightProgress.positive,
            ),
            createdBy: CreatedBy.user,
          );
          const workoutNet = WorkoutDto(
            id: 20,
            name: 'Cable Day',
            picture: networkPic,
            muscleGroups: {MuscleGroup.push},
            muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
            difficulty: Difficulty.beginner,
            version: 1,
            isFavorite: false,
            totalSets: 4,
            totalReps: 48,
            editorType: EditorType.basic,
            createdBy: CreatedBy.user,
          );
          const planNet = WorkoutPlanDto(
            id: 30,
            name: 'Starter Split',
            picture: networkPic,
            currentVersion: 1,
            totalWeeks: 4,
            totalDays: 12,
            totalWorkouts: 12,
            scheduleType: WorkoutPlanScheduleType.fixed,
            difficulty: Difficulty.beginner,
            isFavorite: false,
            createdBy: CreatedBy.user,
          );

          await tester.pumpWidget(
            _wrapNarrow(
              Column(
                children: [
                  ExerciseHeaderCard(
                    exerciseDto: exNet,
                    onFavoriteToggle: () {},
                  ),
                  WorkoutHeaderCard(
                    workoutDto: workoutNet,
                    actionButtonPress: () {},
                  ),
                  WorkoutPlanHeader(plan: planNet, actionButtonPress: () {}),
                  const ActiveExerciseCard(
                    setType: WorkoutSetType.standard,
                    minSets: 3,
                    maxSets: 3,
                    currentSet: 1,
                    exercises: 1,
                    currentExercise: 1,
                    minReps: 8,
                    maxReps: 12,
                    toMaxReps: false,
                    exerciseName: 'Swapped Bench',
                    picture: networkPic,
                    recommendedRestSecs: 90,
                    maxRestSecs: 120,
                    difficulty: null,
                    canChangeExercise: true,
                    isLoading: false,
                  ),
                  const ActiveCardioExerciseCard(
                    setType: CardioSetType.constant,
                    currentBlock: 1,
                    totalBlocks: 1,
                    currentRound: 1,
                    totalRounds: 3,
                    currentExercise: 1,
                    totalExercises: 1,
                    exerciseName: 'Rowing Sprint',
                    picture: networkPic,
                    mode: CardioBaseMode.time,
                    targetQuantity: 60,
                    exerciseRestSecs: 30,
                    setRestSecs: 60,
                  ),
                ],
              ),
              theme: theme,
            ),
          );
          await tester.pump();
          await tester.runAsync(() => GoogleFonts.pendingFonts());
          await tester.pump();

          // Only the 3 detail headers render AppPicture for a network URI.
          expect(find.byType(AppPicture), findsNWidgets(3));
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'WorkoutBaseForm shows inline URL error and blocks submit when Photo URL is empty',
      (tester) async {
        var submitted = false;
        await tester.pumpWidget(
          _wrapNarrow(
            WorkoutBaseForm(
              isLoading: false,
              initialName: 'Push Day',
              initialIsFavorite: false,
              initialDifficulty: Difficulty.beginner,
              initialEditorType: EditorType.basic,
              submitLabel: 'SAVE WORKOUT',
              onSubmit:
                  ({
                    required name,
                    required isFavorite,
                    required difficulty,
                    required editorType,
                    description,
                    picture,
                    uploadedPictureBytes,
                  }) {
                    submitted = true;
                  },
            ),
            theme: ThemeGenerator.lightTheme,
            textScale: 1.0,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Photo (Optional)'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('URL'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('SAVE WORKOUT'));
        await tester.pumpAndSettle();

        expect(submitted, isFalse);
        expect(find.text('Please enter an image URL'), findsOneWidget);
      },
    );

    testWidgets(
      'WorkoutPlanBaseForm shows inline URL error and blocks submit when Photo URL is invalid',
      (tester) async {
        var submitted = false;
        await tester.pumpWidget(
          _wrapNarrow(
            WorkoutPlanBaseForm(
              isLoading: false,
              initialName: 'Hypertrophy',
              initialIsFavorite: false,
              initialDifficulty: Difficulty.intermediate,
              initialScheduleType: WorkoutPlanScheduleType.fixed,
              submitLabel: 'SAVE PLAN',
              onSubmit:
                  ({
                    required name,
                    required isFavorite,
                    required difficulty,
                    required scheduleType,
                    description,
                    picture,
                    uploadedPictureBytes,
                  }) {
                    submitted = true;
                  },
            ),
            theme: ThemeGenerator.lightTheme,
            textScale: 1.0,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Photo (Optional)'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('URL'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Photo URL'),
          'not-a-url',
        );
        await tester.tap(find.text('SAVE PLAN'));
        await tester.pumpAndSettle();

        expect(submitted, isFalse);
        expect(
          find.text('Please enter a valid HTTP or HTTPS image URL'),
          findsOneWidget,
        );
      },
    );
  });
}
