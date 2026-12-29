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

import 'dart:async';
import 'dart:convert';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:myfitnesstale/src/data/models/sqlite/editor_draft_model.dart';
import 'package:myfitnesstale/src/data/repositories/core/dtos/picture_dto.dart';
import 'package:myfitnesstale/src/data/repositories/core/editor_draft_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/equipment_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/equipment_input.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/exercise_input.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/routing/routes.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/core/view_models/editor_draft_cubit.dart';
import 'package:myfitnesstale/src/ui/core/view_models/states/common_state.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/equipment_details_screen.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/equipments_list_screen.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/exercise_detail_screen.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/exercise_edit_screen.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/exercises_list_screen.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/exercise_cubit.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/exercise_record_cubit.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/states/exercise_record_state.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/states/exercise_state.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/cardio_goal/create_cardio_goal_modal.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/details/exercise_draft_codec.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/details/exercise_form.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/equipments/create_equipment_modal.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/equipments/edit_equipment_modal.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

import '../../support/test_database.dart';

ExerciseDto _strengthExercise({
  int id = 1,
  String name = 'Bench Press',
  CreatedBy createdBy = CreatedBy.user,
}) {
  return ExerciseDto(
    id: id,
    name: name,
    description: 'Press bar',
    details: const StrengthExerciseDetails(
      muscleGroup: MuscleGroup.push,
      muscles: TargetMuscles(
        primary: {Muscle.chest},
        secondary: {Muscle.triceps},
      ),
      weightProgress: ExerciseWeightProgress.positive,
    ),
    difficulty: Difficulty.intermediate,
    isFavorite: false,
    createdBy: createdBy,
  );
}

ExerciseDto _cardioExercise({int id = 2, String name = 'Tempo Run'}) {
  return ExerciseDto(
    id: id,
    name: name,
    description: 'Steady run',
    details: const CardioExerciseDetails(
      defaultMode: CardioBaseMode.time,
      unitType: CardioUnitType.distance,
      unit: 'km',
    ),
    difficulty: Difficulty.beginner,
    isFavorite: false,
    createdBy: CreatedBy.user,
  );
}

class _FakeExerciseCubit extends Cubit<ExerciseState> implements ExerciseCubit {
  bool shouldFail = false;
  PictureData? lastUpdatedPicture;
  bool shouldDeleteSucceed = true;
  int deleteExerciseCalls = 0;
  int duplicateExerciseCalls = 0;

  _FakeExerciseCubit({
    ExerciseDto? selectedExercise,
    List<ExerciseDto> exercises = const [],
    EquipmentDto? selectedEquipment,
    List<EquipmentDto> equipments = const [],
  }) : super(
         ExerciseState(
           exercises: exercises,
           selectedExercise: selectedExercise,
           equipments: equipments,
           selectedEquipment: selectedEquipment != null
               ? SelectedEquipment(
                   equipment: selectedEquipment,
                   relatedExercises: exercises,
                 )
               : null,
           exercisePagination: ExercisePagination(
             name: '',
             isFavorite: false,
             total: exercises.length,
             limit: 20,
             offset: 0,
           ),
           equipmentPagination: EquipmentPagination(
             name: '',
             isFavorite: false,
             total: equipments.length,
             limit: 20,
             offset: 0,
           ),
           equipmentSelection: const {},
           exerciseSelection: const [],
           isLoading: false,
         ),
       );

  @override
  Future<bool> getSelectionEquipments() async => true;

  @override
  Future<void> getSelectionExercises({
    ExerciseType? type,
    MuscleGroup? muscleGroup,
    CardioBaseMode? cardioBaseMode,
    CardioUnitType? cardioUnitType,
    String name = '',
    bool isFavorite = false,
  }) async {}

  @override
  Future<void> getEquipments({
    String? name,
    EquipmentRarity? rarity,
    int? limit,
    int? offset,
    bool isFavorite = false,
    CreatedBy? createdBy,
  }) async {}

  @override
  Future<void> getEquipment(int id) async {}

  @override
  Future<void> getExercises({
    String? name,
    ExerciseType type = ExerciseType.strength,
    MuscleGroup? muscleGroup,
    CardioBaseMode? cardioBaseMode,
    CardioUnitType? cardioUnitType,
    Difficulty? difficulty,
    int? equipmentId,
    int? limit,
    int? offset,
    bool isFavourite = false,
    CreatedBy? createdBy,
  }) async {}

