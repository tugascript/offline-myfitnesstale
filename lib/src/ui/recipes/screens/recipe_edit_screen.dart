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
  String? _errorMessage;
  Completer<bool>? _saveCompleter;
  RecipeDto? _pendingCreatedRecipe;
  bool _pendingEditPop = false;
  RecipeDto? _loadedRecipe;
  bool _isLoadingEntity = false;

  void _completeSave(bool value) {
    _saveCompleter?.complete(value);
    _saveCompleter = null;
  }

  @override
  void initState() {
    super.initState();
    if (widget.isNew) {
      _scope =
          widget.draftScope ??
          'recipe:new:${DateTime.now().microsecondsSinceEpoch}';
      _baseSnapshot = RecipeDraftSnapshot.empty();
      _currentSnapshot = _baseSnapshot;
      _baseFingerprint = _baseSnapshot.baseFingerprint();
    } else {
      _scope = 'recipe:edit:${widget.recipeId}';
      final existing = context.read<RecipeCubit>().state.selectedRecipe;
      if (existing != null && existing.id == widget.recipeId) {
        _loadedRecipe = existing;
        _baseSnapshot = RecipeDraftSnapshot.fromRecipe(existing);
      } else {
        _isLoadingEntity = true;
        _baseSnapshot = RecipeDraftSnapshot.empty();
      }
      _currentSnapshot = _baseSnapshot;
      _baseFingerprint = _baseSnapshot.baseFingerprint();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.read<RecipeCubit>().getRecipe(widget.recipeId!).whenComplete(
          () {
            if (mounted && _isLoadingEntity) {
              setState(() => _isLoadingEntity = false);
            }
          },
        );
      });
    }
  }

  void _syncLoadedRecipe(RecipeDto recipe) {
    if (_loadedRecipe != null) return;
    _loadedRecipe = recipe;
    _isLoadingEntity = false;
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
      final success = await cubit.createRecipe(input);
      if (!mounted) return;
      if (success) {
        _pendingCreatedRecipe = cubit.state.selectedRecipe;
        setState(() => _isSubmitting = false);
        _saveCompleter?.complete(true);
        _saveCompleter = null;
        return;
      }
      setState(() {
        _isSubmitting = false;
        _errorMessage =
            cubit.state.error?.description ?? 'Failed to save recipe';
      });
      _saveCompleter?.complete(false);
      _saveCompleter = null;
      return;
    }

    final currentRecipe = _loadedRecipe ?? cubit.state.selectedRecipe;
    if (currentRecipe == null || currentRecipe.id != widget.recipeId) {
      setState(() {
        _isSubmitting = false;
        _errorMessage = 'Recipe not found';
      });
      _saveCompleter?.complete(false);
      _saveCompleter = null;
      return;
    }

    final success = await cubit.updateRecipe(currentRecipe.id, input);
    if (!mounted) return;
    if (success) {
      _pendingEditPop = true;
      setState(() => _isSubmitting = false);
      _saveCompleter?.complete(true);
      _saveCompleter = null;
      return;
    }
    setState(() {
      _isSubmitting = false;
      _errorMessage =
          cubit.state.error?.description ?? 'Failed to update recipe';
    });
    _saveCompleter?.complete(false);
    _saveCompleter = null;
  }

  void _onDraftCleared() {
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
          (!widget.isNew &&
              _loadedRecipe == null &&
              previous.selectedRecipe?.id != current.selectedRecipe?.id),
      listener: (context, state) {
        if (!widget.isNew &&
            _loadedRecipe == null &&
            state.selectedRecipe?.id == widget.recipeId) {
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

        final isBusy = _isSubmitting || state.isLoading;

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
          child: RecipeFormWidget(
            key: _formKey,
            initialRecipe: widget.isNew ? null : _loadedRecipe,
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
