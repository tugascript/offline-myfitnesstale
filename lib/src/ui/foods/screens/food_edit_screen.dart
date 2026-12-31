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

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/foods/dtos/food_dto.dart';
import '../../../data/repositories/foods/inputs/food_input.dart';
import '../../../data/utils/enums.dart';
import '../../common/common.dart';
import '../../core/design_system/design_system.dart';
import '../view_models/food_cubit.dart';
import '../view_models/states/food_state.dart';
import '../widgets/food_draft_codec.dart';
import '../widgets/food_form_widget.dart';
import 'food_details_screen.dart';

class FoodEditScreen extends StatefulWidget {
  final int? foodId;
  final String? draftScope;

  const FoodEditScreen._({
    super.key,
    required this.foodId,
    required this.draftScope,
  });

  const FoodEditScreen.create({Key? key, String? draftScope})
    : this._(key: key, foodId: null, draftScope: draftScope);

  const FoodEditScreen.edit({Key? key, required int foodId})
    : this._(key: key, foodId: foodId, draftScope: null);

  bool get isNew => foodId == null;

  @override
  State<FoodEditScreen> createState() => _FoodEditScreenState();
}

class _FoodEditScreenState extends State<FoodEditScreen> {
  final _formKey = GlobalKey<FoodFormWidgetState>();
  late final String _scope;
  late FoodDraftSnapshot _baseSnapshot;
  late String _baseFingerprint;
  late FoodDraftSnapshot _currentSnapshot;
  int _formVersion = 0;
  bool _isDirty = false;
  bool _isSubmitting = false;
  String? _errorMessage;
  Completer<bool>? _saveCompleter;
  FoodDto? _pendingCreatedFood;
  bool _pendingEditPop = false;
  FoodDto? _loadedFood;
  bool _isLoadingEntity = false;

