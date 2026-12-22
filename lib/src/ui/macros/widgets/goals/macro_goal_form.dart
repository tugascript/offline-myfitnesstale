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

import '../../../../data/repositories/macros/dtos/macro_tracking_dto.dart';
import '../../../../data/repositories/macros/inputs/day_macro_goal_input.dart';
import '../../../../data/repositories/macros/inputs/week_macro_goal_input.dart';
import '../../../../data/utils/display_names.dart';
import '../../../../data/utils/enums.dart';
import '../../../../utils/nullable.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/converters.dart';
import '../../utils/macro_goal_form_defaults.dart';
import './macro_goal_day_group_card.dart';
import './macro_goal_draft_codec.dart';

class MacroGoalForm extends StatefulWidget {
  final MacroGoalDto? existingGoal;
  final MacroGoalFormDefaults? defaults;
  final bool isLoading;
  final bool showSubmitButton;
  final String? submitLabel;
  final IconData? submitIcon;
  final ValueChanged<MacroGoalDraftSnapshot>? onSnapshotChanged;
  final void Function(WeekMacroGoalInput input) onSubmit;

  const MacroGoalForm({
    super.key,
    this.existingGoal,
    this.defaults,
    this.isLoading = false,
    this.showSubmitButton = true,
    this.submitLabel,
    this.submitIcon,
    this.onSnapshotChanged,
    required this.onSubmit,
  });

  @override
  State<MacroGoalForm> createState() => MacroGoalFormState();
}

class MacroGoalFormState extends State<MacroGoalForm> {
  final _formKey = GlobalKey<FormState>();
  late final _FormData _data;
  String? _dayValidationError;
  bool _suppressSnapshot = false;

  late final TextEditingController _nameController;
  late final TextEditingController _caloriesController;
  late final TextEditingController _proteinController;
  late final TextEditingController _carbsController;
  late final TextEditingController _fatController;
  late final TextEditingController _waterController;

  static const Map<DayOfWeek, String> _dayLabels = {
    DayOfWeek.monday: 'Mon',
    DayOfWeek.tuesday: 'Tue',
    DayOfWeek.wednesday: 'Wed',
    DayOfWeek.thursday: 'Thu',
    DayOfWeek.friday: 'Fri',
    DayOfWeek.saturday: 'Sat',
    DayOfWeek.sunday: 'Sun',
  };

  @override
  void initState() {
    super.initState();
    final g = widget.existingGoal;
    final d = widget.defaults;
    final goalType = g?.goalType ?? MacroGoalType.flat;
    final phase = g?.phase ?? d?.phase ?? WeightGoalPhase.maintain;
    final name = g?.name ?? d?.name ?? 'Daily Target';
    final calories = g?.targetCalories ?? d?.targetCalories ?? 2000;
    final protein = g?.targetProtein ?? d?.targetProtein ?? 150;
    final carbs = g?.targetCarbs ?? d?.targetCarbs ?? 200;
    final fat = g?.targetFat ?? d?.targetFat ?? 65;
    final water = g?.targetWaterIntakeMl ?? d?.targetWaterIntakeMl ?? 2500;
    bool calcFromMacros = true;
    if (g != null) {
      calcFromMacros =
          g.targetCalories ==
          Converters.macrosToCalories(
            protein: g.targetProtein,
            carbs: g.targetCarbs,
            fats: g.targetFat,
          );
    } else if (d?.targetCalories != null) {
      calcFromMacros =
          calories ==
          Converters.macrosToCalories(
            protein: protein,
            carbs: carbs,
            fats: fat,
          );
    }

    _data = _FormData(
      goalType: goalType,
      phase: phase,
      name: name,
      calories: calories,
      protein: protein,
      carbs: carbs,
      fat: fat,
      water: water,
      calculateCaloriesFromMacros: calcFromMacros,
    );

    _nameController = TextEditingController(text: _data.name);
    _caloriesController = TextEditingController(
      text: _data.calories.toString(),
    );
    _proteinController = TextEditingController(text: _data.protein.toString());
    _carbsController = TextEditingController(text: _data.carbs.toString());
    _fatController = TextEditingController(text: _data.fat.toString());
    _waterController = TextEditingController(
      text: g != null
          ? (g.targetWaterIntakeMl?.toString() ?? '2500')
          : (d?.targetWaterIntakeMl?.toString() ?? '2500'),
    );

    for (final controller in [
      _proteinController,
      _carbsController,
      _fatController,
    ]) {
      controller.addListener(_updateCalculatedCalories);
    }
    _updateCalculatedCalories();
    _initDayGroups(g);
    for (final controller in [
      _nameController,
      _caloriesController,
      _proteinController,
      _carbsController,
      _fatController,
      _waterController,
    ]) {
      controller.addListener(_emitSnapshot);
    }
  }

