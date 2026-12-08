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
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/utils/display_names.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/core/sizes/data_display_sizes.dart';
import 'package:myfitnesstale/src/ui/core/sizes/screen_size.dart';
import 'package:myfitnesstale/src/ui/core/widgets/base_badge.dart';
import 'package:myfitnesstale/src/ui/core/widgets/difficulty_badge.dart';
import 'package:myfitnesstale/src/ui/core/widgets/optional_badge.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/workout_phase_badge.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/workout_plan_schedule_type_badge.dart';

void main() {
  final sizes = DataDisplaySizes.getDataDisplaySizes(ScreenSize.md);

  Widget wrapWithMaterialApp(Widget child, {ColorScheme? colorScheme}) {
    return MaterialApp(
      theme: colorScheme == null ? null : ThemeData(colorScheme: colorScheme),
      home: Scaffold(body: Center(child: child)),
    );
  }

  group('BaseBadge', () {
    testWidgets(
      'renders default sizing from sizes, square border, alpha fill, and text styling',
      (tester) async {
        const color = Colors.teal;

        await tester.pumpWidget(
          wrapWithMaterialApp(
            BaseBadge(label: 'Sample', color: color, sizes: sizes),
          ),
        );

        final container = tester.widget<Container>(find.byType(Container).last);
        expect(
          container.padding,
          EdgeInsets.symmetric(
            horizontal: sizes.halfPadding,
            vertical: sizes.quarterPadding,
          ),
        );

        final decoration = container.decoration! as BoxDecoration;
        expect(decoration.color, color.withValues(alpha: 0.2));
        expect(decoration.border, Border.all(color: color, width: 1));
        expect(decoration.borderRadius, isNull);

        final text = tester.widget<Text>(find.text('Sample'));
        expect(text.textAlign, TextAlign.center);
        expect(text.style?.color, color);
        expect(text.style?.fontSize, sizes.fontSize);
        expect(text.style?.fontWeight, FontWeight.w600);
      },
    );

    testWidgets('renders compact sizing when isCompact is true', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithMaterialApp(
          BaseBadge(
            label: 'Compact',
            color: Colors.indigo,
            sizes: sizes,
            isCompact: true,
          ),
        ),
      );

      final container = tester.widget<Container>(find.byType(Container).last);
      expect(
        container.padding,
        EdgeInsets.symmetric(
          horizontal: sizes.quarterPadding,
          vertical: sizes.eighthPadding,
        ),
      );

      final text = tester.widget<Text>(find.text('Compact'));
      expect(text.textAlign, TextAlign.center);
      expect(text.style?.fontSize, sizes.smallFontSize);
      expect(text.style?.fontWeight, FontWeight.w400);
    });

    testWidgets(
      'supports explicit padding, fontSize, fontWeight, and textAlign overrides',
      (tester) async {
        const customPadding = EdgeInsets.symmetric(horizontal: 6, vertical: 3);

        await tester.pumpWidget(
          wrapWithMaterialApp(
            BaseBadge(
              label: 'Override',
              color: Colors.amber,
              sizes: sizes,
              isCompact: true,
              padding: customPadding,
              fontSize: 15,
              fontWeight: FontWeight.bold,
              textAlign: TextAlign.start,
            ),
          ),
        );

        final container = tester.widget<Container>(find.byType(Container).last);
        expect(container.padding, customPadding);
        final text = tester.widget<Text>(find.text('Override'));
        expect(text.textAlign, TextAlign.start);
        expect(text.style?.fontSize, 15);
        expect(text.style?.fontWeight, FontWeight.bold);
      },
    );
  });

  group('DifficultyBadge', () {
    testWidgets('renders via BaseBadge for all difficulties including null', (
      tester,
    ) async {
      final cases = <(Difficulty?, Color)>[
        (Difficulty.beginner, Colors.green),
        (Difficulty.beginnerIntermediate, Colors.lightGreen),
        (Difficulty.intermediate, Colors.orange),
        (Difficulty.intermediateAdvanced, Colors.deepOrange),
        (Difficulty.advanced, Colors.red),
        (null, Colors.grey),
      ];

      for (final (difficulty, expectedColor) in cases) {
        await tester.pumpWidget(
          wrapWithMaterialApp(
            DifficultyBadge(difficulty: difficulty, sizes: sizes),
          ),
        );

        final baseBadge = tester.widget<BaseBadge>(find.byType(BaseBadge));
        expect(
          baseBadge.label,
          EnumDisplayNames.getDifficultyDisplayName(difficulty),
        );
        expect(baseBadge.color, expectedColor);
        expect(baseBadge.sizes, sizes);
        expect(baseBadge.isCompact, isFalse);

        final container = tester.widget<Container>(find.byType(Container).last);
        expect(
          container.padding,
          EdgeInsets.symmetric(
            horizontal: sizes.halfPadding,
            vertical: sizes.quarterPadding,
          ),
        );
        final text = tester.widget<Text>(
          find.text(EnumDisplayNames.getDifficultyDisplayName(difficulty)),
        );
        expect(text.style?.fontSize, sizes.fontSize);
        expect(text.style?.fontWeight, FontWeight.w600);
      }
    });

    testWidgets('supports compact mode via BaseBadge', (tester) async {
      await tester.pumpWidget(
        wrapWithMaterialApp(
          DifficultyBadge(
            difficulty: Difficulty.intermediate,
            sizes: sizes,
            isCompact: true,
          ),
        ),
      );

      final baseBadge = tester.widget<BaseBadge>(find.byType(BaseBadge));
      expect(baseBadge.isCompact, isTrue);

      final container = tester.widget<Container>(find.byType(Container).last);
      expect(
        container.padding,
        EdgeInsets.symmetric(
          horizontal: sizes.quarterPadding,
          vertical: sizes.eighthPadding,
        ),
      );
      final text = tester.widget<Text>(
        find.text(
          EnumDisplayNames.getDifficultyDisplayName(Difficulty.intermediate),
        ),
      );
      expect(text.style?.fontSize, sizes.smallFontSize);
      expect(text.style?.fontWeight, FontWeight.w400);
    });
  });

  group('WorkoutPhaseBadge', () {
    testWidgets('renders compact via BaseBadge for non-null and null phases', (
      tester,
    ) async {
      final cases = <(WorkoutPhase?, Color)>[
        (WorkoutPhase.endurance, Colors.green),
        (WorkoutPhase.hypertrophy, Colors.yellow.shade700),
        (WorkoutPhase.maxStrength, Colors.orange),
        (WorkoutPhase.power, Colors.red),
        (null, Colors.grey),
      ];

      for (final (phase, expectedColor) in cases) {
        await tester.pumpWidget(
          wrapWithMaterialApp(WorkoutPhaseBadge(sizes: sizes, phase: phase)),
        );

        final baseBadge = tester.widget<BaseBadge>(find.byType(BaseBadge));
        expect(
          baseBadge.label,
          EnumDisplayNames.getWorkoutPhaseDisplayName(phase),
        );
        expect(baseBadge.color, expectedColor);
        expect(baseBadge.sizes, sizes);
        expect(baseBadge.isCompact, isTrue);
        expect(baseBadge.padding, isNull);
        expect(baseBadge.fontSize, isNull);
        expect(baseBadge.fontWeight, isNull);

        final container = tester.widget<Container>(find.byType(Container).last);
        expect(
          container.padding,
          EdgeInsets.symmetric(
            horizontal: sizes.quarterPadding,
            vertical: sizes.eighthPadding,
          ),
        );
        final text = tester.widget<Text>(
          find.text(EnumDisplayNames.getWorkoutPhaseDisplayName(phase)),
        );
        expect(text.style?.fontSize, sizes.smallFontSize);
        expect(text.style?.fontWeight, FontWeight.w400);
      }
    });
  });

  group('WorkoutPlanScheduleTypeBadge', () {
    testWidgets(
      'renders fixed, moving, and null schedule types via BaseBadge',
      (tester) async {
        const primaryColor = Colors.blue;
        const secondaryColor = Colors.deepPurple;
        final colorScheme = ColorScheme.fromSeed(seedColor: Colors.blue)
            .copyWith(primary: primaryColor, secondary: secondaryColor);

        final cases = <(WorkoutPlanScheduleType?, Color)>[
          (WorkoutPlanScheduleType.fixed, primaryColor),
          (WorkoutPlanScheduleType.moving, secondaryColor),
          (null, Colors.grey),
        ];

        for (final (scheduleType, expectedColor) in cases) {
          await tester.pumpWidget(
            wrapWithMaterialApp(
              WorkoutPlanScheduleTypeBadge(
                scheduleType: scheduleType,
                sizes: sizes,
              ),
              colorScheme: colorScheme,
            ),
          );

          final baseBadge = tester.widget<BaseBadge>(find.byType(BaseBadge));
          expect(
            baseBadge.label,
            EnumDisplayNames.getWorkoutPlanScheduleTypeDisplayName(
              scheduleType,
            ),
          );
          expect(baseBadge.color, expectedColor);
          expect(baseBadge.sizes, sizes);
          expect(baseBadge.isCompact, isFalse);

          final container = tester.widget<Container>(
            find.byType(Container).last,
          );
          expect(
            container.padding,
            EdgeInsets.symmetric(
              horizontal: sizes.halfPadding,
              vertical: sizes.quarterPadding,
            ),
          );
        }
      },
    );

    testWidgets('supports compact mode via BaseBadge', (tester) async {
      await tester.pumpWidget(
        wrapWithMaterialApp(
          WorkoutPlanScheduleTypeBadge(
            scheduleType: WorkoutPlanScheduleType.fixed,
            sizes: sizes,
            isCompact: true,
          ),
        ),
      );

      final baseBadge = tester.widget<BaseBadge>(find.byType(BaseBadge));
      expect(baseBadge.isCompact, isTrue);

      final container = tester.widget<Container>(find.byType(Container).last);
      expect(
        container.padding,
        EdgeInsets.symmetric(
          horizontal: sizes.quarterPadding,
          vertical: sizes.eighthPadding,
        ),
      );
      final text = tester.widget<Text>(find.text('Fixed Weekly'));
      expect(text.style?.fontSize, sizes.smallFontSize);
      expect(text.style?.fontWeight, FontWeight.w400);
    });
  });

  group('OptionalBadge', () {
    testWidgets('renders default layout via BaseBadge using theme secondary', (
      tester,
    ) async {
      const secondaryColor = Colors.deepPurple;
      final colorScheme = ColorScheme.fromSeed(seedColor: Colors.blue)
          .copyWith(secondary: secondaryColor);

      await tester.pumpWidget(
        wrapWithMaterialApp(
          OptionalBadge(sizes: sizes),
          colorScheme: colorScheme,
        ),
      );

      final baseBadge = tester.widget<BaseBadge>(find.byType(BaseBadge));
      expect(baseBadge.label, 'Optional');
      expect(baseBadge.color, secondaryColor);
      expect(baseBadge.sizes, sizes);
      expect(baseBadge.isCompact, isFalse);

      final container = tester.widget<Container>(find.byType(Container).last);
      expect(
        container.padding,
        EdgeInsets.symmetric(
          horizontal: sizes.halfPadding,
          vertical: sizes.quarterPadding,
        ),
      );
      final text = tester.widget<Text>(find.text('Optional'));
      expect(text.style?.fontSize, sizes.fontSize);
      expect(text.style?.fontWeight, FontWeight.w600);
    });

    testWidgets('renders compact layout via BaseBadge', (tester) async {
      await tester.pumpWidget(
        wrapWithMaterialApp(OptionalBadge(sizes: sizes, isCompact: true)),
      );

      final baseBadge = tester.widget<BaseBadge>(find.byType(BaseBadge));
      expect(baseBadge.label, 'Optional');
      expect(baseBadge.sizes, sizes);
      expect(baseBadge.isCompact, isTrue);

      final container = tester.widget<Container>(find.byType(Container).last);
      expect(
        container.padding,
        EdgeInsets.symmetric(
          horizontal: sizes.quarterPadding,
          vertical: sizes.eighthPadding,
        ),
      );
      final text = tester.widget<Text>(find.text('Optional'));
      expect(text.style?.fontSize, sizes.smallFontSize);
      expect(text.style?.fontWeight, FontWeight.w400);
    });
  });
}
