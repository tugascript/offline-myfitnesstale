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

import '../../../data/repositories/foods/dtos/food_dto.dart';
import '../../../data/repositories/foods/inputs/food_input.dart';
import '../../../data/repositories/foods/inputs/food_portion_input.dart';
import '../../../data/utils/display_names.dart';
import '../../../data/utils/enums.dart';
import '../../../data/utils/json_data.dart';
import '../../../utils/nullable.dart';
import '../../core/design_system/design_system.dart';
import '../utils/micronutrient_fields.dart';
import './food_draft_codec.dart';
import './food_portions_input.dart';

class FoodFormWidget extends StatefulWidget {
  final FoodDto? initialFood;
  final bool isLoading;
  final bool showSubmitButton;
  final ValueChanged<FoodDraftSnapshot>? onSnapshotChanged;
  final ValueChanged<FoodInput> onSubmit;

  const FoodFormWidget({
    super.key,
    this.initialFood,
    this.isLoading = false,
    this.showSubmitButton = true,
    this.onSnapshotChanged,
    required this.onSubmit,
  });

  @override
  State<FoodFormWidget> createState() => FoodFormWidgetState();
}

class FoodFormWidgetState extends State<FoodFormWidget> {
  final _formKey = GlobalKey<FormState>();
  final _portionsKey = GlobalKey<FoodPortionsInputState>();
  final _nameController = TextEditingController();
  final _brandController = TextEditingController();
  final _servingSizeController = TextEditingController();
  final _caloriesController = TextEditingController();
  final _proteinController = TextEditingController();
  final _carbsController = TextEditingController();
  final _fatController = TextEditingController();
  final _fiberController = TextEditingController();
  final _sodiumController = TextEditingController();

  late final _FormData _data;
  late List<FoodPortionInput> _portions;
  late List<FoodPortionDraftSnapshot> _portionDraftRows;
  final Map<String, TextEditingController> _microControllers = {};
  final _microsController = ExpansibleController();
  String? _microsError;
  int _lastPopulatedMicrosCount = 0;
  bool _suppressSnapshot = false;

  @override
  void initState() {
    super.initState();
    final f = widget.initialFood;
    _data = _FormData(
      name: f?.name ?? '',
      brand: f?.brand ?? '',
      category: f?.category ?? FoodCategory.other,
      servingSizeBaseGrams: f?.servingSizeBaseGrams.toString() ?? '100',
      caloriesBase: f?.caloriesBase.toString() ?? '0',
      proteinBase: f?.proteinBase.toString() ?? '0',
      carbsBase: f?.carbsBase.toString() ?? '0',
      fatBase: f?.fatBase.toString() ?? '0',
      fiberBase: f?.fiberBase?.toString() ?? '',
      sodiumBase: f?.sodiumBase?.toString() ?? '',
      isFavorite: f?.isFavorite ?? false,
    );
    _nameController.text = _data.name;
    _brandController.text = _data.brand;
    _servingSizeController.text = _data.servingSizeBaseGrams;
    _caloriesController.text = _data.caloriesBase;
    _proteinController.text = _data.proteinBase;
    _carbsController.text = _data.carbsBase;
    _fatController.text = _data.fatBase;
    _fiberController.text = _data.fiberBase;
    _sodiumController.text = _data.sodiumBase;

    final micros = f?.micros;
    for (final spec in micronutrientFieldSpecs) {
      final initialValue = micros != null ? spec.getValue(micros) : null;
      final text = initialValue?.toString() ?? '';
      if (text.trim().isNotEmpty) {
        _lastPopulatedMicrosCount++;
      }
      _microControllers[spec.key] = TextEditingController(text: text);
    }

    _portions = [
      if (f != null)
        for (final p in f.portions)
          FoodPortionInput(
            portionName: p.portionName,
            gramWeight: p.gramWeight,
          ),
    ];
    _portionDraftRows = [
      if (f != null)
        for (final p in f.portions)
          FoodPortionDraftSnapshot(
            name: p.portionName,
            grams: p.gramWeight.toString(),
          ),
    ];
  }