  MacroGoalDraftSnapshot buildSnapshot() => MacroGoalDraftSnapshot(
    goalType: _data.goalType,
    phase: _data.phase,
    name: _nameController.text,
    calories: _caloriesController.text,
    protein: _proteinController.text,
    carbs: _carbsController.text,
    fat: _fatController.text,
    water: _waterController.text,
    calculateCaloriesFromMacros: _data.calculateCaloriesFromMacros,
    dayGroups: _data.goalType == MacroGoalType.calorieCycling
        ? [
            for (final g in _data.dayGroups)
              MacroGoalDayGroupDraftSnapshot(
                days: g.selectedDays.toSet().toList()
                  ..sort((a, b) => a.value.compareTo(b.value)),
                calories: g.caloriesController.text,
                protein: g.proteinController.text,
                carbs: g.carbsController.text,
                fat: g.fatController.text,
                water: g.waterController.text,
                calculateCaloriesFromMacros: g.calculateCaloriesFromMacros,
                preservedName: g.preservedName,
                preservedFiber: g.preservedFiber,
                preservedSodium: g.preservedSodium,
                preservedPhase: g.preservedPhase,
              ),
          ]
        : const [],
  );

  void _emitSnapshot() {
    if (_suppressSnapshot) return;
    widget.onSnapshotChanged?.call(buildSnapshot());
  }

  void applySnapshot(MacroGoalDraftSnapshot snapshot) {
    _suppressSnapshot = true;
    try {
      setState(() {
        _data.goalType = snapshot.goalType;
        _data.phase = snapshot.phase;
        _data.name = snapshot.name;
        _data.calories = int.tryParse(snapshot.calories) ?? 0;
        _data.protein = int.tryParse(snapshot.protein) ?? 0;
        _data.carbs = int.tryParse(snapshot.carbs) ?? 0;
        _data.fat = int.tryParse(snapshot.fat) ?? 0;
        _data.water = int.tryParse(snapshot.water.trim());
        _data.calculateCaloriesFromMacros =
            snapshot.calculateCaloriesFromMacros;
        _nameController.text = snapshot.name;
        _caloriesController.text = snapshot.calories;
        _proteinController.text = snapshot.protein;
        _carbsController.text = snapshot.carbs;
        _fatController.text = snapshot.fat;
        _waterController.text = snapshot.water;
        _dayValidationError = null;
        for (final group in _data.dayGroups) {
          group.dispose();
        }
        _data.dayGroups.clear();
        if (snapshot.dayGroups.isNotEmpty) {
          _data.cyclingGroupsCustomized = true;
          for (final g in snapshot.dayGroups) {
            _data.dayGroups.add(
              DayGroupFormState(
                calories: g.calories,
                protein: g.protein,
                carbs: g.carbs,
                fat: g.fat,
                water: g.water,
                days: g.days,
                preservedName: g.preservedName,
                preservedFiber: g.preservedFiber,
                preservedSodium: g.preservedSodium,
                preservedPhase: g.preservedPhase ?? snapshot.phase,
                calculateCaloriesFromMacros: g.calculateCaloriesFromMacros,
                onChanged: _onDayGroupChanged,
              ),
            );
          }
        } else if (snapshot.goalType == MacroGoalType.calorieCycling) {
          _createDefaultCyclingGroups();
        }
      });
    } finally {
      _suppressSnapshot = false;
    }
  }

