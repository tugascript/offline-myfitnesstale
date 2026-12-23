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

import '../../../data/repositories/macros/dtos/macro_tracking_dto.dart';
import '../../core/design_system/design_system.dart';
import './nutrition_hour_row.dart';

class NutritionTimelineWidget extends StatefulWidget {
  final List<MealLogDto> meals;
  final DateTime selectedDate;
  final DateTime Function()? now;
  final ValueChanged<int>? onAdd;
  final void Function(MealLogDto meal, MealLogItemDto item)? onEdit;
  final ValueChanged<MealLogItemDto> onDelete;

  const NutritionTimelineWidget({
    super.key,
    required this.meals,
    required this.selectedDate,
    this.now,
    this.onAdd,
    this.onEdit,
    required this.onDelete,
  });

  @override
  State<NutritionTimelineWidget> createState() =>
      _NutritionTimelineWidgetState();
}

class _NutritionTimelineWidgetState extends State<NutritionTimelineWidget> {
  bool _showAllHours = false;
  late List<List<MealLogDto>> _hours = _bucketMeals(widget.meals);

  static List<List<MealLogDto>> _bucketMeals(List<MealLogDto> meals) {
    final hours = List.generate(24, (_) => <MealLogDto>[]);
    for (final meal in meals) {
      if (meal.items.isNotEmpty) {
        hours[meal.logTime.toLocal().hour].add(meal);
      }
    }
    for (final hour in hours) {
      if (hour.length > 1) {
        hour.sort((a, b) {
          final timeOrder = a.logTime.compareTo(b.logTime);
          return timeOrder == 0 ? a.id.compareTo(b.id) : timeOrder;
        });
      }
    }
    return hours;
  }

  @override
  void didUpdateWidget(covariant NutritionTimelineWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!DateUtils.isSameDay(oldWidget.selectedDate, widget.selectedDate)) {
      _showAllHours = false;
    }
    if (!identical(oldWidget.meals, widget.meals)) {
      _hours = _bucketMeals(widget.meals);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final hours = _hours;
    final currentNow = widget.now?.call() ?? DateTime.now();
    final isToday = DateUtils.isSameDay(widget.selectedDate, currentNow);
    final visibleHours = _showAllHours
        ? List<int>.generate(24, (index) => index)
        : [
            for (var hour = 0; hour < 24; hour++)
              if (hours[hour].isNotEmpty ||
                  (isToday && currentNow.hour == hour))
                hour,
          ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.only(bottom: sizes.spacing),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: sizes.halfSpacing,
            runSpacing: sizes.quarterSpacing,
            children: [
              Text(
                'FOOD TIMELINE',
                style: TextStyle(
                  fontSize: sizes.subtitleFontSize,
                  fontWeight: FontWeight.bold,
                ),
              ),
              AppTextButton(
                key: const ValueKey('nutrition-timeline-toggle-hours'),
                isDense: true,
                uppercase: false,
                icon: _showAllHours ? Icons.unfold_less : Icons.unfold_more,
                label: _showAllHours ? 'Hide empty' : 'Show all 24h',
                onPressed: () {
                  setState(() {
                    _showAllHours = !_showAllHours;
                  });
                },
              ),
            ],
          ),
        ),
        if (!_showAllHours && visibleHours.isEmpty)
          AppEmptyState.list(
            icon: Icons.restaurant_menu,
            message: 'No meals logged for this day',
          )
        else
          for (final hour in visibleHours)
            NutritionHourRow(
              key: ValueKey('nutrition-hour-$hour'),
              hour: hour,
              meals: hours[hour],
              isCurrentHour: isToday && currentNow.hour == hour,
              onAdd: widget.onAdd == null ? null : () => widget.onAdd!(hour),
              onEdit: widget.onEdit,
              onDelete: widget.onDelete,
            ),
      ],
    );
  }
}