  @override
  Future<void> getExercise(int id) async {}

  @override
  Future<bool> createEquipment(
    EquipmentInput input, [
    CreatedBy createdBy = CreatedBy.user,
  ]) async {
    if (shouldFail) {
      emit(
        state.copyWith(
          error: const Nullable(
            ErrorState(
              type: 'operationFailure',
              description: 'Failed to create equipment',
            ),
          ),
          isLoading: false,
        ),
      );
      return false;
    }
    emit(state.copyWith(error: const Nullable(null), isLoading: false));
    return true;
  }

  @override
  Future<bool> updateEquipment(int id, EquipmentInput input) async {
    if (shouldFail) {
      emit(
        state.copyWith(
          error: const Nullable(
            ErrorState(
              type: 'operationFailure',
              description: 'Failed to update equipment',
            ),
          ),
          isLoading: false,
        ),
      );
      return false;
    }
    emit(state.copyWith(error: const Nullable(null), isLoading: false));
    return true;
  }

  @override
  Future<bool> deleteEquipment(int id) async => shouldDeleteSucceed;

  @override
  Future<ExerciseDto?> createExercise(
    ExerciseInput input, [
    CreatedBy createdBy = CreatedBy.user,
    String? draftScope,
  ]) async {
    if (shouldFail) {
      emit(
        state.copyWith(
          error: const Nullable(
            ErrorState(
              type: 'operationFailure',
              description: 'Failed to create exercise',
            ),
          ),
          isLoading: false,
        ),
      );
      return null;
    }
    final created = ExerciseDto(
      id: 77,
      name: input.name,
      description: input.description.value ?? '',
      details: input.details,
      difficulty: input.difficulty.value,
      isFavorite: input.isFavorite,
      createdBy: createdBy,
    );
    emit(
      state.copyWith(
        exercises: [...state.exercises, created],
        selectedExercise: Nullable(created),
        error: const Nullable(null),
        isLoading: false,
      ),
    );
    return created;
  }

  @override
  Future<bool> updateExercise(
    int id,
    ExerciseInput input, {
    String? draftScope,
  }) async {
    if (shouldFail) {
      emit(
        state.copyWith(
          error: const Nullable(
            ErrorState(
              type: 'operationFailure',
              description: 'Failed to update exercise',
            ),
          ),
          isLoading: false,
        ),
      );
      return false;
    }
    lastUpdatedPicture = input.picture.value;
    return true;
  }

  @override
  Future<DuplicateEntityOutcome<ExerciseDto>> duplicateExercise(
    int id, {
    String? name,
  }) async {
    duplicateExerciseCalls++;
    if (shouldFail) {
      return (value: null, errorMessage: 'Duplicate failed');
    }
    final copy = _cardioExercise(id: 99, name: name ?? 'Tempo Run (Copy)');
    emit(state.copyWith(selectedExercise: Nullable(copy)));
    return (value: copy, errorMessage: null);
  }