  void _initDayGroups(MacroGoalDto? g) {
    if (g != null &&
        g.goalType == MacroGoalType.calorieCycling &&
        g.days.isNotEmpty) {
      _data.cyclingGroupsCustomized = true;
      for (int i = 0; i < g.days.length; i++) {
        final d = g.days[i];
        final isCalculated =
            d.targetCalories ==
            Converters.macrosToCalories(
              protein: d.targetProtein,
              carbs: d.targetCarbs,
              fats: d.targetFat,
            );
        _data.dayGroups.add(
          DayGroupFormState(
            calories: d.targetCalories.toString(),
            protein: d.targetProtein.toString(),
            carbs: d.targetCarbs.toString(),
            fat: d.targetFat.toString(),
            water: d.targetWaterIntakeMl?.toString() ?? '',
            days: d.days,
            preservedName: d.name,
            preservedFiber: d.targetFiber,
            preservedSodium: d.targetSodium,
            preservedPhase: d.phase,
            calculateCaloriesFromMacros: isCalculated,
            onChanged: _onDayGroupChanged,
          ),
        );
      }
    }
  }

  void _createDefaultCyclingGroups() {
    for (final group in _data.dayGroups) {
      group.dispose();
    }
    _data.dayGroups.clear();
    _data.cyclingGroupsCustomized = false;
    final defaultProtein = widget.defaults?.targetProtein ?? 150;
    final defaultCarbs = widget.defaults?.targetCarbs ?? 200;
    final defaultFat = widget.defaults?.targetFat ?? 65;
    final baseProtein = _proteinController.text.isNotEmpty
        ? _proteinController.text
        : defaultProtein.toString();
    final baseCarbs = _carbsController.text.isNotEmpty
        ? _carbsController.text
        : defaultCarbs.toString();
    final baseFat = _fatController.text.isNotEmpty
        ? _fatController.text
        : defaultFat.toString();
    final baseWater = _waterController.text;
    final weekendCarbs = ((int.tryParse(baseCarbs) ?? defaultCarbs) + 50)
        .toString();
    final existingDay =
        widget.existingGoal != null && widget.existingGoal!.days.length == 1
        ? widget.existingGoal!.days.first
        : null;
    final preservedFiber =
        existingDay?.targetFiber ?? widget.existingGoal?.targetFiber;
    final preservedSodium =
        existingDay?.targetSodium ?? widget.existingGoal?.targetSodium;
    final preservedPhase = _data.phase;

    _data.dayGroups.add(
      DayGroupFormState(
        calories: _caloriesController.text,
        protein: baseProtein,
        carbs: baseCarbs,
        fat: baseFat,
        water: baseWater,
        days: const [
          DayOfWeek.monday,
          DayOfWeek.tuesday,
          DayOfWeek.wednesday,
          DayOfWeek.thursday,
          DayOfWeek.friday,
        ],
        preservedFiber: preservedFiber,
        preservedSodium: preservedSodium,
        preservedPhase: preservedPhase,
        calculateCaloriesFromMacros: _data.calculateCaloriesFromMacros,
        onChanged: _onDayGroupChanged,
      ),
    );
    _data.dayGroups.add(
      DayGroupFormState(
        calories: _caloriesController.text,
        protein: baseProtein,
        carbs: weekendCarbs,
        fat: baseFat,
        water: baseWater,
        days: const [DayOfWeek.saturday, DayOfWeek.sunday],
        preservedFiber: preservedFiber,
        preservedSodium: preservedSodium,
        preservedPhase: preservedPhase,
        calculateCaloriesFromMacros: _data.calculateCaloriesFromMacros,
        onChanged: _onDayGroupChanged,
      ),
    );
  }

  void _onDayGroupChanged() {
    _data.cyclingGroupsCustomized = true;
    if (mounted) {
      setState(() {});
    }
    _emitSnapshot();
  }

  void _setGoalType(MacroGoalType type) {
    if (_data.goalType == type) return;
    setState(() {
      _data.goalType = type;
      _dayValidationError = null;
      if (type == MacroGoalType.calorieCycling &&
          (_data.dayGroups.isEmpty || !_data.cyclingGroupsCustomized)) {
        _createDefaultCyclingGroups();
      }
    });
    _emitSnapshot();
  }

