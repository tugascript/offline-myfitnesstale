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
import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/macros/dtos/macro_tracking_dto.dart';
import '../../../data/repositories/macros/inputs/week_macro_goal_input.dart';
import '../../common/common.dart';
import '../../core/design_system/design_system.dart';
import '../utils/macro_goal_form_defaults.dart';
import '../view_models/macro_tracking_cubit.dart';
import '../widgets/goals/macro_goal_draft_codec.dart';
import '../widgets/goals/macro_goal_form.dart';

class MacroGoalEditScreen extends StatefulWidget {
  final int? goalId;
  final String? draftScope;
  final MacroGoalFormDefaults? defaults;

  const MacroGoalEditScreen._({
    super.key,
    required this.goalId,
    required this.draftScope,
    required this.defaults,
  });

  const MacroGoalEditScreen.create({
    Key? key,
    String? draftScope,
    MacroGoalFormDefaults? defaults,
  }) : this._(
         key: key,
         goalId: null,
         draftScope: draftScope,
         defaults: defaults,
       );

  const MacroGoalEditScreen.edit({Key? key, required int goalId})
    : this._(key: key, goalId: goalId, draftScope: null, defaults: null);

  bool get isNew => goalId == null;

  @override
  State<MacroGoalEditScreen> createState() => _MacroGoalEditScreenState();
}

class _MacroGoalEditScreenState extends State<MacroGoalEditScreen> {
  final _formKey = GlobalKey<MacroGoalFormState>();
  late final String _scope;
  late MacroGoalDraftSnapshot _baseSnapshot;
  late String _baseFingerprint;
  late MacroGoalDraftSnapshot _currentSnapshot;
  int _formVersion = 0;
  bool _isDirty = false;
  bool _isSubmitting = false;
  bool _savedPendingRefresh = false;
  bool _isLoadingGoal = false;
  String? _errorMessage;
  Completer<bool>? _saveCompleter;
  bool _pendingPop = false;
  String? _pendingSavedRefreshFailureMessage;
  MacroGoalDto? _loadedGoal;

  void _completeSave(bool value) {
    final completer = _saveCompleter;
    _saveCompleter = null;
    if (completer != null && !completer.isCompleted) {
      completer.complete(value);
    }
  }

