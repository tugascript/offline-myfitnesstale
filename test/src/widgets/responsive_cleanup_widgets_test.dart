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

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/editors/reps_input.dart';

void main() {
  const phoneSize = Size(320, 568);

  testWidgets('equipment search form fits narrow screens with large text', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(phoneSize);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    int? submittedEquipmentId;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: phoneSize,
            textScaler: TextScaler.linear(2),
          ),
          child: Scaffold(
            body: SingleChildScrollView(
              child: Builder(
                builder: (context) => CommonEntitySearchForm(
                  nameLabel: 'Exercise',
                  isLoading: false,
                  initialName: '',
                  initialDifficulty: null,
                  initialMuscleGroup: null,
                  initialEquipmentId: null,
                  equipmentSelection: const {1: 'Barbell'},
                  initialIsFavorite: false,
                  onSubmit:
                      ({
                        required String name,
                        required Difficulty? difficulty,
                        required MuscleGroup? muscleGroup,
                        required int? equipmentId,
                        required bool isFavourite,
                        required CreatedBy? createdBy,
                      }) {
                        submittedEquipmentId = equipmentId;
                      },
                ),
              ),
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    await tester.tap(find.text('All Equipment'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Barbell').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.search).last);
    await tester.pump();
    expect(submittedEquipmentId, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('confirmation dialog scrolls long content on a narrow phone', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(phoneSize);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: MediaQuery(
          data: const MediaQueryData(
            size: phoneSize,
            textScaler: TextScaler.linear(2),
          ),
          child: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => AppConfirmationDialog(
                    title: 'Delete this very important item',
                    content: List.filled(
                      12,
                      'This action has a detailed consequence.',
                    ).join(' '),
                    onConfirm: () {},
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.byType(AppConfirmationDialog), findsOneWidget);
    expect(find.byType(SingleChildScrollView), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'destructive confirmation dialog uses AppModal with title and icon',
    (tester) async {
      await tester.binding.setSurfaceSize(phoneSize);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var confirmed = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(size: phoneSize, textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => AppConfirmationDialog(
                    title: 'Delete Item',
                    icon: Icons.delete,
                    content: 'Are you sure you want to delete this item?',
                    confirmLabel: 'Delete',
                    isDestructive: true,
                    onConfirm: () => confirmed = true,
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(
        MediaQuery.textScalerOf(
          tester.element(find.byType(AppConfirmationDialog)),
        ),
        const TextScaler.linear(2),
      );
      expect(find.byType(AppModal), findsOneWidget);
      expect(find.text('DELETE ITEM'), findsOneWidget);
      expect(find.byIcon(Icons.delete), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('DELETE'));
      await tester.pumpAndSettle();
      expect(confirmed, isTrue);
      expect(find.byType(AppModal), findsNothing);
    },
  );

  testWidgets(
    'RepsInput sheet keeps Confirm inside 390px viewport at 200% text scale',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      String? confirmedMin;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: RepsInput(
                initialMinReps: 8,
                initialMaxReps: 12,
                toMaxReps: false,
                minRepsOnChanged: (val) => confirmedMin = val,
                maxRepsOnChanged: (_) {},
                onToMaxRepsChanged: (_) {},
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byType(AppTextFormField));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final confirmFinder = find.text('CONFIRM');
      expect(confirmFinder, findsOneWidget);
      final confirmRect = tester.getRect(confirmFinder);
      expect(confirmRect.left, greaterThanOrEqualTo(0));
      expect(confirmRect.right, lessThanOrEqualTo(390));

      await tester.tap(confirmFinder);
      await tester.pumpAndSettle();
      expect(confirmedMin, '8');
    },
  );
}