  void _updateCalculatedCalories() {
    if (!_data.calculateCaloriesFromMacros) return;
    final protein = int.tryParse(_proteinController.text);
    final carbs = int.tryParse(_carbsController.text);
    final fat = int.tryParse(_fatController.text);
    if (protein == null ||
        carbs == null ||
        fat == null ||
        protein < 0 ||
        carbs < 0 ||
        fat < 0) {
      _caloriesController.clear();
      return;
    }
    _caloriesController.text = Converters.macrosToCalories(
      protein: protein,
      carbs: carbs,
      fats: fat,
    ).toString();
  }

  String? _validateMacro(String? value) {
    if (value == null || value.isEmpty) return 'Required';
    final grams = int.tryParse(value);
    return grams == null || grams < 0
        ? 'Enter a non-negative whole number'
        : null;
  }

  String? _validateOptionalMacro(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final parsed = int.tryParse(value.trim());
    return parsed == null || parsed < 0
        ? 'Enter a non-negative whole number'
        : null;
  }

  void _toggleDayForGroup(int groupIndex, DayOfWeek day, bool selected) {
    setState(() {
      _data.cyclingGroupsCustomized = true;
      _dayValidationError = null;
      if (selected) {
        for (int i = 0; i < _data.dayGroups.length; i++) {
          if (i != groupIndex) {
            _data.dayGroups[i].selectedDays.remove(day);
          }
        }
        _data.dayGroups[groupIndex].selectedDays.add(day);
      } else {
        _data.dayGroups[groupIndex].selectedDays.remove(day);
      }
    });
    _emitSnapshot();
  }

  void _addDayGroup() {
    if (_data.dayGroups.length >= 7) return;
    final assigned = <DayOfWeek>{
      for (final g in _data.dayGroups) ...g.selectedDays,
    };
    final unassigned = DayOfWeek.values
        .where((d) => !assigned.contains(d))
        .toList();
    final initialDays = unassigned.isNotEmpty
        ? <DayOfWeek>[unassigned.first]
        : <DayOfWeek>[];
    final sourceGroup = _data.dayGroups.isNotEmpty
        ? _data.dayGroups.last
        : null;
    final existingDay =
        widget.existingGoal != null && widget.existingGoal!.days.isNotEmpty
        ? widget.existingGoal!.days.first
        : null;

    setState(() {
      _data.cyclingGroupsCustomized = true;
      _dayValidationError = null;
      final defaultCalories = (widget.defaults?.targetCalories ?? 2000)
          .toString();
      final defaultProtein = (widget.defaults?.targetProtein ?? 150).toString();
      final defaultCarbs = (widget.defaults?.targetCarbs ?? 200).toString();
      final defaultFat = (widget.defaults?.targetFat ?? 65).toString();
      _data.dayGroups.add(
        DayGroupFormState(
          calories:
              sourceGroup?.caloriesController.text ??
              (_caloriesController.text.isNotEmpty
                  ? _caloriesController.text
                  : defaultCalories),
          protein:
              sourceGroup?.proteinController.text ??
              (_proteinController.text.isNotEmpty
                  ? _proteinController.text
                  : defaultProtein),
          carbs:
              sourceGroup?.carbsController.text ??
              (_carbsController.text.isNotEmpty
                  ? _carbsController.text
                  : defaultCarbs),
          fat:
              sourceGroup?.fatController.text ??
              (_fatController.text.isNotEmpty
                  ? _fatController.text
                  : defaultFat),
          water: sourceGroup?.waterController.text ?? _waterController.text,
          days: initialDays,
          preservedFiber:
              sourceGroup?.preservedFiber ??
              existingDay?.targetFiber ??
              widget.existingGoal?.targetFiber,
          preservedSodium:
              sourceGroup?.preservedSodium ??
              existingDay?.targetSodium ??
              widget.existingGoal?.targetSodium,
          preservedPhase: _data.phase,
          calculateCaloriesFromMacros:
              sourceGroup?.calculateCaloriesFromMacros ??
              _data.calculateCaloriesFromMacros,
          onChanged: _onDayGroupChanged,
        ),
      );
    });
    _emitSnapshot();
  }

