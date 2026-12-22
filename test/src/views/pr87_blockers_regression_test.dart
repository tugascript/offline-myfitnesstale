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
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/repositories/core/editor_draft_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/equipment_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/equipment_input.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/exercise_input.dart';
import 'package:myfitnesstale/src/data/repositories/foods/food_repository.dart';
import 'package:myfitnesstale/src/data/repositories/foods/inputs/food_input.dart';
import 'package:myfitnesstale/src/data/repositories/macros/dtos/macro_tracking_dto.dart';
import 'package:myfitnesstale/src/data/repositories/macros/inputs/week_macro_goal_input.dart';
import 'package:myfitnesstale/src/data/repositories/macros/macro_tracking_repository.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/inputs/recipe_input.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/inputs/recipe_item_input.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/recipe_repository.dart';
import 'package:myfitnesstale/src/data/services/storage/local_file_storage_service.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/common/editors/editor_draft_session.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/core/view_models/editor_draft_cubit.dart';
import 'package:myfitnesstale/src/ui/core/view_models/states/common_state.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/equipment_details_screen.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/exercise_edit_screen.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/exercise_cubit.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/states/exercise_state.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/details/exercise_draft_codec.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/details/exercise_form.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/equipments/create_equipment_modal.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/equipments/edit_equipment_modal.dart';
import 'package:myfitnesstale/src/ui/foods/view_models/food_cubit.dart';
import 'package:myfitnesstale/src/ui/foods/widgets/food_search_form.dart';
import 'package:myfitnesstale/src/ui/macros/screens/macro_goal_edit_screen.dart';
import 'package:myfitnesstale/src/ui/macros/view_models/macro_tracking_cubit.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/goals/macro_goal_draft_codec.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/goals/macro_goal_form.dart';
import 'package:myfitnesstale/src/ui/recipes/view_models/recipe_cubit.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

import '../../support/test_database.dart';

Uint8List _testJpgBytes() {
  final image = img.Image(width: 80, height: 60);
  img.fill(image, color: img.ColorRgb8(10, 120, 200));
  return Uint8List.fromList(img.encodeJpg(image));
}

Widget _wrapApp(Widget child) => MaterialApp(home: child);

final class _StubExerciseCubit extends ExerciseCubit {
  final ExerciseDto? refreshedExercise;
  final Completer<bool>? deleteCompleter;
  final bool shouldFailCreate;
  int createCalls = 0;

  _StubExerciseCubit({
    ExerciseDto? initialSelected,
    this.refreshedExercise,
    this.deleteCompleter,
    this.shouldFailCreate = false,
    Map<int, String> equipmentSelection = const {},
    EquipmentDto? initialEquipment,
  }) : super(exerciseRepository: ExerciseRepository.create()) {
    emit(
      state.copyWith(
        selectedExercise: Nullable(initialSelected),
        equipmentSelection: equipmentSelection,
        selectedEquipment: initialEquipment != null
            ? Nullable(
                SelectedEquipment(
                  equipment: initialEquipment,
                  relatedExercises: const [],
                ),
              )
            : const Nullable(null),
      ),
    );
  }

  @override
  Future<void> getExercise(int id) async {
    final next = refreshedExercise;
    if (next != null) {
      emit(state.copyWith(selectedExercise: Nullable(next), isLoading: false));
    }
  }

  @override
  Future<void> getEquipment(int id) async {}

  @override
  Future<void> getSelectionEquipments() async {}

  @override
  Future<bool> createEquipment(
    EquipmentInput input, [
    CreatedBy createdBy = CreatedBy.user,
  ]) async {
    createCalls++;
    if (shouldFailCreate) {
      emit(
        state.copyWith(
          isLoading: false,
          error: const Nullable(
            ErrorState(type: 'invalidInput', description: 'Duplicate name'),
          ),
        ),
      );
      return false;
    }
    emit(state.copyWith(isLoading: false, error: const Nullable(null)));
    return true;
  }