  @override
  void dispose() {
    _completeSave(false);
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    if (widget.isNew) {
      _scope = resolveNewDraftScope(
        kind: 'macro_goal',
        requestedScope: widget.draftScope,
      );
      _baseSnapshot = MacroGoalDraftSnapshot.empty(defaults: widget.defaults);
      _baseFingerprint = _baseSnapshot.baseFingerprint();
      _currentSnapshot = _baseSnapshot;
    } else {
      _scope = 'macro_goal:edit:${widget.goalId}';
      final cubit = context.read<MacroTrackingCubit>();
      final cached = cubit.state.activeGoal?.id == widget.goalId
          ? cubit.state.activeGoal
          : cubit.state.goalHistory
                .where((g) => g.id == widget.goalId)
                .firstOrNull;
      if (cached != null) {
        _loadedGoal = cached;
        _baseSnapshot = MacroGoalDraftSnapshot.fromGoal(cached);
        _baseFingerprint = _baseSnapshot.baseFingerprint();
        _currentSnapshot = _baseSnapshot;
      } else {
        _baseSnapshot = MacroGoalDraftSnapshot.empty();
        _baseFingerprint = _baseSnapshot.baseFingerprint();
        _currentSnapshot = _baseSnapshot;
        _isLoadingGoal = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          unawaited(_fetchGoal());
        });
      }
    }
  }

  Future<void> _fetchGoal() async {
    final cubit = context.read<MacroTrackingCubit>();
    final fetched = await cubit.getMacroGoal(widget.goalId!);
    if (!mounted) return;
    setState(() {
      _isLoadingGoal = false;
      if (fetched != null) {
        _loadedGoal = fetched;
        _baseSnapshot = MacroGoalDraftSnapshot.fromGoal(fetched);
        _baseFingerprint = _baseSnapshot.baseFingerprint();
        if (!_isDirty) {
          _currentSnapshot = _baseSnapshot;
        }
      } else {
        _errorMessage = 'Macro goal not found';
      }
    });
  }

  void _onSnapshotChanged(MacroGoalDraftSnapshot snapshot) {
    if (!mounted || snapshot == _currentSnapshot) return;
    setState(() {
      _currentSnapshot = snapshot;
      _formVersion++;
      _isDirty = snapshot != _baseSnapshot;
      if (_errorMessage != null && !_savedPendingRefresh) {
        _errorMessage = null;
      }
    });
  }

  bool _onRestoreDraft(Map<String, dynamic> formJson) {
    final restored = MacroGoalDraftSnapshot.fromJson(formJson);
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

  Future<void> _handleFormSubmit(WeekMacroGoalInput input) async {
    if (_isSubmitting || _savedPendingRefresh) {
      _completeSave(false);
      return;
    }
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final cubit = context.read<MacroTrackingCubit>();
    final existingGoal = _loadedGoal;
    final MacroGoalSaveStatus status;
    try {
      status = existingGoal != null
          ? await cubit.updateMacroGoal(
              existingGoal.id,
              input,
              draftScope: _scope,
            )
          : await cubit.createMacroGoal(input, draftScope: _scope);
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Failed to save macro goal';
        });
      }
      _completeSave(false);
      return;
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }

    if (!mounted) {
      _completeSave(false);
      return;
    }
    switch (status) {
      case MacroGoalSaveStatus.saved:
        _pendingPop = true;
        _completeSave(true);
      case MacroGoalSaveStatus.savedRefreshFailed:
        _pendingSavedRefreshFailureMessage =
            'Macro goal saved, but failed to refresh goals: '
            '${cubit.state.error?.description ?? 'Unknown error'}';
        _completeSave(true);
      case MacroGoalSaveStatus.failed:
        setState(() {
          _errorMessage =
              cubit.state.error?.description ?? 'Failed to save macro goal';
        });
        _completeSave(false);
    }
  }

  Future<void> _handleReload() async {
    if (_isSubmitting) return;
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final cubit = context.read<MacroTrackingCubit>();
    final bool refreshed;
    try {
      refreshed = await cubit.refreshMacroGoals();
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }

    if (!mounted) return;
    if (refreshed) {
      Navigator.of(context).pop(true);
      return;
    }

    setState(() {
      _errorMessage =
          'Macro goal saved, but failed to refresh goals: '
          '${cubit.state.error?.description ?? 'Unknown error'}';
    });
  }

  void _onDraftCleared() {
    if (!mounted) return;
    final refreshError = _pendingSavedRefreshFailureMessage;
    if (refreshError != null) {
      _pendingSavedRefreshFailureMessage = null;
      setState(() {
        _savedPendingRefresh = true;
        _isDirty = false;
        _currentSnapshot = _baseSnapshot;
        _errorMessage = refreshError;
      });
      return;
    }
    if (_pendingPop) {
      _pendingPop = false;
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
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    if (!widget.isNew && _loadedGoal == null) {
      if (_isLoadingGoal) {
        return AppScaffold(
          title: 'Edit Macro Goal',
          showBackButton: true,
          homeEnabled: false,
          scrollable: true,
          body: Padding(
            padding: EdgeInsets.all(sizes.viewPadding),
            child: AppSkeleton.detailPlaceholder(),
          ),
        );
      }
      return AppEntityErrorScreen(
        entityName: 'Macro Goal',
        title: 'Macro Goal Not Found',
        errorDescription: _errorMessage,
      );
    }

    if (_savedPendingRefresh) {
      return AppScaffold(
        title: widget.isNew ? 'Create Macro Goal' : 'Edit Macro Goal',
        showBackButton: true,
        homeEnabled: !_isSubmitting,
        scrollable: true,
        body: Padding(
          padding: EdgeInsets.all(sizes.viewPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_errorMessage case final message?) ...[
                AppCallout(
                  key: const ValueKey('macro-goal-submit-error'),
                  tone: AppCalloutTone.danger,
                  icon: Icons.error_outline,
                  message: message,
                ),
                SizedBox(height: sizes.spacing),
              ],
              AppButtonRow(
                children: [
                  AppTextButton(
                    key: const ValueKey('macro-goal-reload-close-btn'),
                    isLoading: _isSubmitting,
                    isSecondary: true,
                    onPressed: () => Navigator.of(context).pop(),
                    label: 'Close',
                    icon: Icons.close,
                  ),
                  AppElevatedButton(
                    key: const ValueKey('macro-goal-reload-button'),
                    isLoading: _isSubmitting,
                    onPressed: _handleReload,
                    label: 'Reload',
                    icon: Icons.refresh,
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    final recommendedNote = widget.isNew
        ? widget.defaults?.recommendedNote
        : null;

    return DraftFormScaffold(
      title: widget.isNew ? 'Create Macro Goal' : 'Edit Macro Goal',
      scope: _scope,
      isNew: widget.isNew,
      baseFingerprint: _baseFingerprint,
      formVersion: _formVersion,
      isBusy: _isSubmitting,
      isDirty: _isDirty,
      errorMessage: _errorMessage,
      encodeDraft: () =>
          _currentSnapshot.encodeDraftEnvelope(base: _baseFingerprint),
      onRestoreDraft: _onRestoreDraft,
      onSave: _triggerSave,
      onDraftCleared: _onDraftCleared,
      consumesDraftInSave: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (recommendedNote != null) ...[
            AppCallout(
              key: const ValueKey('macro-goal-recommended-note'),
              tone: AppCalloutTone.info,
              icon: Icons.info_outline,
              message: recommendedNote,
            ),
            SizedBox(height: sizes.spacing),
          ],
          MacroGoalForm(
            key: _formKey,
            existingGoal: widget.isNew ? null : _loadedGoal,
            defaults: widget.defaults,
            isLoading: _isSubmitting,
            showSubmitButton: false,
            onSnapshotChanged: _onSnapshotChanged,
            onSubmit: _handleFormSubmit,
          ),
        ],
      ),
    );
  }
}
