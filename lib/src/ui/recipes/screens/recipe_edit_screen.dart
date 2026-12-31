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

import '../../../data/repositories/recipes/dtos/recipe_dto.dart';
import '../../../data/repositories/recipes/inputs/recipe_input.dart';
import '../../../data/utils/enums.dart';
import '../../common/common.dart';
import '../../core/design_system/design_system.dart';
import '../view_models/recipe_cubit.dart';
import '../view_models/states/recipe_state.dart';
import '../widgets/recipe_draft_codec.dart';
import '../widgets/recipe_form_widget.dart';
import 'recipe_details_screen.dart';

class RecipeEditScreen extends StatefulWidget {
  final int? recipeId;
  final String? draftScope;

  const RecipeEditScreen._({
    super.key,
    required this.recipeId,
    required this.draftScope,
  });

  const RecipeEditScreen.create({Key? key, String? draftScope})
    : this._(key: key, recipeId: null, draftScope: draftScope);

  const RecipeEditScreen.edit({Key? key, required int recipeId})
    : this._(key: key, recipeId: recipeId, draftScope: null);

  bool get isNew => recipeId == null;

  @override
  State<RecipeEditScreen> createState() => _RecipeEditScreenState();
}

class _RecipeEditScreenState extends State<RecipeEditScreen> {
  final _formKey = GlobalKey<RecipeFormWidgetState>();
  late final String _scope;
  late RecipeDraftSnapshot _baseSnapshot;
  late String _baseFingerprint;
  late RecipeDraftSnapshot _currentSnapshot;
  int _formVersion = 0;
  bool _isDirty = false;
  bool _isSubmitting = false;
  bool _isHydratingFoods = false;
  String? _errorMessage;
  Completer<bool>? _saveCompleter;
  RecipeDto? _pendingCreatedRecipe;
  bool _pendingEditPop = false;
  RecipeDto? _loadedRecipe;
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
        kind: 'recipe',
        requestedScope: widget.draftScope,
      );
      _baseSnapshot = RecipeDraftSnapshot.empty();
      _currentSnapshot = _baseSnapshot;
      _baseFingerprint = _baseSnapshot.baseFingerprint();
    } else {
      _scope = 'recipe:edit:${widget.recipeId}';
      _isLoadingEntity = true;
      _baseSnapshot = RecipeDraftSnapshot.empty();
      _currentSnapshot = _baseSnapshot;
      _baseFingerprint = _baseSnapshot.baseFingerprint();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(_loadEntity());
      });
    }
  }

  Future<void> _loadEntity() async {
    final cubit = context.read<RecipeCubit>();
    try {
      await cubit.getRecipe(widget.recipeId!);
    } finally {
      if (mounted) {
        final latest = cubit.state.selectedRecipe;
        setState(() {
          _isLoadingEntity = false;
          if (latest != null && latest.id == widget.recipeId) {
            _syncLoadedRecipe(latest);
          }
        });
      }
    }
  }

  void _syncLoadedRecipe(RecipeDto recipe) {
    if (_loadedRecipe == recipe) return;
    _loadedRecipe = recipe;
    _baseSnapshot = RecipeDraftSnapshot.fromRecipe(recipe);
    _baseFingerprint = _baseSnapshot.baseFingerprint();
    if (!_isDirty) {
      _currentSnapshot = _baseSnapshot;
    }
  }

  void _onSnapshotChanged(RecipeDraftSnapshot snapshot) {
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
    final restored = RecipeDraftSnapshot.fromJson(formJson);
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

  Future<void> _handleFormSubmit(RecipeInput input) async {
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final cubit = context.read<RecipeCubit>();
    if (widget.isNew) {
      final bool success;
      try {
        success = await cubit.createRecipe(input, CreatedBy.user, _scope);
      } catch (_) {
        if (mounted) {
          setState(() {
            _isSubmitting = false;
            _errorMessage = 'Failed to save recipe';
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
        _pendingCreatedRecipe = cubit.state.selectedRecipe;
        setState(() => _isSubmitting = false);
        _completeSave(true);
        return;
      }
      setState(() {
        _isSubmitting = false;
        _errorMessage =
            cubit.state.error?.description ?? 'Failed to save recipe';
      });
      _completeSave(false);
      return;
    }

    final currentRecipe = _loadedRecipe ?? cubit.state.selectedRecipe;
    if (currentRecipe == null || currentRecipe.id != widget.recipeId) {
      setState(() {
        _isSubmitting = false;
        _errorMessage = 'Recipe not found';
      });
      _completeSave(false);
      return;
    }

    final bool success;
    try {
      success = await cubit.updateRecipe(
        currentRecipe.id,
        input,
        draftScope: _scope,
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _errorMessage = 'Failed to update recipe';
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
      _errorMessage =
          cubit.state.error?.description ?? 'Failed to update recipe';
    });
    _completeSave(false);
  }

  void _onDraftCleared() {
    if (!mounted) return;
    final created = _pendingCreatedRecipe;
    if (created != null) {
      _pendingCreatedRecipe = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final router = GoRouter.maybeOf(context);
        if (router != null) {
          router.pushReplacement(RecipeDetailsScreen.location(created.id));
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
    return BlocConsumer<RecipeCubit, RecipeState>(
      buildWhen: (previous, current) =>
          previous.isLoading != current.isLoading ||
          previous.error?.description != current.error?.description ||
          (!widget.isNew && previous.selectedRecipe != current.selectedRecipe),
      listener: (context, state) {
        if (!widget.isNew &&
            !_isLoadingEntity &&
            state.selectedRecipe?.id == widget.recipeId &&
            state.selectedRecipe != _loadedRecipe) {
          setState(() {
            _syncLoadedRecipe(state.selectedRecipe!);
          });
        }
      },
      builder: (context, state) {
        if (!widget.isNew && _loadedRecipe == null) {
          if (_isLoadingEntity || state.isLoading) {
            return AppScaffold(
              title: 'Edit Recipe',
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
            entityName: 'Recipe',
            title: 'Recipe Not Found',
            errorDescription: state.error?.description,
          );
        }

        final recipe = _loadedRecipe;
        if (!widget.isNew &&
            recipe != null &&
            recipe.createdBy == CreatedBy.system) {
          return const AppEntityErrorScreen(
            entityName: 'Recipe',
            title: 'Cannot Edit Recipe',
            errorDescription: 'Built-in recipes cannot be edited. Duplicate it to create an editable copy.',
          );
        }

        final isBusy = _isSubmitting || _isHydratingFoods || state.isLoading;

        return DraftFormScaffold(
          title: widget.isNew ? 'Create Recipe' : 'Edit Recipe',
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
          child: RecipeFormWidget(
            key: _formKey,
            initialRecipe: widget.isNew ? null : _loadedRecipe,
            isLoading: isBusy,
            showSubmitButton: false,
            onSnapshotChanged: _onSnapshotChanged,
            onLoadingChanged: (loading) {
              if (mounted && _isHydratingFoods != loading) {
                setState(() => _isHydratingFoods = loading);
              }
            },
            onSubmit: _handleFormSubmit,
          ),
        );
      },
    );
  }
}
