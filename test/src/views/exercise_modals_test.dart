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

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/repositories/core/dtos/picture_dto.dart';
import 'package:myfitnesstale/src/data/repositories/core/dtos/video_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/equipment_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/cardio_goal_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/strength_goal_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/cardio_goal_input.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/exercise_input.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/strength_goal_input.dart';
import 'package:myfitnesstale/src/data/repositories/profile/dtos/profile_dto.dart';
import 'package:myfitnesstale/src/data/repositories/profile/dtos/system_dto.dart';
import 'package:myfitnesstale/src/data/repositories/profile/profile_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/core/utils/formatters.dart';
import 'package:myfitnesstale/src/routing/routes.dart';
import 'package:myfitnesstale/src/ui/core/view_models/editor_draft_cubit.dart';
import 'package:myfitnesstale/src/ui/core/view_models/states/common_state.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/exercise_detail_screen.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/exercise_goals_list_screen.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/exercises_list_screen.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/exercise_cubit.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/exercise_record_cubit.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/states/exercise_record_state.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/cardio_goal/cardio_goal_history_list.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/cardio_goal/create_cardio_goal_modal.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/cardio_goal/edit_cardio_goal_modal.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/details/cardio_exercise_details_section.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/exercise_edit_screen.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/strength_goal/active_strength_goal_card.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/strength_goal/create_strength_goal_modal.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/strength_goal/edit_strength_goal_modal.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/strength_goal/strength_goal_history_list.dart';
import 'package:myfitnesstale/src/ui/home/view_models/profile_cubit.dart';
import 'package:myfitnesstale/src/ui/home/view_models/states/profile_state.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

import '../../support/fake_youtube_player_platform.dart';
import '../../support/in_memory_editor_draft_cubit.dart';

class _FakeExerciseCubit extends ExerciseCubit {
  final bool shouldFail;
  final List<ExerciseInput> createdInputs = [];
  final List<(int, ExerciseInput)> updatedCalls = [];
  final List<({ExerciseType type, int? limit, int? offset})>
  getExercisesCallArgs = [];
  final List<ExerciseType?> getSelectionExercisesTypes = [];
  int getExercisesCalls = 0;

  _FakeExerciseCubit({
    this.shouldFail = false,
    ExerciseDto? initialExercise,
    List<ExerciseDto>? initialExerciseSelection,
    ExerciseType initialType = ExerciseType.strength,
    int initialOffset = 0,
  }) : super(exerciseRepository: ExerciseRepository.create()) {
    emit(
      state.copyWith(
        equipmentSelection: const {1: 'Barbell', 2: 'Dumbbell'},
        exercises: initialExercise != null ? [initialExercise] : const [],
        exerciseSelection:
            initialExerciseSelection ??
            (initialExercise != null ? [initialExercise] : const []),
        exercisePagination: state.exercisePagination.copyWith(
          type: initialType,
          offset: initialOffset,
          total: initialExercise != null ? 1 : 0,
        ),
        selectedExercise: Nullable(initialExercise),
      ),
    );
  }

  @override
  Future<bool> getSelectionEquipments() async => true;