  void _removeDayGroup(int index) {
    if (_data.dayGroups.length <= 2) return;
    setState(() {
      _data.cyclingGroupsCustomized = true;
      _dayValidationError = null;
      final removed = _data.dayGroups.removeAt(index);
      removed.dispose();
    });
    _emitSnapshot();
  }

  ({int totalCalories, int avgCalories, Set<DayOfWeek> missingDays})
  _computeCyclingSummary() {
    int totalCals = 0;
    final assigned = <DayOfWeek>{};
    for (final g in _data.dayGroups) {
      final cals = int.tryParse(g.caloriesController.text) ?? 0;
      totalCals += cals * g.selectedDays.length;
      assigned.addAll(g.selectedDays);
    }
    final missing = DayOfWeek.values
        .where((d) => !assigned.contains(d))
        .toSet();
    return (
      totalCalories: totalCals,
      avgCalories: (totalCals / 7).round(),
      missingDays: missing,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _caloriesController.dispose();
    _proteinController.dispose();
    _carbsController.dispose();
    _fatController.dispose();
    _waterController.dispose();
    for (final group in _data.dayGroups) {
      group.dispose();
    }
    super.dispose();
  }

  bool submit() {
    if (!_formKey.currentState!.validate()) return false;
    _formKey.currentState!.save();

    final name = _data.name.trim().isEmpty ? 'Daily Target' : _data.name.trim();
    final phase = _data.phase;
    final isActive = widget.existingGoal?.isActive ?? true;

    if (_data.goalType == MacroGoalType.flat) {
      final calories = int.tryParse(_caloriesController.text) ?? _data.calories;
      final protein = int.tryParse(_proteinController.text) ?? _data.protein;
      final carbs = int.tryParse(_carbsController.text) ?? _data.carbs;
      final fat = int.tryParse(_fatController.text) ?? _data.fat;
      final water = _data.water;
      final existingDay =
          widget.existingGoal != null && widget.existingGoal!.days.length == 1
          ? widget.existingGoal!.days.first
          : null;
      final preservedFiber =
          existingDay?.targetFiber ?? widget.existingGoal?.targetFiber;
      final preservedSodium =
          existingDay?.targetSodium ?? widget.existingGoal?.targetSodium;

      final input = WeekMacroGoalInput(
        name: name,
        targetCalories: calories,
        targetProtein: protein,
        targetCarbs: carbs,
        targetFat: fat,
        targetFiber: Nullable(preservedFiber),
        targetSodium: Nullable(preservedSodium),
        targetWaterIntakeMl: Nullable(water),
        goalType: MacroGoalType.flat,
        days: [
          DayMacroGoalInput(
            name: name,
            days: DayOfWeek.values,
            targetCalories: calories,
            targetProtein: protein,
            targetCarbs: carbs,
            targetFat: fat,
            targetFiber: Nullable(preservedFiber),
            targetSodium: Nullable(preservedSodium),
            targetWaterIntakeMl: Nullable(water),
            phase: phase,
            isActive: isActive,
          ),
        ],
        phase: phase,
        isActive: isActive,
      );

      widget.onSubmit(input);
      return true;
    }

    // Calorie cycling validation
    if (_data.dayGroups.length < 2) {
      setState(() {
        _dayValidationError =
            'Calorie cycling requires at least two day groups.';
      });
      return false;
    }
    for (int i = 0; i < _data.dayGroups.length; i++) {
      if (_data.dayGroups[i].selectedDays.isEmpty) {
        setState(() {
          _dayValidationError =
              'Each day group must have at least one day selected.';
        });
        return false;
      }
    }
    final summary = _computeCyclingSummary();
    if (summary.missingDays.isNotEmpty) {
      final missingNames = summary.missingDays
          .map((d) => _dayLabels[d]!)
          .join(', ');
      setState(() {
        _dayValidationError = 'Assign all 7 days (missing: $missingNames).';
      });
      return false;
    }

    final dayInputs = <DayMacroGoalInput>[];
    int totalCalories = 0;
    int totalProtein = 0;
    int totalCarbs = 0;
    int totalFat = 0;
    int totalFiber = 0;
    bool hasFiber = false;
    int totalSodium = 0;
    bool hasSodium = false;
    int totalWater = 0;
    bool hasWater = false;

    for (int i = 0; i < _data.dayGroups.length; i++) {
      final g = _data.dayGroups[i];
      final sortedDays = g.selectedDays.toList()
        ..sort((a, b) => a.value.compareTo(b.value));
      final calories = int.parse(g.caloriesController.text);
      final protein = int.parse(g.proteinController.text);
      final carbs = int.parse(g.carbsController.text);
      final fat = int.parse(g.fatController.text);
      final water = int.tryParse(g.waterController.text.trim());

      final count = sortedDays.length;
      totalCalories += calories * count;
      totalProtein += protein * count;
      totalCarbs += carbs * count;
      totalFat += fat * count;
      if (g.preservedFiber != null) {
        hasFiber = true;
        totalFiber += g.preservedFiber! * count;
      }
      if (g.preservedSodium != null) {
        hasSodium = true;
        totalSodium += g.preservedSodium! * count;
      }
      if (water != null) {
        hasWater = true;
        totalWater += water * count;
      }

      dayInputs.add(
        DayMacroGoalInput(
          name: g.preservedName,
          days: sortedDays,
          targetCalories: calories,
          targetProtein: protein,
          targetCarbs: carbs,
          targetFat: fat,
          targetFiber: Nullable(g.preservedFiber),
          targetSodium: Nullable(g.preservedSodium),
          targetWaterIntakeMl: Nullable(water),
          phase: phase,
          isActive: isActive,
        ),
      );
    }

    final input = WeekMacroGoalInput(
      name: name,
      targetCalories: (totalCalories / 7).round(),
      targetProtein: (totalProtein / 7).round(),
      targetCarbs: (totalCarbs / 7).round(),
      targetFat: (totalFat / 7).round(),
      targetFiber: Nullable(hasFiber ? (totalFiber / 7).round() : null),
      targetSodium: Nullable(hasSodium ? (totalSodium / 7).round() : null),
      targetWaterIntakeMl: Nullable(hasWater ? (totalWater / 7).round() : null),
      goalType: MacroGoalType.calorieCycling,
      days: dayInputs,
      phase: phase,
      isActive: isActive,
    );

    widget.onSubmit(input);
    return true;
  }

  void _submit() {
    submit();
  }

  Widget _buildFlatFormFields(AppSizes sizes, AppColorsExtension colors) {
    return AppFormSection(
      title: 'Daily Targets',
      icon: Icons.track_changes,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextFormField(
            filled: true,
            isLoading: widget.isLoading,
            key: const ValueKey('macro-goal-calories-input'),
            controller: _caloriesController,
            enabled: !_data.calculateCaloriesFromMacros,
            suffixIcon: _data.calculateCaloriesFromMacros
                ? Icon(
                    Icons.calculate_outlined,
                    size: sizes.iconSm,
                    color: colors.disabled,
                  )
                : null,
            keyboardType: TextInputType.number,
            labelText: 'Daily Calories (kcal) *',
            validator: _validateMacro,
            onSaved: (v) {
              if (v != null) {
                _data.calories = int.tryParse(v) ?? 0;
              }
            },
          ),
          SizedBox(height: sizes.spacing),
          AppCheckboxTile(
            key: const ValueKey('macro-goal-calculate-calories-checkbox'),
            value: _data.calculateCaloriesFromMacros,
            title: 'Calculate calories from macros',
            onChanged: (value) {
              setState(() {
                _data.calculateCaloriesFromMacros = value ?? false;
                _updateCalculatedCalories();
              });
              _emitSnapshot();
            },
          ),
          SizedBox(height: sizes.spacing),
          AppResponsiveFields(
            children: [
              AppTextFormField(
                filled: true,
                isLoading: widget.isLoading,
                key: const ValueKey('macro-goal-protein-input'),
                controller: _proteinController,
                keyboardType: TextInputType.number,
                labelText: 'Protein (g) *',
                validator: _validateMacro,
                onSaved: (v) {
                  if (v != null) {
                    _data.protein = int.tryParse(v) ?? 0;
                  }
                },
              ),
              AppTextFormField(
                filled: true,
                isLoading: widget.isLoading,
                key: const ValueKey('macro-goal-carbs-input'),
                controller: _carbsController,
                keyboardType: TextInputType.number,
                labelText: 'Carbs (g) *',
                validator: _validateMacro,
                onSaved: (v) {
                  if (v != null) {
                    _data.carbs = int.tryParse(v) ?? 0;
                  }
                },
              ),
            ],
          ),
          SizedBox(height: sizes.spacing),
          AppResponsiveFields(
            children: [
              AppTextFormField(
                filled: true,
                isLoading: widget.isLoading,
                key: const ValueKey('macro-goal-fat-input'),
                controller: _fatController,
                keyboardType: TextInputType.number,
                labelText: 'Fat (g) *',
                validator: _validateMacro,
                onSaved: (v) {
                  if (v != null) {
                    _data.fat = int.tryParse(v) ?? 0;
                  }
                },
              ),
              AppTextFormField(
                filled: true,
                isLoading: widget.isLoading,
                key: const ValueKey('macro-goal-water-input'),
                controller: _waterController,
                keyboardType: TextInputType.number,
                labelText: 'Water (ml)',
                validator: _validateOptionalMacro,
                onSaved: (v) {
                  _data.water = int.tryParse(v?.trim() ?? '');
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCyclingFormFields(AppSizes sizes, AppColorsExtension colors) {
    final summary = _computeCyclingSummary();
    return AppFormSection(
      title: 'Weekly Schedule',
      icon: Icons.calendar_view_week,
      wrapInCard: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCallout(
            tone: AppCalloutTone.neutral,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Weekly Total: ${summary.totalCalories} kcal',
                  key: const ValueKey('macro-goal-weekly-total-text'),
                  style: TextStyle(
                    fontSize: sizes.fontSize,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'Daily Average: ${summary.avgCalories} kcal / day',
                  key: const ValueKey('macro-goal-daily-avg-text'),
                  style: TextStyle(fontSize: sizes.smallFontSize),
                ),
              ],
            ),
          ),
          if (_dayValidationError != null) ...[
            SizedBox(height: sizes.halfSpacing),
            Text(
              _dayValidationError!,
              key: const ValueKey('macro-goal-days-error'),
              style: TextStyle(
                fontSize: sizes.smallFontSize,
                color: colors.danger,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          SizedBox(height: sizes.spacing),
          for (int i = 0; i < _data.dayGroups.length; i++) ...[
            MacroGoalDayGroupCard(
              index: i,
              group: _data.dayGroups[i],
              canRemove: _data.dayGroups.length > 2,
              dayLabels: _dayLabels,
              onRemove: () => _removeDayGroup(i),
              onToggleDay: (day, selected) =>
                  _toggleDayForGroup(i, day, selected),
              onToggleCalculateCalories: (value) {
                setState(() {
                  _data.cyclingGroupsCustomized = true;
                  _data.dayGroups[i].setCalculateCalories(value);
                });
              },
              validateMacro: _validateMacro,
              validateOptionalMacro: _validateOptionalMacro,
            ),
            SizedBox(height: sizes.spacing),
          ],
          if (_data.dayGroups.length < 7)
            AppOutlinedButton(
              key: const ValueKey('macro-goal-add-day-group-btn'),
              onPressed: _addDayGroup,
              icon: Icons.add,
              label: 'Add Day Group',
              isDense: true,
              uppercase: false,
              fullWidth: true,
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppFormSection(
            title: 'Goal Settings',
            icon: Icons.flag_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppTextFormField(
                  filled: true,
                  isLoading: widget.isLoading,
                  key: const ValueKey('macro-goal-name-input'),
                  controller: _nameController,
                  labelText: 'Goal Name *',
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Required' : null,
                  onSaved: (v) {
                    _data.name = v ?? '';
                  },
                ),
                SizedBox(height: sizes.spacing),
                AppDropdown<WeightGoalPhase>(
                  key: const ValueKey('macro-goal-phase-dropdown'),
                  isLoading: widget.isLoading,
                  value: _data.phase,
                  emptyLabel: 'Phase',
                  labelText: 'Phase',
                  showEmptyValue: false,
                  items: WeightGoalPhase.values,
                  prefixIcon: Icon(
                    WeightGoalPhasePresentation.fromPhase(_data.phase).icon,
                    size: sizes.iconSm,
                  ),
                  labelBuilder: EnumDisplayNames.getWeightGoalPhaseDisplayName,
                  onChanged: (phase) {
                    if (widget.isLoading || phase == null) {
                      return;
                    }
                    setState(() {
                      _data.phase = phase;
                    });
                    _emitSnapshot();
                  },
                  onSaved: (phase) {
                    if (widget.isLoading || phase == null) {
                      return;
                    }
                    _data.phase = phase;
                  },
                  filled: true,
                ),
                SizedBox(height: sizes.spacing),
                const AppDivider(),
                SizedBox(height: sizes.halfSpacing),
                Wrap(
                  key: const ValueKey('macro-goal-type-selector'),
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: sizes.spacing,
                  runSpacing: sizes.halfSpacing,
                  children: [
                    InkWell(
                      key: const ValueKey('macro-goal-type-flat'),
                      onTap: () => _setGoalType(MacroGoalType.flat),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          vertical: sizes.halfPadding,
                        ),
                        child: Text(
                          'Flat Week',
                          style: TextStyle(
                            fontSize: sizes.fontSize,
                            fontWeight: _data.goalType == MacroGoalType.flat
                                ? FontWeight.bold
                                : FontWeight.normal,
                            color: _data.goalType == MacroGoalType.flat
                                ? colors.primary
                                : colors.textSubtle,
                          ),
                        ),
                      ),
                    ),
                    AppIconsSwitch(
                      key: const ValueKey('macro-goal-type-switch'),
                      offIcon: Icons.calendar_view_week,
                      onIcon: Icons.sync,
                      offTooltip: 'Flat Week',
                      onTooltip: 'Calorie Cycling',
                      switchOn: _data.goalType == MacroGoalType.calorieCycling,
                      onChanged: (bool value) {
                        _setGoalType(
                          value
                              ? MacroGoalType.calorieCycling
                              : MacroGoalType.flat,
                        );
                      },
                    ),
                    InkWell(
                      key: const ValueKey('macro-goal-type-cycling'),
                      onTap: () => _setGoalType(MacroGoalType.calorieCycling),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          vertical: sizes.halfPadding,
                        ),
                        child: Text(
                          'Calorie Cycling',
                          style: TextStyle(
                            fontSize: sizes.fontSize,
                            fontWeight:
                                _data.goalType == MacroGoalType.calorieCycling
                                ? FontWeight.bold
                                : FontWeight.normal,
                            color:
                                _data.goalType == MacroGoalType.calorieCycling
                                ? colors.primary
                                : colors.textSubtle,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(height: sizes.spacing),
          if (_data.goalType == MacroGoalType.flat)
            _buildFlatFormFields(sizes, colors)
          else
            _buildCyclingFormFields(sizes, colors),
          if (widget.showSubmitButton) ...[
            SizedBox(height: sizes.inputSpacing),
            AppElevatedButton(
              key: const ValueKey('macro-goal-submit-button'),
              isLoading: widget.isLoading,
              fullWidth: true,
              onPressed: _submit,
              label:
                  widget.submitLabel ??
                  (widget.existingGoal != null ? 'Update' : 'Create'),
              icon: widget.submitIcon ?? Icons.add,
            ),
          ],
        ],
      ),
    );
  }
}

final class _FormData {
  MacroGoalType goalType;
  WeightGoalPhase phase;
  String name;
  int calories;
  int protein;
  int carbs;
  int fat;
  int? water;
  bool calculateCaloriesFromMacros;
  bool cyclingGroupsCustomized = false;
  final List<DayGroupFormState> dayGroups;

  _FormData({
    required this.goalType,
    required this.phase,
    required this.name,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    this.water,
    this.calculateCaloriesFromMacros = true,
    List<DayGroupFormState>? dayGroups,
  }) : dayGroups = dayGroups ?? [];
}