  @override
  Future<bool> deleteExercise(int id) async {
    deleteExerciseCalls++;
    if (!shouldDeleteSucceed) {
      emit(
        state.copyWith(
          error: const Nullable(
            ErrorState(type: 'operationFailure', description: 'Delete failed'),
          ),
          isLoading: false,
        ),
      );
      return false;
    }
    emit(
      state.copyWith(
        exercises: const [],
        selectedExercise: const Nullable(null),
        error: const Nullable(null),
        isLoading: false,
      ),
    );
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeRecordCubit extends Cubit<ExerciseRecordState>
    implements ExerciseRecordCubit {
  _FakeRecordCubit() : super(ExerciseRecordState.initial());

  @override
  bool get hasUncappedRecordsLimit => false;

  @override
  bool get hasRequestedRecordsRange => false;

  @override
  bool get lastRecordsErrorIsLoadMore => false;

  @override
  bool get hasUncappedCardioRecordsLimit => false;

  @override
  bool get hasRequestedCardioRecordsRange => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final testDatabase = TestDatabase();

  setUpAll(testDatabase.initialize);
  tearDown(() async {
    final db = await testDatabase.db;
    await db.delete(EditorDraft.table);
    await testDatabase.clearOnboardingTables();
  });
  tearDownAll(testDatabase.destroy);

  Future<void> pumpUntilFound(
    WidgetTester tester,
    Finder finder, {
    bool settle = true,
  }) async {
    for (int i = 0; i < 40; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump();
      if (finder.evaluate().isNotEmpty) break;
    }
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }

  testWidgets(
    'ExerciseEditScreen saves draft locally, shows dirty cue, prompts on Back, resumes from UnpublishedEditors, and clears draft on Save',
    (tester) async {
      final draftCubit = EditorDraftCubit();
      final exerciseCubit = _FakeExerciseCubit();
      addTearDown(draftCubit.close);
      addTearDown(exerciseCubit.close);

      final router = GoRouter(
        initialLocation: Routes.exercises.name,
        routes: [
          GoRoute(
            path: Routes.exercises.name,
            builder: (_, _) => const ExercisesListScreen(),
          ),
          GoRoute(
            path: Routes.exerciseCreate.name,
            builder: (_, state) => ExerciseEditScreen.create(
              initialType: state.uri.queryParameters['type'] == 'cardio'
                  ? ExerciseType.cardio
                  : ExerciseType.strength,
              draftScope: state.uri.queryParameters['draftScope'],
            ),
          ),
          GoRoute(
            path: Routes.exerciseDetail.name,
            builder: (_, state) => ExerciseDetailScreen(
              exerciseId: int.parse(state.pathParameters['id']!),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<EditorDraftCubit>.value(value: draftCubit),
            BlocProvider<ExerciseCubit>.value(value: exerciseCubit),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('exercise-add')));
      await pumpUntilFound(tester, find.byType(ExerciseForm));
      expect(find.byType(ExerciseEditScreen), findsOneWidget);

      await tester.enterText(
        find.byWidgetPredicate(
          (w) => w is TextField && w.decoration?.labelText == 'Name',
        ),
        'Draft Squat',
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('draft-form-dirty-cue')),
        findsOneWidget,
      );

      // Tap Back while dirty -> prompts Unsaved changes.
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Unsaved changes'), findsOneWidget);
      expect(find.text('KEEP DRAFT AND LEAVE'), findsOneWidget);
      expect(find.text('CONTINUE EDITING'), findsOneWidget);
      expect(find.text('DISCARD'), findsOneWidget);

      // Continue editing keeps screen open.
      await tester.tap(find.text('CONTINUE EDITING'));
      await tester.pumpAndSettle();
      expect(find.byType(ExerciseEditScreen), findsOneWidget);

      // Leave keeping draft -> appears in UnpublishedEditors on list screen.
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('KEEP DRAFT AND LEAVE'));
      await pumpUntilFound(tester, find.text('RESUME DRAFT SQUAT'));
      expect(find.byType(ExercisesListScreen), findsOneWidget);
      expect(find.byType(UnpublishedEditors), findsOneWidget);
      expect(find.text('RESUME DRAFT SQUAT'), findsOneWidget);

      // Resume restores the typed name.
      await tester.tap(find.text('RESUME DRAFT SQUAT'));
      await pumpUntilFound(tester, find.byType(ExerciseForm));
      await pumpUntilFound(tester, find.text('Draft Squat'));
      expect(find.byType(ExerciseEditScreen), findsOneWidget);
      expect(find.text('Draft Squat'), findsOneWidget);

      // Select MuscleGroup and save -> draft cleared.
      await tester.tap(find.byType(DropdownButtonFormField<MuscleGroup?>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Legs').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('draft-form-save')));
      await pumpUntilFound(tester, find.byType(ExerciseDetailScreen));

      final remaining = (await tester.runAsync(
        () => EditorDraftRepository().listUnpublishedDrafts(['exercise:new:']),
      ))!;
      expect(remaining.isOk(), isTrue);
      expect(remaining.value, isEmpty);
    },
  );

  testWidgets(
    'ExerciseEditScreen.edit prompts Resume or Discard when a matching draft exists',
    (tester) async {
      final existing = _strengthExercise(id: 55, name: 'Incline Press');
      final base = ExerciseDraftSnapshot.fromExercise(existing);
      final modified = ExerciseDraftSnapshot(
        type: base.type,
        name: 'Incline Press Draft',
        description: base.description,
        videoUrl: base.videoUrl,
        muscleGroup: base.muscleGroup,
        primaryMuscles: base.primaryMuscles,
        secondaryMuscles: base.secondaryMuscles,
        equipmentIds: base.equipmentIds,
        difficulty: base.difficulty,
        weightProgress: base.weightProgress,
        cardioBaseMode: base.cardioBaseMode,
        cardioUnitType: base.cardioUnitType,
        cardioUnit: base.cardioUnit,
        isFavorite: base.isFavorite,
      );
      final draftRepo = EditorDraftRepository();
      await tester.runAsync(
        () => draftRepo.write(
          'exercise:edit:55',
          modified.encodeDraftEnvelope(base: base.baseFingerprint()),
        ),
      );

      final draftCubit = EditorDraftCubit(draftRepo);
      final exerciseCubit = _FakeExerciseCubit(selectedExercise: existing);
      addTearDown(draftCubit.close);
      addTearDown(exerciseCubit.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<EditorDraftCubit>.value(value: draftCubit),
            BlocProvider<ExerciseCubit>.value(value: exerciseCubit),
          ],
          child: const MaterialApp(
            home: ExerciseEditScreen.edit(exerciseId: 55),
          ),
        ),
      );
      await pumpUntilFound(
        tester,
        find.text('Unsaved draft found'),
        settle: false,
      );
      expect(find.text('Unsaved draft found'), findsOneWidget);
      expect(find.text('RESUME'), findsOneWidget);
      expect(find.text('DISCARD'), findsOneWidget);

      await tester.tap(find.text('RESUME'));
      await tester.pumpAndSettle();
      expect(find.text('Incline Press Draft'), findsOneWidget);
    },
  );

  testWidgets(
    'ExerciseEditScreen.edit resumes pre-photo legacy draft and preserves saved picture',
    (tester) async {
      final existing = _strengthExercise(id: 56, name: 'Overhead Press')
          .copyWith(
            picture: const Nullable(
              PictureDto(storage: PictureStorage.files, uri: 'saved_ohp.jpg'),
            ),
          );
      final base = ExerciseDraftSnapshot.fromExercise(existing);
      final legacyForm = base.toJson()
        ..remove('picture')
        ..['name'] = 'Overhead Press Legacy Draft';
      final legacyBase = base.legacyBaseFingerprintWithoutPicture();
      final draftRepo = EditorDraftRepository();
      await tester.runAsync(
        () => draftRepo.write(
          'exercise:edit:56',
          jsonEncode({
            'v': 1,
            'base': legacyBase,
            'items': {
              'details': {
                'name': 'Overhead Press Legacy Draft',
                'difficulty': base.difficulty?.name,
                'exerciseType': base.type.name,
              },
              'form': legacyForm,
            },
          }),
        ),
      );

      final draftCubit = EditorDraftCubit(draftRepo);
      final exerciseCubit = _FakeExerciseCubit(selectedExercise: existing);
      addTearDown(draftCubit.close);
      addTearDown(exerciseCubit.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<EditorDraftCubit>.value(value: draftCubit),
            BlocProvider<ExerciseCubit>.value(value: exerciseCubit),
          ],
          child: const MaterialApp(
            home: ExerciseEditScreen.edit(exerciseId: 56),
          ),
        ),
      );
      await pumpUntilFound(
        tester,
        find.text('Unsaved draft found'),
        settle: false,
      );
      expect(find.text('RESUME'), findsOneWidget);
      await tester.tap(find.text('RESUME'));
      await tester.pumpAndSettle();
      expect(find.text('Overhead Press Legacy Draft'), findsOneWidget);

      final formState = tester.state<ExerciseFormState>(
        find.byType(ExerciseForm),
      );
      expect(formState.submit(), isTrue);
      await tester.pumpAndSettle();
      expect(exerciseCubit.lastUpdatedPicture?.uri, 'saved_ohp.jpg');
    },
  );

