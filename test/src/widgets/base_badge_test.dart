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
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/workout_phase_badge.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/workout_plan_schedule_type_badge.dart';

void main() {
  const sizes = AppSizes.md;

  Widget wrapWithMaterialApp(Widget child, {ColorScheme? colorScheme}) {
    return MaterialApp(
      theme: colorScheme == null ? null : ThemeData(colorScheme: colorScheme),
      home: AppSizesScope(
        sizes: sizes,
        child: Scaffold(body: Center(child: child)),
      ),
    );
  }

  group('AppBadge', () {
    testWidgets(
      'renders default sizing from sizes, square border, alpha fill, and text styling',
      (tester) async {
        const color = Colors.teal;

        await tester.pumpWidget(
          wrapWithMaterialApp(const AppBadge(label: 'Sample', color: color)),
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
        expect(text.style?.color, AppColorsExtension.light.textPrimary);
        expect(text.style?.fontSize, sizes.fontSize);
        expect(text.style?.fontWeight, FontWeight.w600);
      },
    );

    testWidgets('honors explicit textColor override', (tester) async {
      const explicitTextColor = Colors.deepPurple;
      await tester.pumpWidget(
        wrapWithMaterialApp(
          const AppBadge(
            label: 'Override',
            color: Colors.teal,
            textColor: explicitTextColor,
          ),
        ),
      );
      final text = tester.widget<Text>(find.text('Override'));
      expect(text.style?.color, explicitTextColor);
    });

    testWidgets('renders compact sizing when isCompact is true', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithMaterialApp(
          const AppBadge(
            label: 'Compact',
            color: Colors.indigo,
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
  });

  group('DifficultyBadge', () {
    testWidgets('renders via AppBadge for all difficulties including null', (
      tester,
    ) async {
      final cases = <(Difficulty?, Color)>[
        (Difficulty.beginner, AppColorsExtension.light.success),
        (
          Difficulty.beginnerIntermediate,
          AppColorsExtension.light.accentLightGreen,
        ),
        (Difficulty.intermediate, AppColorsExtension.light.accentOrange),
        (
          Difficulty.intermediateAdvanced,
          AppColorsExtension.light.accentDeepOrange,
        ),
        (Difficulty.advanced, AppColorsExtension.light.danger),
        (null, AppColorsExtension.light.disabled),
      ];

      for (final (difficulty, expectedColor) in cases) {
        await tester.pumpWidget(
          wrapWithMaterialApp(DifficultyBadge(difficulty: difficulty)),
        );

        final appBadge = tester.widget<AppBadge>(find.byType(AppBadge));
        expect(
          appBadge.label,
          EnumDisplayNames.getDifficultyDisplayName(difficulty),
        );
        expect(appBadge.color, expectedColor);
        expect(appBadge.isCompact, isFalse);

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

    testWidgets('supports compact mode via AppBadge', (tester) async {
      await tester.pumpWidget(
        wrapWithMaterialApp(
          const DifficultyBadge(
            difficulty: Difficulty.intermediate,
            isCompact: true,
          ),
        ),
      );

      final appBadge = tester.widget<AppBadge>(find.byType(AppBadge));
      expect(appBadge.isCompact, isTrue);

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
    testWidgets('renders compact via AppBadge for non-null and null phases', (
      tester,
    ) async {
      final cases = <(WorkoutPhase?, Color)>[
        (WorkoutPhase.endurance, AppColorsExtension.light.success),
        (WorkoutPhase.hypertrophy, AppColorsExtension.light.accentAmber),
        (WorkoutPhase.maxStrength, AppColorsExtension.light.accentOrange),
        (WorkoutPhase.power, AppColorsExtension.light.danger),
        (null, AppColorsExtension.light.disabled),
      ];

      for (final (phase, expectedColor) in cases) {
        await tester.pumpWidget(
          wrapWithMaterialApp(WorkoutPhaseBadge(phase: phase)),
        );

        final appBadge = tester.widget<AppBadge>(find.byType(AppBadge));
        expect(
          appBadge.label,
          EnumDisplayNames.getWorkoutPhaseDisplayName(phase),
        );
        expect(appBadge.color, expectedColor);
        expect(appBadge.isCompact, isTrue);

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
    testWidgets('renders fixed, moving, and null schedule types via AppBadge', (
      tester,
    ) async {
      const primaryColor = Colors.blue;
      const secondaryColor = Colors.deepPurple;
      final colorScheme = ColorScheme.fromSeed(seedColor: Colors.blue)
          .copyWith(primary: primaryColor, secondary: secondaryColor);

      final cases = <(WorkoutPlanScheduleType?, Color)>[
        (WorkoutPlanScheduleType.fixed, primaryColor),
        (WorkoutPlanScheduleType.moving, secondaryColor),
        (null, AppColorsExtension.light.disabled),
      ];

      for (final (scheduleType, expectedColor) in cases) {
        await tester.pumpWidget(
          wrapWithMaterialApp(
            WorkoutPlanScheduleTypeBadge(scheduleType: scheduleType),
            colorScheme: colorScheme,
          ),
        );

        final appBadge = tester.widget<AppBadge>(find.byType(AppBadge));
        expect(
          appBadge.label,
          EnumDisplayNames.getWorkoutPlanScheduleTypeDisplayName(scheduleType),
        );
        expect(appBadge.color, expectedColor);
        expect(appBadge.isCompact, isFalse);

        final container = tester.widget<Container>(find.byType(Container).last);
        expect(
          container.padding,
          EdgeInsets.symmetric(
            horizontal: sizes.halfPadding,
            vertical: sizes.quarterPadding,
          ),
        );
      }
    });

    testWidgets('supports compact mode via AppBadge', (tester) async {
      await tester.pumpWidget(
        wrapWithMaterialApp(
          const WorkoutPlanScheduleTypeBadge(
            scheduleType: WorkoutPlanScheduleType.fixed,
            isCompact: true,
          ),
        ),
      );

      final appBadge = tester.widget<AppBadge>(find.byType(AppBadge));
      expect(appBadge.isCompact, isTrue);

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
    testWidgets('renders default layout via AppBadge using theme secondary', (
      tester,
    ) async {
      const secondaryColor = Colors.deepPurple;
      final colorScheme = ColorScheme.fromSeed(seedColor: Colors.blue)
          .copyWith(secondary: secondaryColor);

      await tester.pumpWidget(
        wrapWithMaterialApp(const OptionalBadge(), colorScheme: colorScheme),
      );

      final appBadge = tester.widget<AppBadge>(find.byType(AppBadge));
      expect(appBadge.label, 'Optional');
      expect(appBadge.color, secondaryColor);
      expect(appBadge.isCompact, isFalse);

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

    testWidgets('renders compact layout via AppBadge', (tester) async {
      await tester.pumpWidget(
        wrapWithMaterialApp(const OptionalBadge(isCompact: true)),
      );

      final appBadge = tester.widget<AppBadge>(find.byType(AppBadge));
      expect(appBadge.label, 'Optional');
      expect(appBadge.isCompact, isTrue);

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