  void _completeSave(bool value) {
    final completer = _saveCompleter;
    _saveCompleter = null;
    if (completer != null && !completer.isCompleted) {
      completer.complete(value);
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.isNew) {
      _scope = resolveNewDraftScope(
        kind: 'food',
        requestedScope: widget.draftScope,
      );
      _baseSnapshot = FoodDraftSnapshot.empty();
      _currentSnapshot = _baseSnapshot;
      _baseFingerprint = _baseSnapshot.baseFingerprint();
    } else {
      _scope = 'food:edit:${widget.foodId}';
      _isLoadingEntity = true;
      _baseSnapshot = FoodDraftSnapshot.empty();
      _currentSnapshot = _baseSnapshot;
      _baseFingerprint = _baseSnapshot.baseFingerprint();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(_loadEntity());
      });
    }
  }

  Future<void> _loadEntity() async {
    final cubit = context.read<FoodCubit>();
    try {
      await cubit.getFood(widget.foodId!);
    } finally {
      if (mounted) {
        final latest = cubit.state.selectedFood;
        setState(() {
          _isLoadingEntity = false;
          if (latest != null && latest.id == widget.foodId) {
            _syncLoadedFood(latest);
          }
        });
      }
    }
  }

  void _syncLoadedFood(FoodDto food) {
    if (_loadedFood == food) return;
    _loadedFood = food;
    _baseSnapshot = FoodDraftSnapshot.fromFood(food);
    _baseFingerprint = _baseSnapshot.baseFingerprint();
    if (!_isDirty) {
      _currentSnapshot = _baseSnapshot;
    }
  }

  void _onSnapshotChanged(FoodDraftSnapshot snapshot) {
    if (!mounted || snapshot == _currentSnapshot) return;
    setState(() {
      _currentSnapshot = snapshot;
      _formVersion++;
      _isDirty = snapshot != _baseSnapshot;
      if (_errorMessage != null) {
        _errorMessage = null;
      }
    });
  }

  bool _onRestoreDraft(Map<String, dynamic> formJson) {
    final restored = FoodDraftSnapshot.fromJson(formJson);
    if (restored == null) return false;
    setState(() {
      _currentSnapshot = restored;
      _formVersion++;
      _isDirty = restored != _baseSnapshot;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _formKey.currentState?.applySnapshot(restored);
    });
    return true;
  }

  Future<bool> _triggerSave() async {
    final formState = _formKey.currentState;
    if (formState == null) return false;

    final completer = Completer<bool>();
    _saveCompleter = completer;
    final didValidateAndSubmit = formState.submit();
    if (!didValidateAndSubmit) {
      _saveCompleter = null;
      return false;
    }
    return completer.future;
  }

  Future<void> _handleFormSubmit(FoodInput input) async {
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final cubit = context.read<FoodCubit>();
    if (widget.isNew) {
      final bool success;
      try {
        success = await cubit.createFood(input, CreatedBy.user, _scope);
      } catch (_) {
        if (mounted) {
          setState(() {
            _isSubmitting = false;
            _errorMessage = 'Failed to save food';
          });
        }
        _completeSave(false);
        return;
      }
      if (!mounted) {
        _completeSave(false);
        return;
      }
      if (success) {
        _pendingCreatedFood = cubit.state.selectedFood;
        setState(() => _isSubmitting = false);
        _completeSave(true);
        return;
      }
      setState(() {
        _isSubmitting = false;
        _errorMessage = cubit.state.error?.description ?? 'Failed to save food';
      });
      _completeSave(false);
      return;
    }

    final currentFood = _loadedFood ?? cubit.state.selectedFood;
    if (currentFood == null || currentFood.id != widget.foodId) {
      setState(() {
        _isSubmitting = false;
        _errorMessage = 'Food not found';
      });
      _completeSave(false);
      return;
    }

    final bool success;
    try {
      success = await cubit.updateFood(
        currentFood.id,
        input,
        draftScope: _scope,
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _errorMessage = 'Failed to update food';
        });
      }
      _completeSave(false);
      return;
    }
    if (!mounted) {
      _completeSave(false);
      return;
    }
    if (success) {
      _pendingEditPop = true;
      setState(() => _isSubmitting = false);
      _completeSave(true);
      return;
    }
    setState(() {
      _isSubmitting = false;
      _errorMessage = cubit.state.error?.description ?? 'Failed to update food';
    });
    _completeSave(false);
  }

  void _onDraftCleared() {
    if (!mounted) return;
    final created = _pendingCreatedFood;
    if (created != null) {
      _pendingCreatedFood = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final router = GoRouter.maybeOf(context);
        if (router != null) {
          router.pushReplacement(FoodDetailsScreen.location(created.id));
        } else {
          Navigator.of(context).pop(created);
        }
      });
      return;
    }
    if (_pendingEditPop) {
      _pendingEditPop = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).pop(true);
      });
      return;
    }
    setState(() {
      _isDirty = false;
      _currentSnapshot = _baseSnapshot;
    });
  }

  @override
  void dispose() {
    _completeSave(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<FoodCubit, FoodState>(
      buildWhen: (previous, current) =>
          previous.isLoading != current.isLoading ||
          previous.error?.description != current.error?.description ||
          (!widget.isNew && previous.selectedFood != current.selectedFood),
      listener: (context, state) {
        if (!widget.isNew &&
            !_isLoadingEntity &&
            state.selectedFood?.id == widget.foodId &&
            state.selectedFood != _loadedFood) {
          setState(() {
            _syncLoadedFood(state.selectedFood!);
          });
        }
      },
      builder: (context, state) {
        if (!widget.isNew && _loadedFood == null) {
          if (_isLoadingEntity || state.isLoading) {
            return AppScaffold(
              title: 'Edit Food',
              showBackButton: true,
              homeEnabled: false,
              scrollable: true,
              body: Padding(
                padding: EdgeInsets.all(context.appSizes.viewPadding),
                child: AppSkeleton.detailPlaceholder(),
              ),
            );
          }
          return AppEntityErrorScreen(
            entityName: 'Food',
            title: 'Food Not Found',
            errorDescription: state.error?.description,
          );
        }

        final food = _loadedFood;
        if (!widget.isNew &&
            food != null &&
            food.createdBy == CreatedBy.system) {
          return const AppEntityErrorScreen(
            entityName: 'Food',
            title: 'Cannot Edit Food',
            errorDescription: 'Built-in foods cannot be edited. Duplicate it to create an editable copy.',
          );
        }

        final isBusy = _isSubmitting || state.isLoading;

        return DraftFormScaffold(
          title: widget.isNew ? 'Create Food' : 'Edit Food',
          scope: _scope,
          isNew: widget.isNew,
          baseFingerprint: _baseFingerprint,
          formVersion: _formVersion,
          isBusy: isBusy,
          isDirty: _isDirty,
          errorMessage: _errorMessage,
          encodeDraft: () =>
              _currentSnapshot.encodeDraftEnvelope(base: _baseFingerprint),
          onRestoreDraft: _onRestoreDraft,
          onSave: _triggerSave,
          onDraftCleared: _onDraftCleared,
          consumesDraftInSave: true,
          child: FoodFormWidget(
            key: _formKey,
            initialFood: widget.isNew ? null : _loadedFood,
            isLoading: isBusy,
            showSubmitButton: false,
            onSnapshotChanged: _onSnapshotChanged,
            onSubmit: _handleFormSubmit,
          ),
        );
      },
    );
  }
}