  @override
  Future<void> getSelectionExercises({
    ExerciseType? type,
    MuscleGroup? muscleGroup,
    CardioBaseMode? cardioBaseMode,
    CardioUnitType? cardioUnitType,
    String name = "",
    bool isFavorite = false,
  }) async {
    getSelectionExercisesTypes.add(type);
  }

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
  }) async {
    getExercisesCalls++;
    getExercisesCallArgs.add((type: type, limit: limit, offset: offset));
  }

  @override
  Future<void> getExercise(int id) async {}

  @override
  Future<ExerciseDto?> createExercise(
    ExerciseInput input, [
    CreatedBy createdBy = CreatedBy.user,
    String? draftScope,
  ]) async {
    createdInputs.add(input);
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
      id: 99,
      name: input.name,
      description: input.description.value ?? '',
      video: input.video.value != null
          ? VideoDto(
              uri: input.video.value!.uri,
              platform: input.video.value!.platform,
            )
          : null,
      details: input.details,
      difficulty: input.difficulty.value,
      isFavorite: input.isFavorite,
      equipments: input.equipmentIds
          .map(
            (id) => EquipmentDto(
              id: id,
              name: state.equipmentSelection[id] ?? 'Equipment $id',
              createdBy: CreatedBy.system,
            ),
          )
          .toList(),
      createdBy: createdBy,
    );
    emit(
      state.copyWith(
        exercises: [...state.exercises, created],
        exercisePagination: state.exercisePagination.copyWith(
          total: state.exercises.length + 1,
        ),
        selectedExercise: Nullable(created),
        isLoading: false,
        error: const Nullable(null),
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
    updatedCalls.add((id, input));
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

    final updated = ExerciseDto(
      id: id,
      name: input.name,
      description: input.description.value ?? '',
      picture: input.picture.value != null
          ? PictureDto(
              storage: input.picture.value!.storage,
              uri: input.picture.value!.uri,
            )
          : null,
      video: input.video.value != null
          ? VideoDto(
              uri: input.video.value!.uri,
              platform: input.video.value!.platform,
            )
          : null,
      details: input.details,
      difficulty: input.difficulty.value,
      isFavorite: input.isFavorite,
      equipments: input.equipmentIds
          .map(
            (eid) => EquipmentDto(
              id: eid,
              name: state.equipmentSelection[eid] ?? 'Equipment $eid',
              createdBy: CreatedBy.system,
            ),
          )
          .toList(),
      createdBy: CreatedBy.user,
      isCardioUnitLocked: state.selectedExercise?.id == id
          ? state.selectedExercise!.isCardioUnitLocked
          : false,
    );
    emit(
      state.copyWith(
        exercises: state.exercises
            .map((e) => e.id == id ? updated : e)
            .toList(),
        selectedExercise: Nullable(updated),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
    return true;
  }
}

class _FakeProfileCubit extends ProfileCubit {
  _FakeProfileCubit({Units units = Units.metric})
    : super(profileRepository: ProfileRepository.create()) {
    emit(
      ProfileState(
        profile: ProfileDto(
          id: 1,
          name: 'Tester',
          height: 175,
          gender: Gender.other,
          birthdate: DateTime(1990),
        ),
        system: SystemDto(
          id: 1,
          units: units,
          theme: ThemeType.system,
          initialSetup: SetUpStatus.completed,
          notificationsOn: false,
        ),
        isLoading: false,
        isInitiated: true,
      ),
    );
  }
}

class _FakeExerciseRecordCubit extends ExerciseRecordCubit {
  final bool shouldFail;
  final List<StrengthGoalInput> createdStrengthGoals = [];
  final List<(int, StrengthGoalInput)> updatedStrengthGoals = [];
  final List<(int, int)> getStrengthGoalsCalls = [];
  final List<CardioGoalInput> createdCardioGoals = [];
  final List<(int, CardioGoalInput)> updatedCardioGoals = [];
  final List<int> completedCardioGoalIds = [];
  final List<int> deletedCardioGoalIds = [];
  final List<(int, int)> getCardioGoalsCalls = [];
  int getActiveCardioGoalCalls = 0;

  _FakeExerciseRecordCubit({
    this.shouldFail = false,
    StrengthGoalDto? activeStrengthGoal,
    List<StrengthGoalDto> strengthGoals = const [],
    StrengthGoalPagination? strengthGoalPagination,
    CardioGoalDto? activeCardioGoal,
    List<CardioGoalDto> cardioGoals = const [],
    CardioGoalPagination? cardioGoalPagination,
    ErrorState? activeCardioGoalError,
    ErrorState? cardioGoalsError,
  }) : super(exerciseRecordRepository: ExerciseRecordRepository.create()) {
    emit(
      state.copyWith(
        activeStrengthGoal: Nullable(activeStrengthGoal),
        hasLoadedActiveGoal: true,
        strengthGoals: strengthGoals,
        strengthGoalPagination: strengthGoalPagination,
        activeCardioGoal: Nullable(activeCardioGoal),
        hasLoadedActiveCardioGoal: activeCardioGoalError == null,
        cardioGoals: cardioGoals,
        cardioGoalPagination: cardioGoalPagination,
        activeCardioGoalError: Nullable(activeCardioGoalError),
        cardioGoalsError: Nullable(cardioGoalsError),
      ),
    );
  }

  void emitError(String description) {
    emit(
      state.copyWith(
        error: Nullable(
          ErrorState(type: 'operationFailure', description: description),
        ),
        isLoading: false,
      ),
    );
  }

  @override
  Future<void> getActiveStrengthGoal({int? exerciseId}) async {}

  @override
  Future<void> getStrengthGoals({
    int? exerciseId,
    bool skipInProgress = false,
    int limit = 20,
    int offset = 0,
  }) async {
    getStrengthGoalsCalls.add((limit, offset));
  }

  @override
  Future<bool> createStrengthGoal(StrengthGoalInput input) async {
    createdStrengthGoals.add(input);
    if (shouldFail) {
      emit(
        state.copyWith(
          error: const Nullable(
            ErrorState(
              type: 'operationFailure',
              description: 'Failed to create strength goal',
            ),
          ),
          isLoading: false,
        ),
      );
      return false;
    }

    emit(state.copyWith(isLoading: false, error: const Nullable(null)));
    return true;
  }

  @override
  Future<bool> updateStrengthGoal(int id, StrengthGoalInput input) async {
    updatedStrengthGoals.add((id, input));
    if (shouldFail) {
      emit(
        state.copyWith(
          error: const Nullable(
            ErrorState(
              type: 'operationFailure',
              description: 'Failed to update strength goal',
            ),
          ),
          isLoading: false,
        ),
      );
      return false;
    }

    emit(state.copyWith(isLoading: false, error: const Nullable(null)));
    return true;
  }

  @override
  Future<void> getActiveCardioGoal({int? exerciseId}) async {
    getActiveCardioGoalCalls++;
  }

  @override
  Future<void> getCardioGoals({
    int? exerciseId,
    bool skipInProgress = false,
    int limit = 20,
    int offset = 0,
  }) async {
    getCardioGoalsCalls.add((limit, offset));
  }

  @override
  Future<bool> createCardioGoal(CardioGoalInput input) async {
    createdCardioGoals.add(input);
    if (shouldFail) {
      emit(
        state.copyWith(
          error: const Nullable(
            ErrorState(
              type: 'operationFailure',
              description: 'Failed to create cardio goal',
            ),
          ),
          isLoading: false,
        ),
      );
      return false;
    }

    emit(state.copyWith(isLoading: false, error: const Nullable(null)));
    return true;
  }

  @override
  Future<bool> updateCardioGoal(int id, CardioGoalInput input) async {
    updatedCardioGoals.add((id, input));
    if (shouldFail) {
      emit(
        state.copyWith(
          error: const Nullable(
            ErrorState(
              type: 'operationFailure',
              description: 'Failed to update cardio goal',
            ),
          ),
          isLoading: false,
        ),
      );
      return false;
    }

    emit(state.copyWith(isLoading: false, error: const Nullable(null)));
    return true;
  }

  @override
  Future<bool> completeCardioGoal(int id) async {
    completedCardioGoalIds.add(id);
    if (shouldFail) {
      emit(
        state.copyWith(
          error: const Nullable(
            ErrorState(
              type: 'operationFailure',
              description: 'Failed to complete cardio goal',
            ),
          ),
          isLoading: false,
        ),
      );
      return false;
    }

    emit(state.copyWith(isLoading: false, error: const Nullable(null)));
    return true;
  }

  @override
  Future<bool> deleteCardioGoal(int id) async {
    deletedCardioGoalIds.add(id);
    if (shouldFail) {
      emit(
        state.copyWith(
          error: const Nullable(
            ErrorState(
              type: 'operationFailure',
              description: 'Failed to delete cardio goal',
            ),
          ),
          isLoading: false,
        ),
      );
      return false;
    }

    emit(state.copyWith(isLoading: false, error: const Nullable(null)));
    return true;
  }
}

ExerciseDto _sampleExercise({
  int id = 1,
  String name = 'Bench Press',
  CreatedBy createdBy = CreatedBy.system,
  PictureDto? picture,
  VideoDto? video,
}) {
  return ExerciseDto(
    id: id,
    name: name,
    description: 'Press bar upward',
    picture: picture,
    video: video,
    details: const StrengthExerciseDetails(
      muscleGroup: MuscleGroup.push,
      muscles: TargetMuscles(
        primary: {Muscle.chest},
        secondary: {Muscle.triceps},
      ),
      weightProgress: ExerciseWeightProgress.positive,
    ),
    equipments: const [
      EquipmentDto(id: 1, name: 'Barbell', createdBy: CreatedBy.system),
    ],
    difficulty: Difficulty.intermediate,
    isFavorite: true,
    createdBy: createdBy,
  );
}

void main() {
  setUpAll(setUpFakeYoutubePlayerPlatform);

  testWidgets(
    'ExercisesListScreen FAB opens ExerciseEditScreen, creates exercise, and closes screen',
    (tester) async {
      final cubit = _FakeExerciseCubit(initialExercise: _sampleExercise());
      addTearDown(cubit.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseCubit>.value(value: cubit),
            BlocProvider<EditorDraftCubit>(
              create: (_) => createInMemoryEditorDraftCubit(),
            ),
          ],
          child: const MaterialApp(home: ExercisesListScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('exercise-add')));
      await tester.pumpAndSettle();

      expect(find.byType(ExerciseEditScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('draft-form-save')), findsOneWidget);

      await tester.enterText(
        find.descendant(
          of: find.byType(ExerciseEditScreen),
          matching: find.byWidgetPredicate(
            (w) => w is TextField && w.decoration?.labelText == 'Name',
          ),
        ),
        'Incline Dumbbell Press',
      );
      await tester.tap(
        find.descendant(
          of: find.byType(ExerciseEditScreen),
          matching: find.byType(DropdownButtonFormField<MuscleGroup?>),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Push').last);
      await tester.pumpAndSettle();

      final saveButton = find.byKey(const ValueKey('draft-form-save'));
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(cubit.createdInputs, hasLength(1));
      expect(cubit.createdInputs.first.name, 'Incline Dumbbell Press');
      final createdDetails =
          cubit.createdInputs.first.details as StrengthExerciseDetails;
      expect(createdDetails.muscleGroup, MuscleGroup.push);
      expect(find.byType(ExerciseEditScreen), findsNothing);
      expect(find.text('Incline Dumbbell Press'), findsOneWidget);
    },
  );

  testWidgets(
    'Failed exercise creation keeps ExerciseEditScreen open and displays error',
    (tester) async {
      final cubit = _FakeExerciseCubit(
        shouldFail: true,
        initialExercise: _sampleExercise(),
      );
      addTearDown(cubit.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseCubit>.value(value: cubit),
            BlocProvider<EditorDraftCubit>(
              create: (_) => createInMemoryEditorDraftCubit(),
            ),
          ],
          child: const MaterialApp(home: ExercisesListScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('exercise-add')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.descendant(
          of: find.byType(ExerciseEditScreen),
          matching: find.byWidgetPredicate(
            (w) => w is TextField && w.decoration?.labelText == 'Name',
          ),
        ),
        'Incline Dumbbell Press',
      );
      await tester.tap(
        find.descendant(
          of: find.byType(ExerciseEditScreen),
          matching: find.byType(DropdownButtonFormField<MuscleGroup?>),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Push').last);
      await tester.pumpAndSettle();

      final saveButton = find.byKey(const ValueKey('draft-form-save'));
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(find.byType(ExerciseEditScreen), findsOneWidget);
      expect(find.text('Failed to create exercise'), findsOneWidget);
    },
  );

  testWidgets(
    'ExerciseDetailScreen edit button opens ExerciseEditScreen, updates exercise preserving media, and closes screen',
    (tester) async {
      final existing = _sampleExercise(
        id: 12,
        name: 'Larsen Press',
        createdBy: CreatedBy.user,
        picture: const PictureDto(
          storage: PictureStorage.files,
          uri: 'larsen.png',
        ),
        video: const VideoDto(
          uri: 'https://youtu.be/dQw4w9WgXcQ',
          platform: VideoPlatform.youtube,
        ),
      );
      final cubit = _FakeExerciseCubit(initialExercise: existing);
      addTearDown(cubit.close);

      final router = GoRouter(
        initialLocation: '/exercises/12',
        routes: [
          GoRoute(
            path: '/exercises/:id/edit',
            builder: (_, state) => ExerciseEditScreen.edit(
              exerciseId: int.parse(state.pathParameters['id']!),
            ),
          ),
          GoRoute(
            path: '/exercises/:id',
            builder: (_, _) => const ExerciseDetailScreen(exerciseId: 12),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseCubit>.value(value: cubit),
            BlocProvider<EditorDraftCubit>(
              create: (_) => createInMemoryEditorDraftCubit(),
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(AppVideoPlayer), findsOneWidget);

      final editButton = find.text('EDIT');
      await tester.ensureVisible(editButton);
      await tester.tap(editButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();

      expect(find.byType(ExerciseEditScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('draft-form-save')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(ExerciseEditScreen),
          matching: find.text('Larsen Press'),
        ),
        findsOneWidget,
      );

      await tester.enterText(
        find.descendant(
          of: find.byType(ExerciseEditScreen),
          matching: find.byWidgetPredicate(
            (w) => w is TextField && w.decoration?.labelText == 'Name',
          ),
        ),
        'Spoto Press',
      );
      final saveButton = find.byKey(const ValueKey('draft-form-save'));
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(cubit.updatedCalls, hasLength(1));
      final (updatedId, updatedInput) = cubit.updatedCalls.first;
      expect(updatedId, 12);
      expect(updatedInput.name, 'Spoto Press');
      expect(
        (updatedInput.details as StrengthExerciseDetails).muscleGroup,
        MuscleGroup.push,
      );
      expect(updatedInput.isFavorite, isTrue);
      expect(updatedInput.picture.value?.uri, 'larsen.png');
      expect(updatedInput.picture.value?.storage, PictureStorage.files);
      expect(updatedInput.video.value?.uri, 'https://youtu.be/dQw4w9WgXcQ');
      expect(updatedInput.video.value?.platform, VideoPlatform.youtube);
      expect(find.byType(ExerciseEditScreen), findsNothing);
      expect(find.textContaining('SPOTO PRESS'), findsOneWidget);
    },
  );

  testWidgets(
    'Failed exercise update keeps ExerciseEditScreen open and displays error',
    (tester) async {
      final existing = _sampleExercise(
        id: 12,
        name: 'Larsen Press',
        createdBy: CreatedBy.user,
      );
      final cubit = _FakeExerciseCubit(
        shouldFail: true,
        initialExercise: existing,
      );
      addTearDown(cubit.close);

      final router = GoRouter(
        initialLocation: '/exercises/12',
        routes: [
          GoRoute(
            path: '/exercises/:id/edit',
            builder: (_, state) => ExerciseEditScreen.edit(
              exerciseId: int.parse(state.pathParameters['id']!),
            ),
          ),
          GoRoute(
            path: '/exercises/:id',
            builder: (_, _) => const ExerciseDetailScreen(exerciseId: 12),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseCubit>.value(value: cubit),
            BlocProvider<EditorDraftCubit>(
              create: (_) => createInMemoryEditorDraftCubit(),
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      final editButton = find.text('EDIT');
      await tester.ensureVisible(editButton);
      await tester.tap(editButton);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.descendant(
          of: find.byType(ExerciseEditScreen),
          matching: find.byWidgetPredicate(
            (w) => w is TextField && w.decoration?.labelText == 'Name',
          ),
        ),
        'Spoto Press',
      );
      final saveButton = find.byKey(const ValueKey('draft-form-save'));
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(find.byType(ExerciseEditScreen), findsOneWidget);
      expect(find.textContaining('Failed to update exercise'), findsOneWidget);
    },
  );

  testWidgets(
    'ExerciseEditScreen validates YouTube URL and saves valid VideoData',
    (tester) async {
      final cubit = _FakeExerciseCubit(initialExercise: _sampleExercise());
      addTearDown(cubit.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseCubit>.value(value: cubit),
            BlocProvider<EditorDraftCubit>(
              create: (_) => createInMemoryEditorDraftCubit(),
            ),
          ],
          child: const MaterialApp(home: ExercisesListScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('exercise-add')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.descendant(
          of: find.byType(ExerciseEditScreen),
          matching: find.byWidgetPredicate(
            (w) => w is TextField && w.decoration?.labelText == 'Name',
          ),
        ),
        'Overhead Press',
      );
      await tester.tap(
        find.descendant(
          of: find.byType(ExerciseEditScreen),
          matching: find.byType(DropdownButtonFormField<MuscleGroup?>),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Push').last);
      await tester.pumpAndSettle();

      final videoField = find.descendant(
        of: find.byType(ExerciseEditScreen),
        matching: find.byWidgetPredicate(
          (w) =>
              w is TextField && w.decoration?.labelText == 'YouTube Video URL',
        ),
      );

      // Invalid URL blocks submission
      await tester.enterText(videoField, 'https://vimeo.com/123456');
      final saveButton = find.byKey(const ValueKey('draft-form-save'));
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(cubit.createdInputs, isEmpty);
      expect(
        find.text('Please enter a valid YouTube video URL'),
        findsOneWidget,
      );
      expect(find.byType(ExerciseEditScreen), findsOneWidget);

      // Valid YouTube URL succeeds
      await tester.enterText(
        videoField,
        'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
      );
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(cubit.createdInputs, hasLength(1));
      expect(
        cubit.createdInputs.first.video.value?.uri,
        'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
      );
      expect(
        cubit.createdInputs.first.video.value?.platform,
        VideoPlatform.youtube,
      );
      expect(find.byType(ExerciseEditScreen), findsNothing);
    },
  );

  testWidgets('ExerciseEditScreen allows clearing existing YouTube URL', (
    tester,
  ) async {
    final existing = _sampleExercise(
      id: 15,
      name: 'Romanian Deadlift',
      createdBy: CreatedBy.user,
      video: const VideoDto(
        uri: 'https://youtu.be/dQw4w9WgXcQ',
        platform: VideoPlatform.youtube,
      ),
    );
    final cubit = _FakeExerciseCubit(initialExercise: existing);
    addTearDown(cubit.close);

    final router = GoRouter(
      initialLocation: '/exercises/15',
      routes: [
        GoRoute(
          path: '/exercises/:id/edit',
          builder: (_, state) => ExerciseEditScreen.edit(
            exerciseId: int.parse(state.pathParameters['id']!),
          ),
        ),
        GoRoute(
          path: '/exercises/:id',
          builder: (_, _) => const ExerciseDetailScreen(exerciseId: 15),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<ExerciseCubit>.value(value: cubit),
          BlocProvider<EditorDraftCubit>(
            create: (_) => createInMemoryEditorDraftCubit(),
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final editButton = find.text('EDIT');
    await tester.ensureVisible(editButton);
    await tester.tap(editButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();

    final clearButton = find.byIcon(Icons.clear);
    expect(clearButton, findsOneWidget);
    await tester.tap(clearButton);
    await tester.pump();

    final saveButton = find.byKey(const ValueKey('draft-form-save'));
    await tester.ensureVisible(saveButton);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    expect(cubit.updatedCalls, hasLength(1));
    expect(cubit.updatedCalls.first.$2.video.value, isNull);
    expect(find.byType(AppVideoPlayer), findsNothing);
  });

  testWidgets(
    'ExerciseEditScreen adds primary and secondary muscles for Pull group and filters incompatible muscles when switching group',
    (tester) async {
      final cubit = _FakeExerciseCubit(initialExercise: _sampleExercise());
      addTearDown(cubit.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseCubit>.value(value: cubit),
            BlocProvider<EditorDraftCubit>(
              create: (_) => createInMemoryEditorDraftCubit(),
            ),
          ],
          child: const MaterialApp(home: ExercisesListScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('exercise-add')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.descendant(
          of: find.byType(ExerciseEditScreen),
          matching: find.byWidgetPredicate(
            (w) => w is TextField && w.decoration?.labelText == 'Name',
          ),
        ),
        'Barbell Row',
      );

      final muscleGroupDropdown = find.descendant(
        of: find.byType(ExerciseEditScreen),
        matching: find.byType(DropdownButtonFormField<MuscleGroup?>),
      );
      await tester.tap(muscleGroupDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pull').last);
      await tester.pumpAndSettle();

      // Tapping Add Muscle for primary and secondary should pick Pull muscles
      // (not Muscle.chest) and render without dropdown assertion errors.
      final addMuscleButtons = find.descendant(
        of: find.byType(ExerciseEditScreen),
        matching: find.text('Add Muscle'),
      );
      expect(addMuscleButtons, findsNWidgets(2));

      await tester.ensureVisible(addMuscleButtons.at(0));
      await tester.tap(addMuscleButtons.at(0));
      await tester.pumpAndSettle();

      await tester.ensureVisible(addMuscleButtons.at(1));
      await tester.tap(addMuscleButtons.at(1));
      await tester.pumpAndSettle();

      expect(find.byType(DropdownButtonFormField<Muscle?>), findsNWidgets(2));

      // Switching MuscleGroup to Legs clears incompatible Pull muscles.
      await tester.ensureVisible(muscleGroupDropdown);
      await tester.tap(muscleGroupDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Legs').last);
      await tester.pumpAndSettle();

      expect(find.byType(DropdownButtonFormField<Muscle?>), findsNothing);

      // Re-add a Legs primary muscle and submit.
      await tester.ensureVisible(addMuscleButtons.at(0));
      await tester.tap(addMuscleButtons.at(0));
      await tester.pumpAndSettle();

      final saveButton = find.byKey(const ValueKey('draft-form-save'));
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(cubit.createdInputs, hasLength(1));
      final createdDetails =
          cubit.createdInputs.first.details as StrengthExerciseDetails;
      expect(createdDetails.muscleGroup, MuscleGroup.legs);
      expect(createdDetails.muscles.primary, {Muscle.quadriceps});
      expect(createdDetails.muscles.secondary, isEmpty);
    },
  );

  testWidgets(
    'ExerciseEditScreen renders exercises with secondary muscles outside MuscleGroup',
    (tester) async {
      final existing = ExerciseDto(
        id: 21,
        name: 'Barbell Deadlift',
        description: 'Lift bar from floor',
        details: const StrengthExerciseDetails(
          muscleGroup: MuscleGroup.legs,
          muscles: TargetMuscles(
            primary: {Muscle.hamstrings, Muscle.glutes},
            secondary: {Muscle.lowerBack, Muscle.forearms},
          ),
          weightProgress: ExerciseWeightProgress.positive,
        ),
        equipments: const [],
        difficulty: Difficulty.intermediate,
        isFavorite: false,
        createdBy: CreatedBy.user,
      );
      final cubit = _FakeExerciseCubit(initialExercise: existing);
      addTearDown(cubit.close);

      final router = GoRouter(
        initialLocation: '/exercises/21',
        routes: [
          GoRoute(
            path: '/exercises/:id/edit',
            builder: (_, state) => ExerciseEditScreen.edit(
              exerciseId: int.parse(state.pathParameters['id']!),
            ),
          ),
          GoRoute(
            path: '/exercises/:id',
            builder: (_, _) => const ExerciseDetailScreen(exerciseId: 21),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseCubit>.value(value: cubit),
            BlocProvider<EditorDraftCubit>(
              create: (_) => createInMemoryEditorDraftCubit(),
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      final editButton = find.text('EDIT');
      await tester.ensureVisible(editButton);
      await tester.tap(editButton);
      await tester.pumpAndSettle();

      expect(find.byType(ExerciseEditScreen), findsOneWidget);
      expect(find.byType(DropdownButtonFormField<Muscle?>), findsNWidgets(4));
    },
  );

  testWidgets(
    'ExerciseDetailScreen Create Goal button uses trophy icon, hides exercise dropdown, creates goal, and pushes to strength goals page',
    (tester) async {
      final exercise = _sampleExercise(id: 33, name: 'Overhead Press');
      final exerciseCubit = _FakeExerciseCubit(initialExercise: exercise);
      final recordCubit = _FakeExerciseRecordCubit();
      final profileCubit = _FakeProfileCubit();
      addTearDown(exerciseCubit.close);
      addTearDown(recordCubit.close);
      addTearDown(profileCubit.close);

      final router = GoRouter(
        initialLocation: '/exercises/33',
        routes: [
          GoRoute(
            path: '/exercises/:id',
            builder: (_, _) => const ExerciseDetailScreen(exerciseId: 33),
          ),
          GoRoute(
            path: Routes.exerciseGoals.name,
            builder: (_, _) =>
                const Scaffold(body: Text('Strength Goals Destination')),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseCubit>.value(value: exerciseCubit),
            BlocProvider<ExerciseRecordCubit>.value(value: recordCubit),
            BlocProvider<ProfileCubit>.value(value: profileCubit),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      final createGoalBtn = find.byKey(
        const ValueKey('exercise-create-goal-button'),
      );
      expect(createGoalBtn, findsOneWidget);
      expect(
        find.descendant(
          of: createGoalBtn,
          matching: find.byIcon(Icons.emoji_events),
        ),
        findsOneWidget,
      );

      await tester.ensureVisible(createGoalBtn);
      await tester.tap(createGoalBtn);
      await tester.pumpAndSettle();

      expect(find.byType(CreateStrengthGoalModal), findsOneWidget);
      expect(
        find.byKey(const ValueKey('strength-goal-exercise-dropdown')),
        findsNothing,
      );
      expect(exerciseCubit.getExercisesCalls, 0);

      await tester.enterText(
        find.byKey(const ValueKey('strength-goal-weight-input')),
        '80',
      );
      await tester.enterText(
        find.byKey(const ValueKey('strength-goal-reps-input')),
        '5',
      );
      await tester.tap(
        find.byKey(const ValueKey('strength-goal-submit-button')),
      );
      await tester.pumpAndSettle();

      expect(recordCubit.createdStrengthGoals, hasLength(1));
      expect(recordCubit.createdStrengthGoals.first.exerciseId, 33);
      expect(recordCubit.createdStrengthGoals.first.targetWeight, 80000);
      expect(recordCubit.createdStrengthGoals.first.targetReps, 5);
      expect(recordCubit.createdStrengthGoals.first.targetMaxStrength, 93333);
      expect(find.byType(CreateStrengthGoalModal), findsNothing);
      expect(find.text('Strength Goals Destination'), findsOneWidget);
    },
  );

  testWidgets(
    'ExerciseDetailScreen cancelling CreateStrengthGoalModal does not push to strength goals page',
    (tester) async {
      final exercise = _sampleExercise(id: 34, name: 'Barbell Squat');
      final exerciseCubit = _FakeExerciseCubit(initialExercise: exercise);
      final recordCubit = _FakeExerciseRecordCubit();
      final profileCubit = _FakeProfileCubit();
      addTearDown(exerciseCubit.close);
      addTearDown(recordCubit.close);
      addTearDown(profileCubit.close);

      final router = GoRouter(
        initialLocation: '/exercises/34',
        routes: [
          GoRoute(
            path: '/exercises/:id',
            builder: (_, _) => const ExerciseDetailScreen(exerciseId: 34),
          ),
          GoRoute(
            path: Routes.exerciseGoals.name,
            builder: (_, _) =>
                const Scaffold(body: Text('Strength Goals Destination')),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseCubit>.value(value: exerciseCubit),
            BlocProvider<ExerciseRecordCubit>.value(value: recordCubit),
            BlocProvider<ProfileCubit>.value(value: profileCubit),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      final createGoalBtn = find.byKey(
        const ValueKey('exercise-create-goal-button'),
      );
      await tester.ensureVisible(createGoalBtn);
      await tester.tap(createGoalBtn);
      await tester.pumpAndSettle();

      expect(find.byType(CreateStrengthGoalModal), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      expect(find.byType(CreateStrengthGoalModal), findsNothing);
      expect(recordCubit.createdStrengthGoals, isEmpty);
      expect(find.text('Strength Goals Destination'), findsNothing);
      expect(find.byType(ExerciseDetailScreen), findsOneWidget);
    },
  );

  testWidgets(
    'Failed strength goal creation keeps CreateStrengthGoalModal open and does not push to records page',
    (tester) async {
      final exercise = _sampleExercise(id: 35, name: 'Deadlift');
      final exerciseCubit = _FakeExerciseCubit(initialExercise: exercise);
      final recordCubit = _FakeExerciseRecordCubit(shouldFail: true);
      final profileCubit = _FakeProfileCubit();
      addTearDown(exerciseCubit.close);
      addTearDown(recordCubit.close);
      addTearDown(profileCubit.close);

      final router = GoRouter(
        initialLocation: '/exercises/35',
        routes: [
          GoRoute(
            path: '/exercises/:id',
            builder: (_, _) => const ExerciseDetailScreen(exerciseId: 35),
          ),
          GoRoute(
            path: Routes.exerciseGoals.name,
            builder: (_, _) =>
                const Scaffold(body: Text('Strength Goals Destination')),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseCubit>.value(value: exerciseCubit),
            BlocProvider<ExerciseRecordCubit>.value(value: recordCubit),
            BlocProvider<ProfileCubit>.value(value: profileCubit),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      final createGoalBtn = find.byKey(
        const ValueKey('exercise-create-goal-button'),
      );
      await tester.ensureVisible(createGoalBtn);
      await tester.tap(createGoalBtn);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('strength-goal-weight-input')),
        '140',
      );
      await tester.enterText(
        find.byKey(const ValueKey('strength-goal-reps-input')),
        '5',
      );
      await tester.tap(
        find.byKey(const ValueKey('strength-goal-submit-button')),
      );
      await tester.pumpAndSettle();

      expect(recordCubit.createdStrengthGoals, hasLength(1));
      expect(find.byType(CreateStrengthGoalModal), findsOneWidget);
      expect(find.text('Failed to create strength goal'), findsOneWidget);
      expect(find.text('Strength Goals Destination'), findsNothing);
    },
  );

  testWidgets(
    'CreateStrengthGoalModal without exerciseId displays and validates exercise dropdown',
    (tester) async {
      final exercise = _sampleExercise(id: 1, name: 'Bench Press');
      final exerciseCubit = _FakeExerciseCubit(initialExercise: exercise);
      final recordCubit = _FakeExerciseRecordCubit();
      final profileCubit = _FakeProfileCubit();
      addTearDown(exerciseCubit.close);
      addTearDown(recordCubit.close);
      addTearDown(profileCubit.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseCubit>.value(value: exerciseCubit),
            BlocProvider<ExerciseRecordCubit>.value(value: recordCubit),
            BlocProvider<ProfileCubit>.value(value: profileCubit),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) =>
                  Scaffold(body: const CreateStrengthGoalModal()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('strength-goal-exercise-dropdown')),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const ValueKey('strength-goal-weight-input')),
        '100',
      );
      await tester.enterText(
        find.byKey(const ValueKey('strength-goal-reps-input')),
        '5',
      );
      await tester.tap(
        find.byKey(const ValueKey('strength-goal-submit-button')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Please select an exercise'), findsOneWidget);
      expect(recordCubit.createdStrengthGoals, isEmpty);
    },
  );

  testWidgets(
    'CreateStrengthGoalModal allows omitting name and submits Nullable(null)',
    (tester) async {
      final exercise = _sampleExercise(id: 1, name: 'Bench Press');
      final exerciseCubit = _FakeExerciseCubit(initialExercise: exercise);
      final recordCubit = _FakeExerciseRecordCubit();
      final profileCubit = _FakeProfileCubit();
      addTearDown(exerciseCubit.close);
      addTearDown(recordCubit.close);
      addTearDown(profileCubit.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseCubit>.value(value: exerciseCubit),
            BlocProvider<ExerciseRecordCubit>.value(value: recordCubit),
            BlocProvider<ProfileCubit>.value(value: profileCubit),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) =>
                  Scaffold(body: const CreateStrengthGoalModal(exerciseId: 1)),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('strength-goal-weight-input')),
        '100',
      );
      await tester.enterText(
        find.byKey(const ValueKey('strength-goal-reps-input')),
        '3',
      );
      await tester.tap(
        find.byKey(const ValueKey('strength-goal-submit-button')),
      );
      await tester.pumpAndSettle();

      expect(recordCubit.createdStrengthGoals, hasLength(1));
      expect(recordCubit.createdStrengthGoals.first.name.value, isNull);
      expect(recordCubit.createdStrengthGoals.first.targetMaxStrength, 105882);
    },
  );

  testWidgets(
    'CreateStrengthGoalModal has no starting values and auto-calculates read-only Target 1RM',
    (tester) async {
      final exercise = _sampleExercise(id: 1, name: 'Bench Press');
      final exerciseCubit = _FakeExerciseCubit(initialExercise: exercise);
      final recordCubit = _FakeExerciseRecordCubit();
      final profileCubit = _FakeProfileCubit();
      addTearDown(exerciseCubit.close);
      addTearDown(recordCubit.close);
      addTearDown(profileCubit.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseCubit>.value(value: exerciseCubit),
            BlocProvider<ExerciseRecordCubit>.value(value: recordCubit),
            BlocProvider<ProfileCubit>.value(value: profileCubit),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) =>
                  Scaffold(body: const CreateStrengthGoalModal(exerciseId: 1)),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      TextField fieldOf(String key) => tester.widget<TextField>(
        find.descendant(
          of: find.byKey(ValueKey(key)),
          matching: find.byType(TextField),
        ),
      );

      expect(fieldOf('strength-goal-weight-input').controller!.text, isEmpty);
      expect(fieldOf('strength-goal-reps-input').controller!.text, isEmpty);
      expect(
        fieldOf('strength-goal-max-strength-input').controller!.text,
        isEmpty,
      );
      expect(fieldOf('strength-goal-name-input').controller!.text, isEmpty);
      expect(fieldOf('strength-goal-max-strength-input').readOnly, isTrue);

      await tester.tap(
        find.byKey(const ValueKey('strength-goal-submit-button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Required'), findsNWidgets(2));
      expect(recordCubit.createdStrengthGoals, isEmpty);

      await tester.enterText(
        find.byKey(const ValueKey('strength-goal-weight-input')),
        '100',
      );
      await tester.enterText(
        find.byKey(const ValueKey('strength-goal-reps-input')),
        '10',
      );
      await tester.pump();
      expect(
        fieldOf('strength-goal-max-strength-input').controller!.text,
        '133.3',
      );

      await tester.enterText(
        find.byKey(const ValueKey('strength-goal-reps-input')),
        '11',
      );
      await tester.pump();
      expect(
        fieldOf('strength-goal-max-strength-input').controller!.text,
        isEmpty,
      );

      await tester.tap(
        find.byKey(const ValueKey('strength-goal-submit-button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Must be between 1 and 10'), findsOneWidget);
      expect(recordCubit.createdStrengthGoals, isEmpty);

      await tester.enterText(
        find.byKey(const ValueKey('strength-goal-reps-input')),
        '1',
      );
      await tester.pump();
      expect(
        fieldOf('strength-goal-max-strength-input').controller!.text,
        '100.0',
      );
    },
  );

  testWidgets(
    'CreateStrengthGoalModal calculates Target 1RM in lbs for imperial units and stores grams',
    (tester) async {
      final exercise = _sampleExercise(id: 1, name: 'Squat');
      final exerciseCubit = _FakeExerciseCubit(initialExercise: exercise);
      final recordCubit = _FakeExerciseRecordCubit();
      final profileCubit = _FakeProfileCubit(units: Units.imperial);
      addTearDown(exerciseCubit.close);
      addTearDown(recordCubit.close);
      addTearDown(profileCubit.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseCubit>.value(value: exerciseCubit),
            BlocProvider<ExerciseRecordCubit>.value(value: recordCubit),
            BlocProvider<ProfileCubit>.value(value: profileCubit),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) =>
                  Scaffold(body: const CreateStrengthGoalModal(exerciseId: 1)),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('strength-goal-weight-input')),
        '225',
      );
      await tester.enterText(
        find.byKey(const ValueKey('strength-goal-reps-input')),
        '5',
      );
      await tester.pump();

      final maxStrengthField = tester.widget<TextField>(
        find.descendant(
          of: find.byKey(const ValueKey('strength-goal-max-strength-input')),
          matching: find.byType(TextField),
        ),
      );
      expect(maxStrengthField.controller!.text, '262.5');
      expect(find.text('Target 1RM (lbs)'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey('strength-goal-submit-button')),
      );
      await tester.pumpAndSettle();

      expect(recordCubit.createdStrengthGoals, hasLength(1));
      expect(recordCubit.createdStrengthGoals.first.targetWeight, 102058);
      expect(recordCubit.createdStrengthGoals.first.targetMaxStrength, 119068);
    },
  );

  testWidgets(
    'EditStrengthGoalModal allows clearing existing goal name and auto-calculates Target 1RM',
    (tester) async {
      final exerciseCubit = _FakeExerciseCubit();
      final recordCubit = _FakeExerciseRecordCubit();
      final profileCubit = _FakeProfileCubit();
      addTearDown(exerciseCubit.close);
      addTearDown(recordCubit.close);
      addTearDown(profileCubit.close);

      final existingGoal = StrengthGoalDto(
        id: 7,
        name: 'Summer PR',
        targetReps: 5,
        targetWeight: 100000,
        targetMaxStrength: 116667,
        exerciseId: 1,
        status: ProgressStatus.inProgress,
        startDate: DateTime(2026, 10, 1),
      );

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseCubit>.value(value: exerciseCubit),
            BlocProvider<ExerciseRecordCubit>.value(value: recordCubit),
            BlocProvider<ProfileCubit>.value(value: profileCubit),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: EditStrengthGoalModal(existingGoal: existingGoal),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Summer PR'), findsOneWidget);
      final maxStrengthField = tester.widget<TextField>(
        find.descendant(
          of: find.byKey(const ValueKey('strength-goal-max-strength-input')),
          matching: find.byType(TextField),
        ),
      );
      expect(maxStrengthField.controller!.text, '116.7');

      await tester.enterText(
        find.byKey(const ValueKey('strength-goal-name-input')),
        '   ',
      );
      await tester.tap(
        find.byKey(const ValueKey('strength-goal-submit-button')),
      );
      await tester.pumpAndSettle();

      expect(recordCubit.updatedStrengthGoals, hasLength(1));
      expect(recordCubit.updatedStrengthGoals.first.$1, 7);
      expect(recordCubit.updatedStrengthGoals.first.$2.name.value, isNull);
      expect(
        recordCubit.updatedStrengthGoals.first.$2.targetMaxStrength,
        116667,
      );
    },
  );

  testWidgets(
    'ActiveStrengthGoalCard and StrengthGoalHistoryList handle unnamed goals and display 1RM in user units',
    (tester) async {
      final activeGoal = StrengthGoalDto(
        id: 1,
        name: null,
        targetReps: 8,
        targetWeight: 90000,
        targetMaxStrength: 114000,
        exerciseId: 1,
        status: ProgressStatus.inProgress,
        startDate: DateTime(2025, 10, 10),
      );
      final pastUnnamedGoal = StrengthGoalDto(
        id: 2,
        name: null,
        targetReps: 5,
        targetWeight: 80000,
        targetMaxStrength: 93333,
        exerciseId: 1,
        status: ProgressStatus.completed,
        startDate: DateTime(2025, 9, 1),
        completedAt: DateTime(2025, 9, 20),
      );
      final pastNamedGoal = StrengthGoalDto(
        id: 3,
        name: 'Autumn Peak',
        targetReps: 3,
        targetWeight: 100000,
        targetMaxStrength: 105882,
        exerciseId: 1,
        status: ProgressStatus.abandoned,
        startDate: DateTime(2025, 8, 1),
      );

      final recordCubit = _FakeExerciseRecordCubit(
        activeStrengthGoal: activeGoal,
        strengthGoals: [activeGoal, pastUnnamedGoal, pastNamedGoal],
      );
      final profileCubit = _FakeProfileCubit();
      addTearDown(recordCubit.close);
      addTearDown(profileCubit.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseRecordCubit>.value(value: recordCubit),
            BlocProvider<ProfileCubit>.value(value: profileCubit),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) {
                return const Scaffold(
                  body: SingleChildScrollView(
                    child: Column(
                      children: [
                        ActiveStrengthGoalCard(),
                        StrengthGoalHistoryList(shrinkWrap: true),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Latest Active Goal'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('active-strength-goal-complete-btn')),
        findsNothing,
      );
      expect(find.text('Complete Goal'), findsNothing);
      expect(
        find.byKey(const ValueKey('active-strength-goal-delete-btn')),
        findsOneWidget,
      );
      expect(find.text(' 90.00 KG'), findsOneWidget);
      expect(find.text('114.00 KG'), findsOneWidget);
      expect(find.textContaining('Started: 10/10/2025'), findsOneWidget);
      expect(find.byType(ProgressStatusBadge), findsNWidgets(3));
      expect(find.text('In Progress'), findsOneWidget);
      expect(find.text('Completed'), findsOneWidget);
      expect(find.text('Abandoned'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(StrengthGoalHistoryList),
          matching: find.byType(AppCard),
        ),
        findsNWidgets(2),
      );
      expect(
        find.text(
          ' ${Formatters.formatRelativeDate(Units.metric, DateTime(2025, 9, 20))}',
        ),
        findsOneWidget,
      );
      expect(find.text(' 80.00 KG'), findsOneWidget);
      expect(find.text('93.33 KG'), findsOneWidget);
      expect(find.text(' Autumn Peak'), findsOneWidget);
      expect(find.text(' 100.00 KG'), findsOneWidget);
      expect(find.text('105.88 KG'), findsOneWidget);

      final containers = tester.widgetList<Container>(find.byType(Container));
      for (final container in containers) {
        final decoration = container.decoration;
        if (decoration is BoxDecoration) {
          expect(
            decoration.borderRadius == null ||
                decoration.borderRadius == BorderRadius.zero,
            isTrue,
          );
        }
      }
      expect(find.byIcon(Icons.sports_gymnastics), findsNothing);
    },
  );

  testWidgets(
    'ActiveStrengthGoalCard and StrengthGoalHistoryList display exercise names only when populated',
    (tester) async {
      final bench = _sampleExercise(id: 1, name: 'Bench Press');
      final squat = _sampleExercise(id: 2, name: 'Back Squat');
      final incline = _sampleExercise(id: 3, name: 'Incline Press');

      final activeGoal = StrengthGoalDto(
        id: 1,
        name: 'Summer Goal',
        targetReps: 5,
        targetWeight: 100000,
        targetMaxStrength: 116667,
        exerciseId: 1,
        status: ProgressStatus.inProgress,
        startDate: DateTime(2025, 10, 10),
        exercise: bench,
      );
      final pastUnnamedGoal = StrengthGoalDto(
        id: 2,
        name: null,
        targetReps: 5,
        targetWeight: 140000,
        targetMaxStrength: 163333,
        exerciseId: 2,
        status: ProgressStatus.completed,
        startDate: DateTime(2025, 9, 1),
        completedAt: DateTime(2025, 9, 20),
        exercise: squat,
      );
      final pastNamedGoal = StrengthGoalDto(
        id: 3,
        name: 'Autumn Peak',
        targetReps: 3,
        targetWeight: 90000,
        targetMaxStrength: 95294,
        exerciseId: 3,
        status: ProgressStatus.abandoned,
        startDate: DateTime(2025, 8, 1),
        exercise: incline,
      );

      final recordCubit = _FakeExerciseRecordCubit(
        activeStrengthGoal: activeGoal,
        strengthGoals: [activeGoal, pastUnnamedGoal, pastNamedGoal],
      );
      final profileCubit = _FakeProfileCubit();
      addTearDown(recordCubit.close);
      addTearDown(profileCubit.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseRecordCubit>.value(value: recordCubit),
            BlocProvider<ProfileCubit>.value(value: profileCubit),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) {
                return const Scaffold(
                  body: SingleChildScrollView(
                    child: Column(
                      children: [
                        ActiveStrengthGoalCard(),
                        StrengthGoalHistoryList(shrinkWrap: true),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.sports_gymnastics), findsNWidgets(3));
      expect(find.text(' Bench Press'), findsOneWidget);
      expect(find.text('Summer Goal'), findsOneWidget);
      expect(find.text(' Back Squat'), findsOneWidget);
      expect(find.text(' Incline Press'), findsOneWidget);
      expect(find.text('Autumn Peak'), findsOneWidget);
    },
  );

  testWidgets(
    'ExerciseGoalsListScreen uses core empty widgets, displays error SnackBar, and paginates history on scroll',
    (tester) async {
      final pastGoals = List.generate(
        10,
        (i) => StrengthGoalDto(
          id: i + 10,
          name: 'Past Goal ${i + 1}',
          targetReps: 5,
          targetWeight: 80000 + (i * 2500),
          targetMaxStrength: 93333 + (i * 2500),
          exerciseId: 1,
          status: ProgressStatus.completed,
          startDate: DateTime(2025, 1, 1 + i),
          completedAt: DateTime(2025, 2, 1 + i),
        ),
      );
      final emptyRecordCubit = _FakeExerciseRecordCubit();
      final profileCubit = _FakeProfileCubit();
      addTearDown(emptyRecordCubit.close);
      addTearDown(profileCubit.close);

      final emptyRouter = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const ExerciseGoalsListScreen(),
          ),
        ],
      );
      addTearDown(emptyRouter.dispose);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseRecordCubit>.value(value: emptyRecordCubit),
            BlocProvider<ProfileCubit>.value(value: profileCubit),
          ],
          child: MaterialApp.router(routerConfig: emptyRouter),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No active strength goal'), findsOneWidget);
      expect(find.byType(AppTextButton), findsOneWidget);
      expect(find.text('Goal History'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) => w is AppEmptyState && w.variant == AppEmptyStateVariant.inline,
        ),
        findsOneWidget,
      );
      expect(find.text('Empty history'), findsOneWidget);

      emptyRecordCubit.emitError('Failed to load goals');
      await tester.pumpAndSettle();
      expect(find.text('Failed to load goals'), findsOneWidget);

      final paginatedCubit = _FakeExerciseRecordCubit(
        strengthGoals: pastGoals,
        strengthGoalPagination: const StrengthGoalPagination(
          total: 25,
          limit: 10,
          offset: 0,
        ),
      );
      addTearDown(paginatedCubit.close);

      final paginatedRouter = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const ExerciseGoalsListScreen(),
          ),
        ],
      );
      addTearDown(paginatedRouter.dispose);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseRecordCubit>.value(value: paginatedCubit),
            BlocProvider<ProfileCubit>.value(value: profileCubit),
          ],
          child: MaterialApp.router(routerConfig: paginatedRouter),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(StrengthGoalHistoryList),
          matching: find.byType(AppCard),
        ),
        findsWidgets,
      );
      final historyListView = find.descendant(
        of: find.byType(StrengthGoalHistoryList),
        matching: find.byType(ListView),
      );
      await tester.ensureVisible(historyListView);
      await tester.pumpAndSettle();
      await tester.drag(historyListView, const Offset(0, -1200));
      await tester.pumpAndSettle();

      expect(
        paginatedCubit.getStrengthGoalsCalls.any((call) => call.$2 == 10),
        isTrue,
      );
    },
  );

  testWidgets(
    'ExerciseEditScreen switches to Cardio fields, validates empty unit, and submits CardioExerciseDetails',
    (tester) async {
      final cubit = _FakeExerciseCubit(initialExercise: _sampleExercise());
      addTearDown(cubit.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseCubit>.value(value: cubit),
            BlocProvider<EditorDraftCubit>(
              create: (_) => createInMemoryEditorDraftCubit(),
            ),
          ],
          child: const MaterialApp(home: ExercisesListScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('exercise-add')));
      await tester.pumpAndSettle();

      // Switch type toggle inside the form to Cardio.
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('exercise-form-type-toggle')),
          matching: find.text('Cardio'),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('exercise-form-cardio-mode')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('exercise-form-cardio-unit-type')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('exercise-form-cardio-unit')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(ExerciseEditScreen),
          matching: find.byType(DropdownButtonFormField<MuscleGroup?>),
        ),
        findsNothing,
      );

      await tester.enterText(
        find.descendant(
          of: find.byType(ExerciseEditScreen),
          matching: find.byWidgetPredicate(
            (w) => w is TextField && w.decoration?.labelText == 'Name',
          ),
        ),
        'Rowing Machine',
      );

      // Submit with blank unit triggers validation error.
      final saveButton = find.byKey(const ValueKey('draft-form-save'));
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(find.text('Please enter a unit'), findsOneWidget);
      expect(cubit.createdInputs, isEmpty);

      // Select Units mode, Action unit type, and enter valid unit.
      await tester.ensureVisible(
        find.byKey(const ValueKey('exercise-form-cardio-mode')),
      );
      await tester.tap(find.byKey(const ValueKey('exercise-form-cardio-mode')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Units').last);
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey('exercise-form-cardio-unit-type')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Action').last);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('exercise-form-cardio-unit')),
        'strokes',
      );

      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(cubit.createdInputs, hasLength(1));
      expect(cubit.createdInputs.first.name, 'Rowing Machine');
      expect(
        cubit.createdInputs.first.details,
        const CardioExerciseDetails(
          defaultMode: CardioBaseMode.units,
          unitType: CardioUnitType.action,
          unit: 'strokes',
        ),
      );
      expect(find.byType(ExerciseEditScreen), findsNothing);
    },
  );

  testWidgets(
    'ExerciseDetailScreen renders cardio details, shows Log Progress, Create Goal, and Duplicate, and ExerciseEditScreen locks type and updates cardio fields',
    (tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const cardioExercise = ExerciseDto(
        id: 44,
        name: 'Outdoor Run',
        description: 'Easy zone 2 run',
        details: CardioExerciseDetails(
          defaultMode: CardioBaseMode.time,
          unitType: CardioUnitType.distance,
          unit: 'km',
        ),
        equipments: [
          EquipmentDto(id: 2, name: 'Running Shoes', createdBy: CreatedBy.user),
        ],
        difficulty: Difficulty.beginner,
        isFavorite: true,
        createdBy: CreatedBy.user,
      );
      final cubit = _FakeExerciseCubit(initialExercise: cardioExercise);
      addTearDown(cubit.close);

      final router = GoRouter(
        initialLocation: '/exercises/44',
        routes: [
          GoRoute(
            path: '/exercises/:id/edit',
            builder: (_, state) => ExerciseEditScreen.edit(
              exerciseId: int.parse(state.pathParameters['id']!),
            ),
          ),
          GoRoute(
            path: '/exercises/:id',
            builder: (_, _) => const ExerciseDetailScreen(exerciseId: 44),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseCubit>.value(value: cubit),
            BlocProvider<EditorDraftCubit>(
              create: (_) => createInMemoryEditorDraftCubit(),
            ),
          ],
          child: MaterialApp.router(
            routerConfig: router,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2.0)),
              child: child!,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(CardioExerciseDetailsSection), findsOneWidget);
      expect(find.text('Mode: Time'), findsOneWidget);
      expect(find.text('Unit Type: Distance'), findsOneWidget);
      expect(find.text('Unit: km'), findsOneWidget);
      expect(find.text('Running Shoes'), findsOneWidget);
      expect(find.text('LOG PROGRESS'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('exercise-create-goal-button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('exercise-duplicate-button')),
        findsOneWidget,
      );
      expect(find.text('EDIT'), findsOneWidget);
      expect(find.text('DELETE'), findsOneWidget);

      // Open ExerciseEditScreen at standard scale to interact with fields cleanly.
      tester.view.physicalSize = const Size(430, 932);
      await tester.pumpAndSettle();

      final editButton = find.text('EDIT');
      await tester.ensureVisible(editButton);
      await tester.tap(editButton);
      await tester.pumpAndSettle();

      expect(find.byType(ExerciseEditScreen), findsOneWidget);
      expect(
        find.byKey(const ValueKey('exercise-form-type-toggle')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('exercise-form-locked-type')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('exercise-form-locked-type')),
          matching: find.text('Cardio'),
        ),
        findsOneWidget,
      );

      expect(
        find.byKey(const ValueKey('exercise-form-locked-cardio-unit-note')),
        findsNothing,
      );

      await tester.enterText(
        find.byKey(const ValueKey('exercise-form-cardio-unit')),
        'miles',
      );
      final saveButton = find.byKey(const ValueKey('draft-form-save'));
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(cubit.updatedCalls, hasLength(1));
      expect(cubit.updatedCalls.first.$1, 44);
      expect(
        cubit.updatedCalls.first.$2.details,
        const CardioExerciseDetails(
          defaultMode: CardioBaseMode.time,
          unitType: CardioUnitType.distance,
          unit: 'miles',
        ),
      );
      expect(find.byType(ExerciseEditScreen), findsNothing);
      expect(find.text('Unit: miles'), findsOneWidget);
    },
  );

  testWidgets(
    'ExerciseEditScreen disables cardio unitType and unit when locked while allowing name and defaultMode edits',
    (tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const lockedCardioExercise = ExerciseDto(
        id: 45,
        name: 'Outdoor Run',
        description: 'Tempo run',
        details: CardioExerciseDetails(
          defaultMode: CardioBaseMode.time,
          unitType: CardioUnitType.distance,
          unit: 'km',
        ),
        difficulty: Difficulty.intermediate,
        isFavorite: false,
        createdBy: CreatedBy.user,
        isCardioUnitLocked: true,
      );
      final cubit = _FakeExerciseCubit(initialExercise: lockedCardioExercise);
      addTearDown(cubit.close);

      final router = GoRouter(
        initialLocation: '/exercises/45',
        routes: [
          GoRoute(
            path: '/exercises/:id/edit',
            builder: (_, state) => ExerciseEditScreen.edit(
              exerciseId: int.parse(state.pathParameters['id']!),
            ),
          ),
          GoRoute(
            path: '/exercises/:id',
            builder: (_, _) => const ExerciseDetailScreen(exerciseId: 45),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseCubit>.value(value: cubit),
            BlocProvider<EditorDraftCubit>(
              create: (_) => createInMemoryEditorDraftCubit(),
            ),
          ],
          child: MaterialApp.router(
            routerConfig: router,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2.0)),
              child: child!,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      tester.view.physicalSize = const Size(430, 932);
      await tester.pumpAndSettle();

      final editButton = find.text('EDIT');
      await tester.ensureVisible(editButton);
      await tester.tap(editButton);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(ExerciseEditScreen), findsOneWidget);

      final unitTypeField = tester
          .widget<DropdownButtonFormField<CardioUnitType?>>(
            find.descendant(
              of: find.byKey(const ValueKey('exercise-form-cardio-unit-type')),
              matching: find.byType(DropdownButtonFormField<CardioUnitType?>),
            ),
          );
      expect(unitTypeField.onChanged, isNull);

      final unitField = tester.widget<TextField>(
        find.descendant(
          of: find.byKey(const ValueKey('exercise-form-cardio-unit')),
          matching: find.byType(TextField),
        ),
      );
      expect(unitField.enabled, isFalse);

      expect(
        find.byKey(const ValueKey('exercise-form-locked-cardio-unit-note')),
        findsOneWidget,
      );

      await tester.enterText(
        find.descendant(
          of: find.byType(ExerciseEditScreen),
          matching: find.byWidgetPredicate(
            (w) => w is TextField && w.decoration?.labelText == 'Name',
          ),
        ),
        'Trail Run',
      );

      await tester.ensureVisible(
        find.byKey(const ValueKey('exercise-form-cardio-mode')),
      );
      await tester.tap(find.byKey(const ValueKey('exercise-form-cardio-mode')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Units').last);
      await tester.pumpAndSettle();

      final saveButton = find.byKey(const ValueKey('draft-form-save'));
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(cubit.updatedCalls, hasLength(1));
      expect(cubit.updatedCalls.first.$1, 45);
      expect(cubit.updatedCalls.first.$2.name, 'Trail Run');
      expect(
        cubit.updatedCalls.first.$2.details,
        const CardioExerciseDetails(
          defaultMode: CardioBaseMode.units,
          unitType: CardioUnitType.distance,
          unit: 'km',
        ),
      );
      expect(find.byType(ExerciseEditScreen), findsNothing);
    },
  );

  testWidgets(
    'CreateStrengthGoalModal loads strength options via getSelectionExercises without mutating cardio list pagination',
    (tester) async {
      const cardioExercise = ExerciseDto(
        id: 77,
        name: 'Treadmill Run',
        description: '',
        details: CardioExerciseDetails(
          defaultMode: CardioBaseMode.time,
          unitType: CardioUnitType.distance,
          unit: 'km',
        ),
        createdBy: CreatedBy.user,
      );
      final strengthExercise = _sampleExercise(id: 88, name: 'Deadlift');
      final exerciseCubit = _FakeExerciseCubit(
        initialExercise: cardioExercise,
        initialExerciseSelection: [strengthExercise, cardioExercise],
        initialType: ExerciseType.cardio,
        initialOffset: 20,
      );
      final recordCubit = _FakeExerciseRecordCubit();
      final profileCubit = _FakeProfileCubit();
      addTearDown(exerciseCubit.close);
      addTearDown(recordCubit.close);
      addTearDown(profileCubit.close);

      final initialPagination = exerciseCubit.state.exercisePagination;

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseCubit>.value(value: exerciseCubit),
            BlocProvider<ExerciseRecordCubit>.value(value: recordCubit),
            BlocProvider<ProfileCubit>.value(value: profileCubit),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) =>
                  Scaffold(body: const CreateStrengthGoalModal()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(exerciseCubit.getSelectionExercisesTypes, [ExerciseType.strength]);
      expect(exerciseCubit.getExercisesCalls, 0);
      expect(exerciseCubit.state.exercisePagination, initialPagination);

      // Dropdown only exposes strength options from exerciseSelection.
      await tester.tap(
        find.byKey(const ValueKey('strength-goal-exercise-dropdown')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Deadlift'), findsWidgets);
      expect(find.text('Treadmill Run'), findsNothing);
    },
  );

  testWidgets(
    'ExerciseGoalsListScreen switches to Cardio tab, handles complete/delete/pagination, and opens CreateCardioGoalModal',
    (tester) async {
      const cardioExercise = ExerciseDto(
        id: 77,
        name: 'Treadmill Run',
        description: 'Run on treadmill',
        details: CardioExerciseDetails(
          defaultMode: CardioBaseMode.units,
          unitType: CardioUnitType.distance,
          unit: 'm',
        ),
        createdBy: CreatedBy.user,
      );
      final activeCardioGoal = CardioGoalDto(
        id: 1,
        name: 'Sub-25 5K',
        mode: CardioBaseMode.units,
        targetQuantity: 5000,
        targetDurationSecs: 1500,
        exerciseId: 77,
        status: ProgressStatus.inProgress,
        startDate: DateTime(2026, 3, 1),
        exercise: cardioExercise,
      );
      final pastCardioGoals = List.generate(
        10,
        (i) => CardioGoalDto(
          id: i + 10,
          name: 'Past Cardio ${i + 1}',
          mode: CardioBaseMode.time,
          targetQuantity: 0,
          targetDurationSecs: 1800 + (i * 60),
          exerciseId: 77,
          status: ProgressStatus.completed,
          startDate: DateTime(2026, 1, 1 + i),
          completedAt: DateTime(2026, 2, 1 + i),
          exercise: cardioExercise,
        ),
      );
      final exerciseCubit = _FakeExerciseCubit(
        initialExerciseSelection: [cardioExercise],
      );
      final recordCubit = _FakeExerciseRecordCubit(
        activeCardioGoal: activeCardioGoal,
        cardioGoals: [activeCardioGoal, ...pastCardioGoals],
        cardioGoalPagination: const CardioGoalPagination(
          total: 25,
          limit: 10,
          offset: 0,
        ),
      );
      final profileCubit = _FakeProfileCubit();
      addTearDown(exerciseCubit.close);
      addTearDown(recordCubit.close);
      addTearDown(profileCubit.close);

      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const ExerciseGoalsListScreen(),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseCubit>.value(value: exerciseCubit),
            BlocProvider<ExerciseRecordCubit>.value(value: recordCubit),
            BlocProvider<ProfileCubit>.value(value: profileCubit),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(' Strength & Cardio Goals'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('strength-goal-add-fab')),
        findsOneWidget,
      );

      // Switch to Cardio tab.
      await tester.tap(find.text('Cardio'));
      await tester.pumpAndSettle();

      expect(recordCubit.getActiveCardioGoalCalls, 1);
      expect(recordCubit.getCardioGoalsCalls, isNotEmpty);
      expect(find.byKey(const ValueKey('cardio-goal-add-fab')), findsOneWidget);
      expect(find.text(' Treadmill Run'), findsWidgets);
      expect(find.text('Sub-25 5K'), findsOneWidget);
      expect(find.text('5000 m'), findsOneWidget);
      expect(find.text('25m'), findsOneWidget);

      // Complete active cardio goal via confirmation dialog.
      final completeBtn = find.byKey(
        const ValueKey('active-cardio-goal-complete-btn'),
      );
      await tester.ensureVisible(completeBtn);
      await tester.tap(completeBtn);
      await tester.pumpAndSettle();
      await tester.tap(find.text('COMPLETE'));
      await tester.pumpAndSettle();
      expect(recordCubit.completedCardioGoalIds, [1]);

      // Delete active cardio goal via confirmation dialog.
      final deleteBtn = find.byKey(
        const ValueKey('active-cardio-goal-delete-btn'),
      );
      await tester.ensureVisible(deleteBtn);
      await tester.pumpAndSettle();
      await tester.tap(deleteBtn);
      await tester.pumpAndSettle();
      await tester.tap(find.text('DELETE'));
      await tester.pumpAndSettle();
      expect(recordCubit.deletedCardioGoalIds, [1]);

      // Scroll cardio history list to trigger pagination.
      final historyListView = find.descendant(
        of: find.byType(CardioGoalHistoryList),
        matching: find.byType(ListView),
      );
      await tester.ensureVisible(historyListView);
      await tester.pumpAndSettle();
      await tester.drag(historyListView, const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(
        recordCubit.getCardioGoalsCalls.any((call) => call.$2 == 11),
        isTrue,
      );

      // FAB opens CreateCardioGoalModal.
      await tester.tap(find.byKey(const ValueKey('cardio-goal-add-fab')));
      await tester.pumpAndSettle();
      expect(find.byType(CreateCardioGoalModal), findsOneWidget);
    },
  );

  testWidgets(
    'ExerciseGoalsListScreen cardio tab shows empty and error retry states',
    (tester) async {
      final profileCubit = _FakeProfileCubit();
      addTearDown(profileCubit.close);

      final emptyCubit = _FakeExerciseRecordCubit();
      addTearDown(emptyCubit.close);

      final emptyRouter = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) =>
                const ExerciseGoalsListScreen(initialType: ExerciseType.cardio),
          ),
        ],
      );
      addTearDown(emptyRouter.dispose);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseRecordCubit>.value(value: emptyCubit),
            BlocProvider<ProfileCubit>.value(value: profileCubit),
          ],
          child: MaterialApp.router(routerConfig: emptyRouter),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No active cardio goal'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('cardio-goal-set-active-button')),
        findsOneWidget,
      );
      expect(find.text('Empty history'), findsOneWidget);

      final errorCubit = _FakeExerciseRecordCubit(
        activeCardioGoalError: const ErrorState(
          type: 'operationFailure',
          description: 'Active failed',
        ),
        cardioGoalsError: const ErrorState(
          type: 'operationFailure',
          description: 'History failed',
        ),
      );
      addTearDown(errorCubit.close);

      final errorRouter = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) =>
                const ExerciseGoalsListScreen(initialType: ExerciseType.cardio),
          ),
        ],
      );
      addTearDown(errorRouter.dispose);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseRecordCubit>.value(value: errorCubit),
            BlocProvider<ProfileCubit>.value(value: profileCubit),
          ],
          child: MaterialApp.router(routerConfig: errorRouter),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Could not load active cardio goal'), findsOneWidget);
      expect(find.text('Could not load cardio goals history'), findsOneWidget);

      final activeRetry = find.byKey(
        const ValueKey('active-cardio-goal-retry'),
      );
      await tester.ensureVisible(activeRetry);
      await tester.pumpAndSettle();
      await tester.tap(activeRetry);

      final historyRetry = find.byKey(
        const ValueKey('cardio-goal-history-retry'),
      );
      await tester.ensureVisible(historyRetry);
      await tester.pumpAndSettle();
      await tester.tap(historyRetry);
      await tester.pumpAndSettle();

      expect(errorCubit.getActiveCardioGoalCalls, 2);
      expect(errorCubit.getCardioGoalsCalls.length, 2);
    },
  );

  testWidgets(
    'ExerciseGoalsListScreen updates selected type and reloads when route query changes',
    (tester) async {
      final recordCubit = _FakeExerciseRecordCubit();
      final profileCubit = _FakeProfileCubit();
      addTearDown(recordCubit.close);
      addTearDown(profileCubit.close);

      final router = GoRouter(
        initialLocation: '/exercise-goals?type=strength',
        routes: [
          GoRoute(
            path: '/exercise-goals',
            builder: (_, state) {
              final typeParam = state.uri.queryParameters['type'];
              final initialType = typeParam == ExerciseType.cardio.name
                  ? ExerciseType.cardio
                  : ExerciseType.strength;
              return ExerciseGoalsListScreen(initialType: initialType);
            },
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseRecordCubit>.value(value: recordCubit),
            BlocProvider<ProfileCubit>.value(value: profileCubit),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('strength-goal-add-fab')),
        findsOneWidget,
      );
      expect(recordCubit.getActiveCardioGoalCalls, 0);

      router.go('/exercise-goals?type=cardio');
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('cardio-goal-add-fab')), findsOneWidget);
      expect(recordCubit.getActiveCardioGoalCalls, 1);
      expect(recordCubit.getCardioGoalsCalls, isNotEmpty);
    },
  );

  testWidgets(
    'ExerciseGoalsListScreen cancels previous tab requests on switch and ignores inactive-tab load errors',
    (tester) async {
      final recordCubit = _FakeExerciseRecordCubit();
      final profileCubit = _FakeProfileCubit();
      addTearDown(recordCubit.close);
      addTearDown(profileCubit.close);

      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const ExerciseGoalsListScreen(),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseRecordCubit>.value(value: recordCubit),
            BlocProvider<ProfileCubit>.value(value: profileCubit),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      final initialStrengthActiveReqId = recordCubit.state.activeGoalRequestId;
      final initialStrengthGoalsReqId = recordCubit.state.goalsRequestId;

      // Switching to Cardio cancels in-flight strength requests.
      await tester.tap(find.text('Cardio'));
      await tester.pumpAndSettle();
      expect(
        recordCubit.state.activeGoalRequestId,
        greaterThan(initialStrengthActiveReqId),
      );
      expect(
        recordCubit.state.goalsRequestId,
        greaterThan(initialStrengthGoalsReqId),
      );

      // A strength load error arriving while Cardio tab is active should not
      // display a SnackBar on the Cardio tab.
      const strengthError = ErrorState(
        type: 'operationFailure',
        description: 'Late strength error',
      );
      recordCubit.emit(
        recordCubit.state.copyWith(
          goalsError: const Nullable(strengthError),
          error: const Nullable(strengthError),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Late strength error'), findsNothing);

      // A strength mutation error (tagged via errorGoalType without setting
      // load-error fields) arriving while Cardio tab is active should also be
      // suppressed on the Cardio tab.
      const strengthMutationError = ErrorState(
        type: 'operationFailure',
        description: 'Late strength mutation failed',
      );
      recordCubit.emit(
        recordCubit.state.copyWith(
          error: const Nullable(strengthMutationError),
          errorGoalType: const Nullable(ExerciseType.strength),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Late strength mutation failed'), findsNothing);

      // A cardio load error while Cardio tab is active still shows a SnackBar.
      const cardioError = ErrorState(
        type: 'operationFailure',
        description: 'Cardio load failed',
      );
      recordCubit.emit(
        recordCubit.state.copyWith(
          cardioGoalsError: const Nullable(cardioError),
          error: const Nullable(cardioError),
          errorGoalType: const Nullable(ExerciseType.cardio),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Cardio load failed'), findsOneWidget);
    },
  );

  testWidgets(
    'CardioGoalHistoryCard allows completing older in-progress cardio goals',
    (tester) async {
      const runExercise = ExerciseDto(
        id: 77,
        name: 'Outdoor Run',
        description: 'Run outdoors',
        details: CardioExerciseDetails(
          defaultMode: CardioBaseMode.units,
          unitType: CardioUnitType.distance,
          unit: 'm',
        ),
        createdBy: CreatedBy.user,
      );
      const rowExercise = ExerciseDto(
        id: 78,
        name: 'Rowing Machine',
        description: 'Row indoors',
        details: CardioExerciseDetails(
          defaultMode: CardioBaseMode.time,
          unitType: CardioUnitType.distance,
          unit: 'm',
        ),
        createdBy: CreatedBy.user,
      );
      final latestActive = CardioGoalDto(
        id: 1,
        name: 'Latest 5K',
        mode: CardioBaseMode.units,
        targetQuantity: 5000,
        targetDurationSecs: 1500,
        exerciseId: 77,
        status: ProgressStatus.inProgress,
        startDate: DateTime(2026, 3, 2),
        exercise: runExercise,
      );
      final olderActive = CardioGoalDto(
        id: 2,
        name: 'Older 20m Row',
        mode: CardioBaseMode.time,
        targetQuantity: 0,
        targetDurationSecs: 1200,
        exerciseId: 78,
        status: ProgressStatus.inProgress,
        startDate: DateTime(2026, 3, 1),
        exercise: rowExercise,
      );
      final completedGoal = CardioGoalDto(
        id: 3,
        name: 'Completed 10K',
        mode: CardioBaseMode.units,
        targetQuantity: 10000,
        targetDurationSecs: 3000,
        exerciseId: 77,
        status: ProgressStatus.completed,
        startDate: DateTime(2026, 2, 1),
        completedAt: DateTime(2026, 2, 15),
        exercise: runExercise,
      );

      final recordCubit = _FakeExerciseRecordCubit(
        activeCardioGoal: latestActive,
        cardioGoals: [latestActive, olderActive, completedGoal],
        cardioGoalPagination: const CardioGoalPagination(
          total: 3,
          limit: 10,
          offset: 0,
        ),
      );
      final profileCubit = _FakeProfileCubit();
      addTearDown(recordCubit.close);
      addTearDown(profileCubit.close);

      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) =>
                const ExerciseGoalsListScreen(initialType: ExerciseType.cardio),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseRecordCubit>.value(value: recordCubit),
            BlocProvider<ProfileCubit>.value(value: profileCubit),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      final completeOlderBtn = find.byKey(
        const ValueKey('cardio-goal-history-complete-2'),
      );
      expect(completeOlderBtn, findsOneWidget);
      expect(
        find.byKey(const ValueKey('cardio-goal-history-complete-3')),
        findsNothing,
      );

      await tester.ensureVisible(completeOlderBtn);
      await tester.pumpAndSettle();
      await tester.tap(completeOlderBtn);
      await tester.pumpAndSettle();
      await tester.tap(find.text('COMPLETE'));
      await tester.pumpAndSettle();

      expect(recordCubit.completedCardioGoalIds, [2]);
    },
  );

  testWidgets(
    'CreateCardioGoalModal loads cardio selection exercises, validates modes, and submits CardioGoalInput',
    (tester) async {
      final strengthExercise = _sampleExercise(id: 10, name: 'Deadlift');
      const runExercise = ExerciseDto(
        id: 20,
        name: 'Outdoor Run',
        description: 'Run outdoors',
        details: CardioExerciseDetails(
          defaultMode: CardioBaseMode.units,
          unitType: CardioUnitType.distance,
          unit: 'km',
        ),
        createdBy: CreatedBy.user,
      );
      const plankExercise = ExerciseDto(
        id: 21,
        name: 'Rowing Endurance',
        description: 'Row continuously',
        details: CardioExerciseDetails(
          defaultMode: CardioBaseMode.time,
          unitType: CardioUnitType.distance,
          unit: 'm',
        ),
        createdBy: CreatedBy.user,
      );
      final exerciseCubit = _FakeExerciseCubit(
        initialExerciseSelection: [
          strengthExercise,
          runExercise,
          plankExercise,
        ],
      );
      final recordCubit = _FakeExerciseRecordCubit();
      addTearDown(exerciseCubit.close);
      addTearDown(recordCubit.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseCubit>.value(value: exerciseCubit),
            BlocProvider<ExerciseRecordCubit>.value(value: recordCubit),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) =>
                  Scaffold(body: const CreateCardioGoalModal()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(exerciseCubit.getSelectionExercisesTypes, [ExerciseType.cardio]);

      // Dropdown only exposes cardio exercises.
      await tester.tap(
        find.byKey(const ValueKey('cardio-goal-exercise-dropdown')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Deadlift'), findsNothing);
      expect(find.text('Outdoor Run'), findsWidgets);

      // Select time-default exercise -> switches mode to time and validates > 0 duration.
      await tester.tap(find.text('Rowing Endurance').last);
      await tester.pumpAndSettle();

      expect(find.text('Target Duration'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('cardio-goal-submit-button')));
      await tester.pumpAndSettle();
      expect(find.text('Duration must be greater than 0'), findsOneWidget);
      expect(recordCubit.createdCardioGoals, isEmpty);

      // Select units-default exercise -> switches mode to units and updates unit label.
      await tester.tap(
        find.byKey(const ValueKey('cardio-goal-exercise-dropdown')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Outdoor Run').last);
      await tester.pumpAndSettle();

      expect(find.text('Target Quantity (km)'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('cardio-goal-quantity-input')),
        '10',
      );
      await tester.pumpAndSettle();

      // Switching to a different exercise clears previous exercise's quantity
      // and duration targets so B cannot be submitted with A's values.
      await tester.tap(
        find.byKey(const ValueKey('cardio-goal-exercise-dropdown')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rowing Endurance').last);
      await tester.pumpAndSettle();
      final quantityFieldAfterSwitch = tester.widget<TextFormField>(
        find.descendant(
          of: find.byKey(const ValueKey('cardio-goal-quantity-input')),
          matching: find.byType(TextFormField),
        ),
      );
      expect(quantityFieldAfterSwitch.controller?.text, isEmpty);

      // Switch back to Outdoor Run and enter fresh values to submit.
      await tester.tap(
        find.byKey(const ValueKey('cardio-goal-exercise-dropdown')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Outdoor Run').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('cardio-goal-quantity-input')),
        '10',
      );
      await tester.enterText(
        find.byKey(const ValueKey('cardio-goal-name-input')),
        '10K Milestone',
      );
      await tester.tap(find.byKey(const ValueKey('cardio-goal-submit-button')));
      await tester.pumpAndSettle();

      expect(recordCubit.createdCardioGoals, hasLength(1));
      final input = recordCubit.createdCardioGoals.single;
      expect(input.exerciseId, 20);
      expect(input.mode, CardioBaseMode.units);
      expect(input.targetQuantity, 10);
      expect(input.targetDurationSecs, 0);
      expect(input.name.value, '10K Milestone');
    },
  );

  testWidgets(
    'EditCardioGoalModal prefills existing values and submits updated CardioGoalInput',
    (tester) async {
      const runExercise = ExerciseDto(
        id: 20,
        name: 'Outdoor Run',
        description: 'Run outdoors',
        details: CardioExerciseDetails(
          defaultMode: CardioBaseMode.units,
          unitType: CardioUnitType.distance,
          unit: 'km',
        ),
        createdBy: CreatedBy.user,
      );
      final existingGoal = CardioGoalDto(
        id: 99,
        name: 'Spring 5K',
        mode: CardioBaseMode.units,
        targetQuantity: 5,
        targetDurationSecs: 1500,
        exerciseId: 20,
        status: ProgressStatus.inProgress,
        startDate: DateTime(2026, 3, 1),
        exercise: runExercise,
      );
      final recordCubit = _FakeExerciseRecordCubit();
      addTearDown(recordCubit.close);

      await tester.pumpWidget(
        BlocProvider<ExerciseRecordCubit>.value(
          value: recordCubit,
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: EditCardioGoalModal(existingGoal: existingGoal),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Target Quantity (km)'), findsOneWidget);
      expect(find.text('5'), findsOneWidget);
      expect(find.text('25m'), findsOneWidget);
      expect(find.text('Spring 5K'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('cardio-goal-quantity-input')),
        '8',
      );
      await tester.enterText(
        find.byKey(const ValueKey('cardio-goal-name-input')),
        'Spring 8K',
      );
      await tester.tap(find.byKey(const ValueKey('cardio-goal-submit-button')));
      await tester.pumpAndSettle();

      expect(recordCubit.updatedCardioGoals, hasLength(1));
      final (id, input) = recordCubit.updatedCardioGoals.single;
      expect(id, 99);
      expect(input.exerciseId, 20);
      expect(input.mode, CardioBaseMode.units);
      expect(input.targetQuantity, 8);
      expect(input.targetDurationSecs, 1500);
      expect(input.name.value, 'Spring 8K');
    },
  );
}