  testWidgets(
    'ExerciseForm preserves saved photo when switching to Upload or typing invalid URL, and clears on None',
    (tester) async {
      const savedUrl = PictureData(
        storage: PictureStorage.network,
        uri: 'https://example.com/bench.jpg',
      );
      ExerciseDraftSnapshot? latestSnapshot;
      PictureData? submittedPicture;
      final existing = _strengthExercise(
        id: 57,
        name: 'Bench URL',
      ).copyWith(picture: Nullable(PictureDto.fromModel(savedUrl)));
      final exerciseCubit = _FakeExerciseCubit(selectedExercise: existing);
      addTearDown(exerciseCubit.close);

      await tester.pumpWidget(
        BlocProvider<ExerciseCubit>.value(
          value: exerciseCubit,
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: ExerciseForm(
                  isLoading: false,
                  submitLabel: 'SAVE',
                  initialName: existing.name,
                  initialDescription: existing.description,
                  initialPicture: savedUrl,
                  initialMuscleGroup: MuscleGroup.push,
                  initialPrimaryMuscles: const {Muscle.chest},
                  initialEquipmentIds: const {},
                  initialDifficulty: Difficulty.intermediate,
                  initialIsFavorite: false,
                  onSnapshotChanged: (snap) => latestSnapshot = snap,
                  onSubmit:
                      ({
                        required name,
                        required description,
                        required videoUrl,
                        picture,
                        uploadedPictureBytes,
                        required details,
                        required equipmentIds,
                        required difficulty,
                        required isFavorite,
                      }) {
                        submittedPicture = picture;
                      },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Enter incomplete URL -> last valid savedUrl must remain intact.
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Photo URL'),
        'https://',
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(latestSnapshot, isNull);

      // Switch to Upload without picking a file -> savedUrl must remain intact.
      await tester.tap(find.text('Upload'));
      await tester.pumpAndSettle();
      expect(latestSnapshot, isNull);

      // Explicit None clears the picture.
      await tester.tap(find.text('None'));
      await tester.pumpAndSettle();
      expect(latestSnapshot?.picture, isNull);

      final formState = tester.state<ExerciseFormState>(
        find.byType(ExerciseForm),
      );
      expect(formState.submit(), isTrue);
      expect(submittedPicture, isNull);
    },
  );

  testWidgets(
    'CreateEquipmentModal and EditEquipmentModal guard dirty close and show inline AppCallout on error',
    (tester) async {
      final cubit = _FakeExerciseCubit()..shouldFail = true;
      addTearDown(cubit.close);

      await tester.pumpWidget(
        BlocProvider<ExerciseCubit>.value(
          value: cubit,
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: Column(
                    children: [
                      AppElevatedButton(
                        label: 'Open Create',
                        onPressed: () => showAppModal(
                          context: context,
                          builder: (_) => const CreateEquipmentModal(),
                        ),
                      ),
                      AppElevatedButton(
                        label: 'Open Edit',
                        onPressed: () => showAppModal(
                          context: context,
                          builder: (_) => const EditEquipmentModal(
                            equipment: EquipmentDto(
                              id: 4,
                              name: 'Sandbag',
                              createdBy: CreatedBy.user,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      // Clean close dismisses immediately.
      await tester.tap(find.text('OPEN CREATE'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      expect(find.byType(CreateEquipmentModal), findsNothing);

      // Dirty create close triggers discard guard + failure shows inline callout.
      await tester.tap(find.text('OPEN CREATE'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byWidgetPredicate(
          (w) => w is TextField && w.decoration?.labelText == 'Name',
        ),
        'Sled',
      );
      await tester.pump();
      await tester.tap(find.text('CREATE EQUIPMENT'));
      await tester.pumpAndSettle();
      expect(find.byType(AppCallout), findsOneWidget);
      expect(find.text('Failed to create equipment'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      expect(find.text('DISCARD CHANGES?'), findsOneWidget);
      await tester.tap(find.text('DISCARD'));
      await tester.pumpAndSettle();
      expect(find.byType(CreateEquipmentModal), findsNothing);

      // Edit modal dirty close guard.
      await tester.tap(find.text('OPEN EDIT'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byWidgetPredicate(
          (w) => w is TextField && w.decoration?.labelText == 'Name',
        ),
        'Heavy Sandbag',
      );
      await tester.pump();
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      expect(find.text('DISCARD CHANGES?'), findsOneWidget);
      await tester.tap(find.text('DISCARD'));
      await tester.pumpAndSettle();
      expect(find.byType(EditEquipmentModal), findsNothing);
    },
  );

  testWidgets(
    'ExerciseDetailScreen cardio Create Goal opens modal, Duplicate duplicates, and Delete pops once',
    (tester) async {
      final cardio = _cardioExercise(id: 10, name: 'Tempo Run');
      final exerciseCubit = _FakeExerciseCubit(
        selectedExercise: cardio,
        exercises: [cardio],
      );
      final recordCubit = _FakeRecordCubit();
      addTearDown(exerciseCubit.close);
      addTearDown(recordCubit.close);

      final router = GoRouter(
        initialLocation: '/exercises',
        routes: [
          GoRoute(
            path: '/exercises',
            builder: (_, _) => const Scaffold(body: Text('LIST HOME')),
          ),
          GoRoute(
            path: '/exercises/:id',
            builder: (_, state) => ExerciseDetailScreen(
              exerciseId: int.parse(state.pathParameters['id']!),
              exerciseType: ExerciseType.cardio,
            ),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseCubit>.value(value: exerciseCubit),
            BlocProvider<ExerciseRecordCubit>.value(value: recordCubit),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      unawaited(router.push('/exercises/10'));
      await tester.pumpAndSettle();

      // Create Goal opens CreateCardioGoalModal.
      await tester.tap(
        find.byKey(const ValueKey('exercise-create-goal-button')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CreateCardioGoalModal), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      // Duplicate replaces route with duplicated exercise, then delete pops once back to list.
      await tester.tap(find.byKey(const ValueKey('exercise-duplicate-button')));
      await tester.pumpAndSettle();
      expect(find.text('Duplicate Exercise'), findsOneWidget);
      await tester.tap(find.text('DUPLICATE').last);
      await tester.pumpAndSettle();
      expect(exerciseCubit.duplicateExerciseCalls, 1);

      final deleteButton = find.text('DELETE');
      await tester.ensureVisible(deleteButton);
      await tester.tap(deleteButton);
      await tester.pumpAndSettle();
      await tester.tap(find.text('DELETE').last);
      await tester.pumpAndSettle();
      expect(exerciseCubit.deleteExerciseCalls, 1);
      expect(find.text('LIST HOME'), findsOneWidget);
    },
  );

  testWidgets(
    'Phase 2 screens fit 320px width at 200% text scaling without overflow',
    (tester) async {
      const size = Size(320, 740);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const equip = EquipmentDto(
        id: 1,
        name: 'Competition Kettlebell',
        rarity: EquipmentRarity.legendary,
        createdBy: CreatedBy.user,
      );
      final strength = _strengthExercise(
        id: 2,
        name: 'Incline Barbell Bench Press',
      );
      final exerciseCubit = _FakeExerciseCubit(
        selectedEquipment: equip,
        equipments: const [equip],
        selectedExercise: strength,
        exercises: [strength],
      );
      final draftCubit = EditorDraftCubit();
      addTearDown(exerciseCubit.close);
      addTearDown(draftCubit.close);

      final screens = <String, Widget>{
        'EquipmentsListScreen': const EquipmentsListScreen(),
        'EquipmentDetailsScreen': const EquipmentDetailsScreen(equipmentId: 1),
        'ExercisesListScreen': const ExercisesListScreen(),
        'ExerciseDetailScreen': const ExerciseDetailScreen(exerciseId: 2),
        'ExerciseEditScreen': const ExerciseEditScreen.create(),
      };

      for (final entry in screens.entries) {
        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<ExerciseCubit>.value(value: exerciseCubit),
              BlocProvider<EditorDraftCubit>.value(value: draftCubit),
            ],
            child: MaterialApp(
              home: MediaQuery(
                data: const MediaQueryData(
                  size: size,
                  textScaler: TextScaler.linear(2.0),
                ),
                child: entry.value,
              ),
            ),
          ),
        );
        if (entry.value is ExerciseEditScreen) {
          await pumpUntilFound(tester, find.byType(ExerciseForm));
        } else {
          await tester.pumpAndSettle();
        }
        expect(
          tester.takeException(),
          isNull,
          reason: '${entry.key} overflowed at 320px / 200% text scale',
        );
      }
    },
  );
}