  @override
  Future<bool> updateEquipment(int id, EquipmentInput input) async {
    emit(state.copyWith(isLoading: false, error: const Nullable(null)));
    return true;
  }

  @override
  Future<bool> deleteEquipment(int id) async {
    final completer = deleteCompleter;
    if (completer != null) {
      emit(state.copyWith(isLoading: true));
      final ok = await completer.future;
      emit(
        state.copyWith(
          isLoading: false,
          selectedEquipment: ok ? const Nullable(null) : null,
        ),
      );
      return ok;
    }
    return true;
  }
}

final class _StubMacroCubit extends MacroTrackingCubit {
  _StubMacroCubit()
    : super(macroTrackingRepository: MacroTrackingRepository.create());

  @override
  Future<MacroGoalSaveStatus> createMacroGoal(WeekMacroGoalInput input) async {
    emit(
      state.copyWith(
        error: const Nullable(
          ErrorState(type: 'operationFailure', description: 'Refresh failed'),
        ),
      ),
    );
    return MacroGoalSaveStatus.savedRefreshFailed;
  }

  @override
  Future<MacroGoalDto?> getMacroGoal(int id) async => null;
}

Future<void> _pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  int maxPumps = 40,
}) async {
  for (var i = 0; i < maxPumps; i++) {
    if (finder.evaluate().isNotEmpty) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
}

void main() {
  final testDatabase = TestDatabase();

  setUpAll(testDatabase.initialize);
  tearDown(testDatabase.clearOnboardingTables);
  tearDownAll(testDatabase.destroy);

  group('Blocker #1: Equipment modal deadlock & photo save errors', () {
    testWidgets(
      'CreateEquipmentModal unlocks after cancelled photo pick and failed submit',
      (tester) async {
        final cubit = _StubExerciseCubit(shouldFailCreate: true);
        addTearDown(cubit.close);

        await tester.pumpWidget(
          BlocProvider<ExerciseCubit>.value(
            value: cubit,
            child: _wrapApp(
              Scaffold(
                body: CreateEquipmentModal(
                  pickImageBytes: (_) async => null,
                  editPictureBytes: (bytes) async => bytes,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Upload'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Gallery'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('None'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextFormField).first, 'Rack');
        await tester.pump();
        await tester.tap(find.text('CREATE EQUIPMENT'));
        await tester.pumpAndSettle();

        expect(cubit.createCalls, 1);
        expect(find.text('Duplicate name'), findsOneWidget);
        final submitButton = tester.widget<AppElevatedButton>(
          find.widgetWithText(AppElevatedButton, 'CREATE EQUIPMENT'),
        );
        expect(submitButton.isLoading, isFalse);
      },
    );

    testWidgets(
      'EditEquipmentModal catches savePictureBytes exceptions and unlocks',
      (tester) async {
        final cubit = _StubExerciseCubit();
        addTearDown(cubit.close);
        final brokenStorage = LocalFileStorageService(
          directoryProvider: () async =>
              throw const FileSystemException('disk full'),
        );
        const equipment = EquipmentDto(
          id: 7,
          name: 'Barbell',
          rarity: EquipmentRarity.common,
          createdBy: CreatedBy.user,
        );

        await tester.pumpWidget(
          BlocProvider<ExerciseCubit>.value(
            value: cubit,
            child: _wrapApp(
              Scaffold(
                body: EditEquipmentModal(
                  equipment: equipment,
                  storageService: brokenStorage,
                  pickImageBytes: (_) async => _testJpgBytes(),
                  editPictureBytes: (bytes) async => bytes,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Upload'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Gallery'));
        await tester.pumpAndSettle();
        final updateBtn = find.text('UPDATE EQUIPMENT');
        await tester.ensureVisible(updateBtn);
        await tester.tap(updateBtn);
        await tester.pumpAndSettle();

        expect(find.text('Failed to save equipment photo'), findsOneWidget);
        final submitButton = tester.widget<AppElevatedButton>(
          find.widgetWithText(AppElevatedButton, 'UPDATE EQUIPMENT'),
        );
        expect(submitButton.isLoading, isFalse);
      },
    );
  });

  group('Blocker #2: MacroGoal draft codec & pristine detection', () {
    test('MacroGoalDayGroupDraftSnapshot preserves metadata and canonical day order', () {
      const goal = MacroGoalDto(
        id: 1,
        name: 'Cycling Plan',
        goalType: MacroGoalType.calorieCycling,
        phase: WeightGoalPhase.cut,
        targetCalories: 2200,
        targetProtein: 180,
        targetCarbs: 220,
        targetFat: 60,
        isActive: true,
        days: [
          DayMacroGoalDto(
            id: 10,
            weekMacroGoalId: 1,
            name: 'High Carb Training',
            days: [DayOfWeek.friday, DayOfWeek.monday, DayOfWeek.monday],
            targetCalories: 2500,
            targetProtein: 180,
            targetCarbs: 310,
            targetFat: 60,
            targetFiber: 38,
            targetSodium: 2400,
            phase: WeightGoalPhase.bulk,
          ),
        ],
      );

      final snapshot = MacroGoalDraftSnapshot.fromGoal(goal);
      final restored = MacroGoalDraftSnapshot.fromJson(
        jsonDecode(jsonEncode(snapshot.toJson())) as Map<String, dynamic>,
      );
      expect(restored, isNotNull);
      expect(restored, equals(snapshot));
      final group = restored!.dayGroups.single;
      expect(group.days, [DayOfWeek.monday, DayOfWeek.friday]);
      expect(group.preservedName, 'High Carb Training');
      expect(group.preservedFiber, 38);
      expect(group.preservedSodium, 2400);
      expect(group.preservedPhase, WeightGoalPhase.bulk);
    });

    testWidgets(
      'MacroGoalForm initial snapshot matches empty() and toggling Cycling -> Flat stays pristine',
      (tester) async {
        final formKey = GlobalKey<MacroGoalFormState>();
        MacroGoalDraftSnapshot? latest;

        await tester.pumpWidget(
          _wrapApp(
            Scaffold(
              body: SingleChildScrollView(
                child: MacroGoalForm(
                  key: formKey,
                  onSnapshotChanged: (snapshot) => latest = snapshot,
                  onSubmit: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final empty = MacroGoalDraftSnapshot.empty();
        expect(empty.calories, '1985');
        expect(formKey.currentState!.buildSnapshot(), equals(empty));

        await tester.tap(find.text('Calorie Cycling'));
        await tester.pumpAndSettle();
        expect(latest!.dayGroups, isNotEmpty);

        await tester.tap(find.text('Flat Week'));
        await tester.pumpAndSettle();
        expect(latest!.dayGroups, isEmpty);
        expect(latest, equals(empty));
      },
    );
  });

  group('Blocker #3: Collapsible filter Clear does not re-apply dropdown', () {
    testWidgets(
      'FoodSearchForm Clear submits null category while filters stay expanded',
      (tester) async {
        FoodCategory? submittedCategory = FoodCategory.dairyAndEggs;
        var submitCount = 0;

        await tester.pumpWidget(
          _wrapApp(
            Scaffold(
              body: FoodSearchForm(
                isLoading: false,
                initialName: '',
                initialIsFavorite: false,
                initialCategory: FoodCategory.meatAndPoultry,
                onSubmit: ({required name, category, required isFavorite}) {
                  submitCount++;
                  submittedCategory = category;
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Clear'), findsOneWidget);
        await tester.tap(find.text('Clear'));
        await tester.pumpAndSettle();

        expect(submitCount, 1);
        expect(submittedCategory, isNull);
      },
    );

    testWidgets(
      'CommonEntitySearchForm Clear submits null difficulty while expanded',
      (tester) async {
        Difficulty? submittedDifficulty = Difficulty.advanced;
        var submitCount = 0;

        await tester.pumpWidget(
          _wrapApp(
            Scaffold(
              body: CommonEntitySearchForm(
                nameLabel: 'exercises',
                isLoading: false,
                initialName: '',
                initialIsFavorite: false,
                initialDifficulty: Difficulty.beginner,
                collapsibleFilters: true,
                onSubmit:
                    ({
                      required name,
                      required isFavourite,
                      createdBy,
                      difficulty,
                      muscleGroup,
                      equipmentId,
                    }) {
                      submitCount++;
                      submittedDifficulty = difficulty;
                    },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Clear'));
        await tester.pumpAndSettle();

        expect(submitCount, 1);
        expect(submittedDifficulty, isNull);
      },
    );
  });

  group('Blocker #4: Deleted equipmentId in Exercise draft', () {
    testWidgets(
      'ExerciseForm renders safely and prunes deleted equipmentIds on submit',
      (tester) async {
        final cubit = _StubExerciseCubit(
          equipmentSelection: const {2: 'Dumbbell'},
        );
        addTearDown(cubit.close);
        final formKey = GlobalKey<ExerciseFormState>();
        Set<int>? submittedEquipmentIds;

        await tester.pumpWidget(
          BlocProvider<ExerciseCubit>.value(
            value: cubit,
            child: _wrapApp(
              Scaffold(
                body: SingleChildScrollView(
                  child: ExerciseForm(
                    key: formKey,
                    isLoading: false,
                    submitLabel: 'SAVE',
                    initialName: 'Bench Press',
                    initialMuscleGroup: MuscleGroup.push,
                    initialPrimaryMuscles: const {Muscle.chest},
                    initialDescription: null,
                    initialEquipmentIds: const {},
                    initialDifficulty: null,
                    initialIsFavorite: false,
                    onSubmit:
                        ({
                          required name,
                          required description,
                          required videoUrl,
                          required details,
                          required equipmentIds,
                          required difficulty,
                          required isFavorite,
                        }) {
                          submittedEquipmentIds = equipmentIds;
                        },
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        formKey.currentState!.applySnapshot(
          ExerciseDraftSnapshot.empty()
              .copyWithName('Bench Press')
              .copyWithMuscleGroup(MuscleGroup.push, const {Muscle.chest})
              .copyWithEquipmentIds(const {2, 999}),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(formKey.currentState!.submit(), isTrue);
        expect(submittedEquipmentIds, equals({2}));
      },
    );

    testWidgets(
      'ExerciseForm prunes deleted equipmentIds when equipmentSelection is empty',
      (tester) async {
        final cubit = _StubExerciseCubit(equipmentSelection: const {});
        addTearDown(cubit.close);
        final formKey = GlobalKey<ExerciseFormState>();
        Set<int>? submittedEquipmentIds;

        await tester.pumpWidget(
          BlocProvider<ExerciseCubit>.value(
            value: cubit,
            child: _wrapApp(
              Scaffold(
                body: SingleChildScrollView(
                  child: ExerciseForm(
                    key: formKey,
                    isLoading: false,
                    submitLabel: 'SAVE',
                    initialName: 'Push Up',
                    initialMuscleGroup: MuscleGroup.push,
                    initialPrimaryMuscles: const {Muscle.chest},
                    initialDescription: null,
                    initialEquipmentIds: const {},
                    initialDifficulty: null,
                    initialIsFavorite: false,
                    onSubmit:
                        ({
                          required name,
                          required description,
                          required videoUrl,
                          required details,
                          required equipmentIds,
                          required difficulty,
                          required isFavorite,
                        }) {
                          submittedEquipmentIds = equipmentIds;
                        },
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        formKey.currentState!.applySnapshot(
          ExerciseDraftSnapshot.empty()
              .copyWithName('Push Up')
              .copyWithMuscleGroup(MuscleGroup.push, const {Muscle.chest})
              .copyWithEquipmentIds(const {999}),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(formKey.currentState!.submit(), isTrue);
        expect(submittedEquipmentIds, isEmpty);
      },
    );
  });

  group('Blocker #5: Draft lifecycle, scope validation & MacroGoal save', () {
    test(
      'resolveNewDraftScope rejects edit, foreign-kind, and empty scopes',
      () {
        expect(
          resolveNewDraftScope(kind: 'food', requestedScope: 'food:new:abc'),
          'food:new:abc',
        );
        expect(
          resolveNewDraftScope(kind: 'food', requestedScope: 'food:edit:42'),
          startsWith('food:new:'),
        );
        expect(
          resolveNewDraftScope(kind: 'food', requestedScope: 'recipe:new:abc'),
          startsWith('food:new:'),
        );
        expect(
          resolveNewDraftScope(kind: 'food', requestedScope: '   '),
          startsWith('food:new:'),
        );
        expect(
          resolveNewDraftScope(kind: 'food', requestedScope: 'food:new:'),
          startsWith('food:new:'),
        );
      },
    );

    testWidgets(
      'EditorDraftSession does not resurrect a draft on dispose after failed write + cancelPending',
      (tester) async {
        final draftRepo = EditorDraftRepository();
        final draftCubit = EditorDraftCubit(draftRepo);
        addTearDown(draftCubit.close);
        late EditorDraftSession session;

        await tester.pumpWidget(
          BlocProvider<EditorDraftCubit>.value(
            value: draftCubit,
            child: _wrapApp(
              Builder(
                builder: (context) {
                  session = EditorDraftSession(
                    scope: 'food:new:resurrect-test',
                    context: context,
                  );
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        );

        var attempts = 0;
        session.scheduleLazy(() {
          attempts++;
          if (attempts == 1) {
            throw StateError('transient encode error');
          }
          return '{"resurrected":true}';
        });

        final originalOnError = FlutterError.onError;
        final reported = <FlutterErrorDetails>[];
        FlutterError.onError = reported.add;
        bool failed;
        try {
          failed = await session.flushPending();
        } finally {
          FlutterError.onError = originalOnError;
        }
        expect(failed, isFalse);
        expect(reported, hasLength(1));
        expect(session.hasWriteFailure, isTrue);

        session.cancelPending();
        expect(session.hasWriteFailure, isFalse);

        await tester.runAsync(session.dispose);
        expect(attempts, 1);

        final stored = await tester.runAsync(
          () => draftRepo.read('food:new:resurrect-test'),
        );
        expect(stored?.value, isNull);
      },
    );

    testWidgets(
      'DraftFormScaffold deletes corrupted draft payload when onRestoreDraft returns false',
      (tester) async {
        final draftRepo = EditorDraftRepository();
        final draftCubit = EditorDraftCubit(draftRepo);
        addTearDown(draftCubit.close);
        const scope = 'food:new:corrupt';
        await tester.runAsync(
          () => draftRepo.write(
            scope,
            jsonEncode({
              'v': 1,
              'base': 'b',
              'items': {
                'details': {'name': 'Bad'},
                'form': {'type': 'invalid'},
              },
            }),
          ),
        );

        await tester.pumpWidget(
          BlocProvider<EditorDraftCubit>.value(
            value: draftCubit,
            child: _wrapApp(
              DraftFormScaffold(
                title: 'Create Food',
                scope: scope,
                isNew: true,
                baseFingerprint: 'b',
                isDirty: false,
                isBusy: false,
                formVersion: 0,
                encodeDraft: () => null,
                onRestoreDraft: (_) => false,
                onSave: () async => false,
                child: const Text('Body'),
              ),
            ),
          ),
        );
        await tester.pump();
        await _pumpUntilFound(tester, find.text('Body'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();

        final remaining = await tester.runAsync(() => draftRepo.read(scope));
        expect(remaining?.value, isNull);
      },
    );

    testWidgets(
      'MacroGoalEditScreen deletes draft before swapping to savedRefreshFailed screen',
      (tester) async {
        final draftRepo = EditorDraftRepository();
        final draftCubit = EditorDraftCubit(draftRepo);
        addTearDown(draftCubit.close);
        final macroCubit = _StubMacroCubit();
        addTearDown(macroCubit.close);
        const scope = 'macro_goal:new:refresh-fail';
        final empty = MacroGoalDraftSnapshot.empty();
        await tester.runAsync(
          () => draftRepo.write(
            scope,
            empty.encodeDraftEnvelope(base: empty.baseFingerprint()),
          ),
        );

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<EditorDraftCubit>.value(value: draftCubit),
              BlocProvider<MacroTrackingCubit>.value(value: macroCubit),
            ],
            child: _wrapApp(
              const MacroGoalEditScreen.create(draftScope: scope),
            ),
          ),
        );
        await tester.pump();
        await _pumpUntilFound(tester, find.byType(MacroGoalForm));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
        final saveButton = find.byKey(const ValueKey('draft-form-save'));
        await tester.tap(saveButton);
        await _pumpUntilFound(
          tester,
          find.byKey(const ValueKey('macro-goal-reload-button')),
        );

        expect(
          find.byKey(const ValueKey('macro-goal-reload-button')),
          findsOneWidget,
        );
        final remaining = await tester.runAsync(() => draftRepo.read(scope));
        expect(remaining?.value, isNull);
      },
    );
    testWidgets(
      'MacroGoalEditScreen.edit shows Macro goal not found instead of unrelated stale state.error',
      (tester) async {
        final macroCubit = _StubMacroCubit();
        addTearDown(macroCubit.close);
        macroCubit.emit(
          macroCubit.state.copyWith(
            error: const Nullable(
              ErrorState(
                type: 'operationFailure',
                description: 'Unrelated water error',
              ),
            ),
          ),
        );

        await tester.pumpWidget(
          BlocProvider<MacroTrackingCubit>.value(
            value: macroCubit,
            child: _wrapApp(const MacroGoalEditScreen.edit(goalId: 999)),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Macro goal not found'), findsOneWidget);
        expect(find.text('Unrelated water error'), findsNothing);
      },
    );
  });

  group('Blocker #6: Warm-cached edit screen refreshes entity from SQLite', () {
    testWidgets(
      'ExerciseEditScreen.edit waits for refreshed entity instead of freezing stale cache',
      (tester) async {
        const stale = ExerciseDto(
          id: 5,
          name: 'Jog',
          description: '',
          details: CardioExerciseDetails(
            defaultMode: CardioBaseMode.time,
            unitType: CardioUnitType.distance,
            unit: 'km',
          ),
          isFavorite: false,
          createdBy: CreatedBy.user,
          isCardioUnitLocked: false,
        );
        const fresh = ExerciseDto(
          id: 5,
          name: 'Jog Updated',
          description: '',
          details: CardioExerciseDetails(
            defaultMode: CardioBaseMode.time,
            unitType: CardioUnitType.distance,
            unit: 'km',
          ),
          isFavorite: false,
          createdBy: CreatedBy.user,
          isCardioUnitLocked: true,
        );
        final cubit = _StubExerciseCubit(
          initialSelected: stale,
          refreshedExercise: fresh,
        );
        addTearDown(cubit.close);
        final draftCubit = EditorDraftCubit(EditorDraftRepository());
        addTearDown(draftCubit.close);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<ExerciseCubit>.value(value: cubit),
              BlocProvider<EditorDraftCubit>.value(value: draftCubit),
            ],
            child: _wrapApp(const ExerciseEditScreen.edit(exerciseId: 5)),
          ),
        );
        await _pumpUntilFound(tester, find.byType(ExerciseForm));

        expect(find.text('Jog Updated'), findsOneWidget);
        final form = tester.widget<ExerciseForm>(find.byType(ExerciseForm));
        expect(form.allowCardioUnitEditing, isFalse);
      },
    );
  });

  group('Blocker #9: EquipmentDetailsScreen during delete', () {
    testWidgets(
      'EquipmentDetailsScreen does not render un-skeletonized placeholder name during delete',
      (tester) async {
        final deleteCompleter = Completer<bool>();
        const equipment = EquipmentDto(
          id: 9,
          name: 'Kettlebell',
          rarity: EquipmentRarity.common,
          createdBy: CreatedBy.user,
        );
        final cubit = _StubExerciseCubit(
          initialEquipment: equipment,
          deleteCompleter: deleteCompleter,
        );
        addTearDown(cubit.close);

        await tester.pumpWidget(
          BlocProvider<ExerciseCubit>.value(
            value: cubit,
            child: _wrapApp(const EquipmentDetailsScreen(equipmentId: 9)),
          ),
        );
        await tester.pumpAndSettle();

        final deleteButton = find.text('DELETE');
        await tester.ensureVisible(deleteButton);
        await tester.tap(deleteButton);
        await tester.pumpAndSettle();
        final confirmDelete = find.text('DELETE').last;
        await tester.tap(confirmDelete);
        await tester.pump();
        await tester.pump();

        expect(find.text('Loading Equipment Name'), findsNothing);
        deleteCompleter.complete(false);
        await tester.pumpAndSettle();
      },
    );
  });

  group('Blockers #7, #8, #9: Cubit & Repository regression tests', () {
    test(
      'MacroTrackingCubit.getMacroGoal missing ID does not pollute state.error',
      () async {
        final cubit = MacroTrackingCubit(
          macroTrackingRepository: MacroTrackingRepository.create(),
        );
        addTearDown(cubit.close);

        final missing = await cubit.getMacroGoal(999999);
        expect(missing, isNull);
        expect(cubit.state.error, isNull);
      },
    );

    test('duplicateExercise/Food/Recipe preserve selected* and do not clobber isLoading', () async {
      final exRepo = ExerciseRepository.create();
      final exRes = await exRepo.createExercise(
        const ExerciseInput(
          name: 'Orig Ex',
          details: StrengthExerciseDetails(
            muscleGroup: MuscleGroup.push,
            muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
            weightProgress: ExerciseWeightProgress.positive,
          ),
        ),
      );
      expect(exRes.isOk(), isTrue);
      final exCubit = ExerciseCubit(exerciseRepository: exRepo);
      addTearDown(exCubit.close);
      exCubit.emit(
        exCubit.state.copyWith(
          selectedExercise: Nullable(exRes.value),
          isLoading: true,
        ),
      );
      final dupEx = await exCubit.duplicateExercise(exRes.value.id);
      expect(dupEx.value, isNotNull);
      expect(exCubit.state.selectedExercise?.id, exRes.value.id);
      expect(exCubit.state.isLoading, isTrue);

      final foodRepo = FoodRepository.create();
      final foodRes = await foodRepo.createFood(
        const FoodInput(
          name: 'Orig Food',
          category: FoodCategory.grainsAndCereals,
          servingSizeBaseGrams: 100,
          caloriesBase: 100,
          proteinBase: 4,
          carbsBase: 20,
          fatBase: 1,
          portions: [],
        ),
      );
      expect(foodRes.isOk(), isTrue);
      final foodCubit = FoodCubit(foodRepository: foodRepo);
      addTearDown(foodCubit.close);
      foodCubit.emit(
        foodCubit.state.copyWith(
          selectedFood: Nullable(foodRes.value),
          isLoading: true,
        ),
      );
      final dupFood = await foodCubit.duplicateFood(foodRes.value.id);
      expect(dupFood.value, isNotNull);
      expect(foodCubit.state.selectedFood?.id, foodRes.value.id);
      expect(foodCubit.state.isLoading, isTrue);

      final recipeRepo = RecipeRepository.create();
      final recipeRes = await recipeRepo.createRecipe(
        RecipeInput(
          name: 'Orig Recipe',
          servingsYield: 1,
          items: [RecipeItemInput(foodId: foodRes.value.id, amount: 100)],
        ),
      );
      expect(recipeRes.isOk(), isTrue);
      final recipeCubit = RecipeCubit(recipeRepository: recipeRepo);
      addTearDown(recipeCubit.close);
      recipeCubit.emit(
        recipeCubit.state.copyWith(
          selectedRecipe: Nullable(recipeRes.value),
          isLoading: true,
        ),
      );
      final dupRecipe = await recipeCubit.duplicateRecipe(recipeRes.value.id);
      expect(dupRecipe.value, isNotNull);
      expect(recipeCubit.state.selectedRecipe?.id, recipeRes.value.id);
      expect(recipeCubit.state.isLoading, isTrue);
    });

    test('ExerciseCubit.deleteEquipment does not underflow total and recovers when deletePicture throws', () async {
      final exRepo = ExerciseRepository.create();
      final eqRes = await exRepo.createEquipment(
        const EquipmentInput(
          name: 'Cold Equip',
          picture: Nullable(
            PictureData(storage: PictureStorage.files, uri: 'missing.jpg'),
          ),
        ),
      );
      expect(eqRes.isOk(), isTrue);
      final cubit = ExerciseCubit(
        exerciseRepository: exRepo,
        localFileStorageService: LocalFileStorageService(
          directoryProvider: () async =>
              throw const FileSystemException('fs fail'),
        ),
      );
      addTearDown(cubit.close);
      cubit.emit(
        cubit.state.copyWith(
          selectedEquipment: Nullable(
            SelectedEquipment(
              equipment: eqRes.value,
              relatedExercises: const [],
            ),
          ),
        ),
      );

      final deleted = await cubit.deleteEquipment(eqRes.value.id);
      expect(deleted, isTrue);
      expect(cubit.state.equipmentPagination.total, 0);
      expect(cubit.state.isLoading, isFalse);
      expect(cubit.state.selectedEquipment, isNull);
    });
  });
}

extension on ExerciseDraftSnapshot {
  ExerciseDraftSnapshot copyWithName(String value) => ExerciseDraftSnapshot(
    type: type,
    name: value,
    description: description,
    videoUrl: videoUrl,
    muscleGroup: muscleGroup,
    primaryMuscles: primaryMuscles,
    secondaryMuscles: secondaryMuscles,
    weightProgress: weightProgress,
    cardioBaseMode: cardioBaseMode,
    cardioUnitType: cardioUnitType,
    cardioUnit: cardioUnit,
    equipmentIds: equipmentIds,
    difficulty: difficulty,
    isFavorite: isFavorite,
  );

  ExerciseDraftSnapshot copyWithMuscleGroup(
    MuscleGroup group,
    Set<Muscle> primary,
  ) => ExerciseDraftSnapshot(
    type: type,
    name: name,
    description: description,
    videoUrl: videoUrl,
    muscleGroup: group,
    primaryMuscles: primary,
    secondaryMuscles: secondaryMuscles,
    weightProgress: weightProgress,
    cardioBaseMode: cardioBaseMode,
    cardioUnitType: cardioUnitType,
    cardioUnit: cardioUnit,
    equipmentIds: equipmentIds,
    difficulty: difficulty,
    isFavorite: isFavorite,
  );

  ExerciseDraftSnapshot copyWithEquipmentIds(Set<int> ids) =>
      ExerciseDraftSnapshot(
        type: type,
        name: name,
        description: description,
        videoUrl: videoUrl,
        muscleGroup: muscleGroup,
        primaryMuscles: primaryMuscles,
        secondaryMuscles: secondaryMuscles,
        weightProgress: weightProgress,
        cardioBaseMode: cardioBaseMode,
        cardioUnitType: cardioUnitType,
        cardioUnit: cardioUnit,
        equipmentIds: ids,
        difficulty: difficulty,
        isFavorite: isFavorite,
      );
}