  FoodDraftSnapshot buildSnapshot() => FoodDraftSnapshot(
    name: _nameController.text,
    brand: _brandController.text,
    category: _data.category,
    servingSizeBaseGrams: _servingSizeController.text,
    caloriesBase: _caloriesController.text,
    proteinBase: _proteinController.text,
    carbsBase: _carbsController.text,
    fatBase: _fatController.text,
    fiberBase: _fiberController.text,
    sodiumBase: _sodiumController.text,
    micros: {
      for (final spec in micronutrientFieldSpecs)
        spec.key: _microControllers[spec.key]?.text ?? '',
    },
    portions: List<FoodPortionDraftSnapshot>.from(_portionDraftRows),
    isFavorite: _data.isFavorite,
  );

  void _emitSnapshot() {
    if (_suppressSnapshot) return;
    widget.onSnapshotChanged?.call(buildSnapshot());
  }

  void applySnapshot(FoodDraftSnapshot snapshot) {
    _suppressSnapshot = true;
    try {
      setState(() {
        _data.name = snapshot.name;
        _data.brand = snapshot.brand;
        _data.category = snapshot.category;
        _data.servingSizeBaseGrams = snapshot.servingSizeBaseGrams;
        _data.caloriesBase = snapshot.caloriesBase;
        _data.proteinBase = snapshot.proteinBase;
        _data.carbsBase = snapshot.carbsBase;
        _data.fatBase = snapshot.fatBase;
        _data.fiberBase = snapshot.fiberBase;
        _data.sodiumBase = snapshot.sodiumBase;
        _data.isFavorite = snapshot.isFavorite;
        _nameController.text = snapshot.name;
        _brandController.text = snapshot.brand;
        _servingSizeController.text = snapshot.servingSizeBaseGrams;
        _caloriesController.text = snapshot.caloriesBase;
        _proteinController.text = snapshot.proteinBase;
        _carbsController.text = snapshot.carbsBase;
        _fatController.text = snapshot.fatBase;
        _fiberController.text = snapshot.fiberBase;
        _sodiumController.text = snapshot.sodiumBase;
        for (final spec in micronutrientFieldSpecs) {
          _microControllers[spec.key]?.text = snapshot.micros[spec.key] ?? '';
        }
        _lastPopulatedMicrosCount = _populatedMicrosCount;
        _portionDraftRows = List<FoodPortionDraftSnapshot>.from(
          snapshot.portions,
        );
        _portions = [
          for (final p in snapshot.portions)
            if (p.name.trim().isNotEmpty &&
                (int.tryParse(p.grams.trim()) ?? 0) > 0)
              FoodPortionInput(
                portionName: p.name.trim(),
                gramWeight: int.parse(p.grams.trim()),
              ),
        ];
      });
      _portionsKey.currentState?.applyPortions(snapshot.portions);
    } finally {
      _suppressSnapshot = false;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _brandController.dispose();
    _servingSizeController.dispose();
    _caloriesController.dispose();
    _proteinController.dispose();
    _carbsController.dispose();
    _fatController.dispose();
    _fiberController.dispose();
    _sodiumController.dispose();
    _microsController.dispose();
    for (final controller in _microControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  int get _populatedMicrosCount {
    var count = 0;
    for (final spec in micronutrientFieldSpecs) {
      final raw = _microControllers[spec.key]?.text.trim() ?? '';
      if (raw.isNotEmpty) {
        count++;
      }
    }
    return count;
  }

  bool _hasInvalidMicros() {
    for (final spec in micronutrientFieldSpecs) {
      final raw = _microControllers[spec.key]?.text.trim() ?? '';
      if (raw.isEmpty) continue;
      final parsed = int.tryParse(raw);
      if (parsed == null || parsed < 0) {
        return true;
      }
    }
    return false;
  }

  Micronutrients? _buildMicronutrients() {
    final map = <String, Object?>{};
    for (final spec in micronutrientFieldSpecs) {
      final raw = _microControllers[spec.key]?.text.trim() ?? '';
      if (raw.isEmpty) continue;
      final parsed = int.tryParse(raw);
      if (parsed != null) {
        map[spec.key] = parsed;
      }
    }
    if (map.isEmpty) {
      return null;
    }
    return Micronutrients.fromMap(map);
  }

  bool submit() {
    if (!_formKey.currentState!.validate()) {
      if (_hasInvalidMicros()) {
        if (!_microsController.isExpanded) {
          _microsController.expand();
        }
        setState(() {
          _microsError = 'Check invalid micronutrient values';
        });
      } else if (_microsError != null) {
        setState(() {
          _microsError = null;
        });
      }
      return false;
    }

    if (_microsError != null) {
      setState(() {
        _microsError = null;
      });
    }

    widget.onSubmit(
      FoodInput(
        name: _data.name.trim(),
        brand: Nullable(_data.brand.trim().isEmpty ? null : _data.brand.trim()),
        category: _data.category,
        servingSizeBaseGrams: int.tryParse(_data.servingSizeBaseGrams) ?? 100,
        caloriesBase: int.tryParse(_data.caloriesBase) ?? 0,
        proteinBase: int.tryParse(_data.proteinBase) ?? 0,
        carbsBase: int.tryParse(_data.carbsBase) ?? 0,
        fatBase: int.tryParse(_data.fatBase) ?? 0,
        fiberBase: Nullable(int.tryParse(_data.fiberBase)),
        portions: _portions,
        sodiumBase: Nullable(int.tryParse(_data.sodiumBase)),
        barcode: Nullable(widget.initialFood?.barcode),
        micros: Nullable(_buildMicronutrients()),
        isFavorite: _data.isFavorite,
      ),
    );
    return true;
  }

  void _submit() {
    submit();
  }

  Widget _buildNutritionField({
    required Key key,
    required TextEditingController controller,
    required String labelText,
    required ValueChanged<String> onChanged,
    required FormFieldSetter<String> onSaved,
    FormFieldValidator<String>? validator,
  }) {
    return AppTextFormField(
      key: key,
      filled: true,
      maxLines: 1,
      isLoading: widget.isLoading,
      controller: controller,
      keyboardType: TextInputType.number,
      labelText: labelText,
      onChanged: (value) {
        onChanged(value);
        _emitSnapshot();
      },
      onSaved: onSaved,
      validator: validator,
    );
  }

  static String? _validateRequired(String? value) =>
      value == null || value.isEmpty ? 'Required' : null;

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final populatedMicrosCount = _populatedMicrosCount;
    _lastPopulatedMicrosCount = populatedMicrosCount;

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppFormSection(
            title: 'Basics',
            icon: Icons.restaurant,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppTextFormField(
                  key: const ValueKey('food-form-name-input'),
                  filled: true,
                  maxLines: 1,
                  isLoading: widget.isLoading,
                  controller: _nameController,
                  labelText: 'Name',
                  hintText: 'Enter food name',
                  onChanged: (value) {
                    _data.name = value;
                    _emitSnapshot();
                  },
                  onSaved: (value) {
                    if (value != null) {
                      _data.name = value;
                    }
                  },
                  validator: (val) => val == null || val.trim().isEmpty
                      ? 'Please enter a name'
                      : null,
                ),
                SizedBox(height: sizes.spacing),
                AppTextFormField(
                  key: const ValueKey('food-form-brand-input'),
                  filled: true,
                  maxLines: 1,
                  isLoading: widget.isLoading,
                  controller: _brandController,
                  labelText: 'Brand',
                  hintText: 'Enter brand (optional)',
                  onChanged: (value) {
                    _data.brand = value;
                    _emitSnapshot();
                  },
                  onSaved: (value) {
                    if (value != null) {
                      _data.brand = value;
                    }
                  },
                ),
                SizedBox(height: sizes.spacing),
                AppDropdown<FoodCategory>(
                  key: const ValueKey('food-form-category-dropdown'),
                  isLoading: widget.isLoading,
                  value: _data.category,
                  filled: true,
                  emptyLabel: 'Category',
                  showEmptyValue: false,
                  items: FoodCategory.values,
                  labelBuilder: EnumDisplayNames.getFoodCategoryDisplayName,
                  onChanged: (value) {
                    if (value != null) {
                      setState(() {
                        _data.category = value;
                      });
                      _emitSnapshot();
                    }
                  },
                  onSaved: (value) {
                    if (value != null) {
                      setState(() {
                        _data.category = value;
                      });
                    }
                  },
                ),
                SizedBox(height: sizes.spacing),
                AppTextFormField(
                  key: const ValueKey('food-form-serving-size-input'),
                  filled: true,
                  maxLines: 1,
                  isLoading: widget.isLoading,
                  controller: _servingSizeController,
                  keyboardType: TextInputType.number,
                  labelText: 'Serving Size (grams)',
                  hintText: 'Enter serving size',
                  onChanged: (value) {
                    _data.servingSizeBaseGrams = value;
                    _emitSnapshot();
                  },
                  onSaved: (value) {
                    if (value != null) {
                      _data.servingSizeBaseGrams = value;
                    }
                  },
                  validator: (val) {
                    if (val == null || val.isEmpty) return 'Required';
                    final n = int.tryParse(val);
                    if (n == null || n <= 0) return 'Must be positive';
                    return null;
                  },
                ),
              ],
            ),
          ),
          SizedBox(height: sizes.spacing),
          AppFormSection(
            title: 'Nutrition per Serving',
            icon: Icons.pie_chart_outline,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppResponsiveFields(
                  children: [
                    _buildNutritionField(
                      key: const ValueKey('food-form-calories-input'),
                      controller: _caloriesController,
                      labelText: 'Calories (kcal)',
                      onChanged: (value) => _data.caloriesBase = value,
                      onSaved: (value) {
                        if (value != null) _data.caloriesBase = value;
                      },
                      validator: _validateRequired,
                    ),
                    _buildNutritionField(
                      key: const ValueKey('food-form-protein-input'),
                      controller: _proteinController,
                      labelText: 'Protein (g)',
                      onChanged: (value) => _data.proteinBase = value,
                      onSaved: (value) {
                        if (value != null) _data.proteinBase = value;
                      },
                      validator: _validateRequired,
                    ),
                  ],
                ),
                SizedBox(height: sizes.spacing),
                AppResponsiveFields(
                  children: [
                    _buildNutritionField(
                      key: const ValueKey('food-form-carbs-input'),
                      controller: _carbsController,
                      labelText: 'Carbs (g)',
                      onChanged: (value) => _data.carbsBase = value,
                      onSaved: (value) {
                        if (value != null) _data.carbsBase = value;
                      },
                      validator: _validateRequired,
                    ),
                    _buildNutritionField(
                      key: const ValueKey('food-form-fat-input'),
                      controller: _fatController,
                      labelText: 'Fat (g)',
                      onChanged: (value) => _data.fatBase = value,
                      onSaved: (value) {
                        if (value != null) _data.fatBase = value;
                      },
                      validator: _validateRequired,
                    ),
                  ],
                ),
                SizedBox(height: sizes.spacing),
                AppResponsiveFields(
                  children: [
                    _buildNutritionField(
                      key: const ValueKey('food-form-fiber-input'),
                      controller: _fiberController,
                      labelText: 'Fiber (g)',
                      onChanged: (value) => _data.fiberBase = value,
                      onSaved: (value) {
                        if (value != null) _data.fiberBase = value;
                      },
                    ),
                    _buildNutritionField(
                      key: const ValueKey('food-form-sodium-input'),
                      controller: _sodiumController,
                      labelText: 'Sodium (mg)',
                      onChanged: (value) => _data.sodiumBase = value,
                      onSaved: (value) {
                        if (value != null) _data.sodiumBase = value;
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(height: sizes.spacing),
          AppFormSection(
            title: 'Micronutrients',
            icon: Icons.science_outlined,
            wrapInCard: false,
            trailing: populatedMicrosCount > 0
                ? AppBadge(
                    label: '$populatedMicrosCount added',
                    color: colors.textSubtle,
                    isCompact: true,
                  )
                : null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppCard(
                  elevation: 0,
                  padding: EdgeInsets.zero,
                  child: AppExpandingSection(
                    key: const ValueKey('food-form-micros-section'),
                    controller: _microsController,
                    icon: Icons.science_outlined,
                    title: 'Micronutrients',
                    subtitle: populatedMicrosCount > 0
                        ? '$populatedMicrosCount added (optional)'
                        : 'Optional vitamins & minerals',
                    contentPadding: EdgeInsets.all(sizes.halfPadding),
                    dense: true,
                    children: [
                      for (
                        var i = 0;
                        i < micronutrientFieldSpecs.length;
                        i += 2
                      ) ...[
                        if (i > 0) SizedBox(height: sizes.inputSpacing),
                        AppResponsiveFields(
                          children: [
                            for (final spec in micronutrientFieldSpecs.sublist(
                              i,
                              (i + 2).clamp(0, micronutrientFieldSpecs.length),
                            ))
                              AppTextFormField(
                                key: ValueKey('food-form-micro-${spec.key}'),
                                filled: true,
                                maxLines: 1,
                                isLoading: widget.isLoading,
                                controller: _microControllers[spec.key],
                                keyboardType: TextInputType.number,
                                labelText: spec.inputLabel,
                                onChanged: (_) {
                                  final nextCount = _populatedMicrosCount;
                                  final clearError =
                                      _microsError != null &&
                                      !_hasInvalidMicros();
                                  if (nextCount != _lastPopulatedMicrosCount ||
                                      clearError) {
                                    setState(() {
                                      _lastPopulatedMicrosCount = nextCount;
                                      if (clearError) {
                                        _microsError = null;
                                      }
                                    });
                                  }
                                  _emitSnapshot();
                                },
                                validator: (val) {
                                  if (val == null || val.trim().isEmpty) {
                                    return null;
                                  }
                                  final parsed = int.tryParse(val.trim());
                                  if (parsed == null || parsed < 0) {
                                    return 'Must be 0 or more';
                                  }
                                  return null;
                                },
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                if (_microsError != null)
                  Padding(
                    key: const ValueKey('food-form-micros-error'),
                    padding: EdgeInsets.only(top: sizes.thirdPadding),
                    child: Text(
                      _microsError!,
                      style: TextStyle(
                        fontSize: sizes.smallFontSize,
                        color: colors.danger,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(height: sizes.spacing),
          AppFormSection(
            title: 'Portions',
            icon: Icons.scale_outlined,
            child: FoodPortionsInput(
              key: _portionsKey,
              initialPortions: widget.initialFood?.portions ?? const [],
              defaultServingGrams: _data.servingSizeBaseGrams,
              isLoading: widget.isLoading,
              onChanged: (portions) {
                _portions = portions;
              },
              onDraftRowsChanged: (rows) {
                _portionDraftRows = rows;
                _emitSnapshot();
              },
            ),
          ),
          if (widget.showSubmitButton) ...[
            SizedBox(height: sizes.spacing),
            AppElevatedButton(
              key: const ValueKey('food-form-save-btn'),
              isLoading: widget.isLoading,
              onPressed: _submit,
              label: widget.initialFood != null ? 'Update Food' : 'Create Food',
              icon: Icons.save,
            ),
          ],
        ],
      ),
    );
  }
}

final class _FormData {
  String name;
  String brand;
  FoodCategory category;
  String servingSizeBaseGrams;
  String caloriesBase;
  String proteinBase;
  String carbsBase;
  String fatBase;
  String fiberBase;
  String sodiumBase;
  bool isFavorite;

  _FormData({
    required this.name,
    required this.brand,
    required this.category,
    required this.servingSizeBaseGrams,
    required this.caloriesBase,
    required this.proteinBase,
    required this.carbsBase,
    required this.fatBase,
    required this.fiberBase,
    required this.sodiumBase,
    required this.isFavorite,
  });
}
