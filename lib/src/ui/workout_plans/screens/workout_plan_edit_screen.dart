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
import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/core/dtos/picture_dto.dart';
import '../../../data/repositories/workout_plans/dtos/workout_plan_dto.dart';
import '../../../data/repositories/workout_plans/inputs/workout_plan_input.dart';
import '../../../data/utils/enums.dart';
import '../../../data/utils/json_data.dart';
import '../../../utils/nullable.dart';
import '../../common/common.dart';
import '../../core/design_system/design_system.dart';
import '../../core/view_models/editor_draft_cubit.dart';
import '../view_models/states/workout_plan_state.dart';
import '../view_models/workout_plan_cubit.dart';
import '../widgets/editor/weeks/workout_plan_weeks_editor.dart';
import '../widgets/editor/workout_plan_draft_metadata.dart';
import '../widgets/editor/workout_plan_header_edit_card.dart';
import '../widgets/workout_plan_schedule_type_badge.dart';

class WorkoutPlanEditScreen extends StatefulWidget {
  static const String name = 'workout_plan_edit';

  final int workoutPlanId;

  const WorkoutPlanEditScreen({super.key, required this.workoutPlanId});

  @override
  State<WorkoutPlanEditScreen> createState() => _WorkoutPlanEditScreenState();
}

class _WorkoutPlanEditScreenState extends State<WorkoutPlanEditScreen> {
  late final WorkoutPlanCubit _workoutPlanCubit;
  WorkoutPlanInput? _details;
  bool _isEditingHeader = false;
  bool _hasDraftBlocks = false;
  bool _advanced = false;
  bool _requiresAdvanced = false;
  bool _isRefreshingEntry = false;
  bool _isSavingHeader = false;
  bool _entryRefreshFailed = false;
  int _entryRefreshToken = 0;
  final Set<String> _stagedPictureUris = {};

  bool get _effectiveAdvanced => _advanced || _requiresAdvanced;

  @override
  void initState() {
    super.initState();
    _workoutPlanCubit = context.read<WorkoutPlanCubit>();
    _loadIfNeeded();
    _loadEditorMode();
  }

  @override
  void dispose() {
    final uris = List<String>.from(_stagedPictureUris);
    _stagedPictureUris.clear();
    for (final uri in uris) {
      unawaited(_workoutPlanCubit.deletePictureIfUnreferenced(uri));
    }
    super.dispose();
  }

  Future<void> _loadEditorMode() async {
    final planId = widget.workoutPlanId;
    final value = await EditorDraftCubit.withContext(
      context,
      (cubit) => cubit.readScope(planModeScope(planId)),
    );
    if (mounted && widget.workoutPlanId == planId && value == 'advanced') {
      setState(() => _advanced = true);
    }
  }

  @override
  void didUpdateWidget(covariant WorkoutPlanEditScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workoutPlanId != widget.workoutPlanId) {
      _details = null;
      _isEditingHeader = false;
      _hasDraftBlocks = false;
      _advanced = false;
      _requiresAdvanced = false;
      _loadIfNeeded();
      _loadEditorMode();
    }
  }

  void _loadIfNeeded() {
    final cubit = context.read<WorkoutPlanCubit>();
    final hasMatchingSelection =
        cubit.state.selectedWorkoutPlan?.id == widget.workoutPlanId;
    final token = ++_entryRefreshToken;
    _isRefreshingEntry = true;
    _entryRefreshFailed = false;
    final loadFuture = cubit.getWorkoutPlan(
      widget.workoutPlanId,
      isRefresh: hasMatchingSelection,
    );
    loadFuture.whenComplete(() {
      if (!mounted || _entryRefreshToken != token) return;
      final current = cubit.state.selectedWorkoutPlan;
      final failed =
          cubit.state.error != null ||
          current == null ||
          current.id != widget.workoutPlanId;
      setState(() {
        _isRefreshingEntry = false;
        _entryRefreshFailed = failed;
      });
    });
  }

  WorkoutPlanInput _buildDetailsInput(
    WorkoutPlanDto plan, {
    required String name,
    required bool isFavorite,
    required Difficulty difficulty,
    required WorkoutPlanScheduleType scheduleType,
    String? description,
    PictureData? picture,
  }) {
    return WorkoutPlanInput(
      name: name,
      isFavorite: isFavorite,
      difficulty: difficulty,
      scheduleType: scheduleType,
      totalWeeks: plan.totalWeeks,
      description: Nullable(description),
      picture: Nullable(picture),
      video: Nullable(
        plan.video != null
            ? VideoData(uri: plan.video!.uri, platform: plan.video!.platform)
            : null,
      ),
    );
  }

  Future<void> _handleHeaderSubmit(
    WorkoutPlanDto plan, {
    required String name,
    required bool isFavorite,
    required Difficulty difficulty,
    required WorkoutPlanScheduleType scheduleType,
    String? description,
    PictureData? picture,
    Uint8List? uploadedPictureBytes,
  }) async {
    if (_isSavingHeader) return;
    var resolvedPicture = picture;
    if (uploadedPictureBytes != null) {
      setState(() => _isSavingHeader = true);
      String? savedUri;
      try {
        savedUri = await _workoutPlanCubit.savePictureBytes(
          uploadedPictureBytes,
          prefix: 'workout_plan',
        );
        if (!mounted || !_isEditingHeader) {
          if (savedUri != null) {
            unawaited(_workoutPlanCubit.deletePictureIfUnreferenced(savedUri));
          }
          return;
        }
        if (savedUri == null) {
          AppSnackBar.showError(context, 'Failed to save workout plan photo');
          return;
        }
        _stagedPictureUris.add(savedUri);
        resolvedPicture = PictureData(
          storage: PictureStorage.files,
          uri: savedUri,
        );
      } finally {
        if (mounted) {
          setState(() => _isSavingHeader = false);
        } else {
          _isSavingHeader = false;
        }
      }
    }
    if (!mounted || !_isEditingHeader) return;
    final unchanged = isPlanMetadataUnchanged(
      plan,
      name: name,
      isFavorite: isFavorite,
      difficulty: difficulty,
      scheduleType: scheduleType,
      description: description,
      comparePicture: true,
      picture: resolvedPicture,
    );
    setState(() {
      _details = unchanged
          ? null
          : _buildDetailsInput(
              plan,
              name: name,
              isFavorite: isFavorite,
              difficulty: difficulty,
              scheduleType: scheduleType,
              description: normalizePlanOptionalText(description),
              picture: resolvedPicture,
            );
      _isEditingHeader = false;
    });
  }

  Widget _buildOverviewHeader(
    BuildContext context,
    WorkoutPlanDto plan,
    WorkoutPlanDto preview,
    bool isLoading,
  ) {
    final effectiveAdvanced = _effectiveAdvanced;
    if (_isEditingHeader) {
      final headerPlan = _hasDraftBlocks && preview.totalWeeks == 0
          ? preview.copyWith(totalWeeks: 1)
          : preview;
      return WorkoutPlanHeaderEditCard(
        plan: headerPlan,
        initialAdvanced: effectiveAdvanced,
        canChangeEditorMode: !_requiresAdvanced,
        onAdvancedSubmitted: (value) {
          setState(() => _advanced = value);
          EditorDraftCubit.withContext(
            context,
            (cubit) => cubit.writeScope(
              planModeScope(widget.workoutPlanId),
              value ? 'advanced' : 'basic',
            ),
          );
        },
        onCancel: () {
          setState(() {
            _isEditingHeader = false;
          });
        },
        onSubmit:
            ({
              String? description,
              required Difficulty difficulty,
              required WorkoutPlanScheduleType scheduleType,
              required bool isFavorite,
              required String name,
              PictureData? picture,
              Uint8List? uploadedPictureBytes,
            }) => _handleHeaderSubmit(
              plan,
              name: name,
              isFavorite: isFavorite,
              difficulty: difficulty,
              scheduleType: scheduleType,
              description: description,
              picture: picture,
              uploadedPictureBytes: uploadedPictureBytes,
            ),
        isLoading: isLoading || _isSavingHeader,
      );
    }

    final colors = context.appColors;
    return DraftEntityHeaderCard(
      name: preview.name,
      isFavorite: preview.isFavorite,
      picture: preview.picture,
      description: preview.description,
      editButtonKey: const ValueKey('workout-plan-header-edit'),
      editTooltip: 'Edit plan details',
      onEdit: () {
        setState(() {
          _isEditingHeader = true;
        });
      },
      badges: [
        DifficultyBadge(difficulty: preview.difficulty, isCompact: true),
        WorkoutPlanScheduleTypeBadge(
          scheduleType: preview.scheduleType,
          isCompact: true,
        ),
        AppBadge(
          label: effectiveAdvanced ? 'Advanced' : 'Basic',
          color: effectiveAdvanced ? colors.primaryEmphasis : colors.textSubtle,
          isCompact: true,
        ),
        AppBadge(
          label: 'v${preview.currentVersion}',
          color: colors.textSubtle,
          isCompact: true,
        ),
      ],
      subtitleMetadata:
          '${preview.totalWeeks}w · ${preview.totalDays}d · ${preview.totalWorkouts} workouts',
    );
  }

  @override
  Widget build(BuildContext context) {
    return _PlanErrorListener(
      child: BlocBuilder<WorkoutPlanCubit, WorkoutPlanState>(
        buildWhen: (previous, current) =>
            previous.isDetailLoading != current.isDetailLoading ||
            previous.error != current.error ||
            previous.selectedWorkoutPlan != current.selectedWorkoutPlan,
        builder: (context, state) {
          final plan = state.selectedWorkoutPlan;

          final isWrongOrMissingPlan =
              plan == null || plan.id != widget.workoutPlanId;
          final showError =
              !_isRefreshingEntry &&
              (_entryRefreshFailed ||
                  (isWrongOrMissingPlan &&
                      !state.isDetailLoading &&
                      state.error != null));
          if (showError) {
            return AppEntityErrorScreen(
              entityName: 'Workout Plan',
              title: 'Edit Workout Plan',
              errorDescription:
                  state.error?.description ?? 'Could not load workout plan.',
              actionLabel: 'Retry',
              onAction: () {
                setState(() => _loadIfNeeded());
              },
            );
          }
          if (_isRefreshingEntry || isWrongOrMissingPlan) {
            return AppScaffold(
              title: 'Edit Workout Plan',
              showBackButton: true,
              homeEnabled: false,
              isEntity: true,
              body: Padding(
                padding: EdgeInsets.all(context.appSizes.viewPadding),
                child: AppSkeleton.detailPlaceholder(),
              ),
            );
          }

          final changed = _details;
          final preview = changed == null
              ? plan
              : plan.copyWith(
                  name: changed.name,
                  difficulty: changed.difficulty,
                  isFavorite: changed.isFavorite,
                  description: changed.description,
                  picture: Nullable(
                    changed.picture.value != null
                        ? PictureDto.fromModel(changed.picture.value!)
                        : null,
                  ),
                  scheduleType: changed.scheduleType,
                );

          void restoreMetadata(Map<String, dynamic> map) {
            final restored = planInputFromDraftMetadata(map, base: plan);
            setState(
              () => _details = _buildDetailsInput(
                plan,
                name: restored.name,
                isFavorite: restored.isFavorite,
                difficulty: restored.difficulty,
                description: restored.description.value,
                scheduleType: restored.scheduleType,
                picture: restored.picture.value,
              ),
            );
          }

          return WorkoutPlanWeeksEditor(
            key: ValueKey(plan.id),
            draftScope: existingPlanScope(plan.id),
            editingHeader: _isEditingHeader,
            advanced: _effectiveAdvanced,
            onRequiresAdvancedChanged: (req) {
              if (_requiresAdvanced != req) {
                setState(() => _requiresAdvanced = req);
              }
            },
            restoreMetadata: restoreMetadata,
            creation: changed,
            savedMetadata: planDtoToDraftMetadata(plan),
            workoutPlanId: plan.id,
            currentVersion: plan.currentVersion,
            scheduleType: preview.scheduleType,
            initialWeeks: plan.weeks ?? const [],
            onHasWeeksChanged: (hasWeeks) {
              if (_hasDraftBlocks == hasWeeks) return;
              if (_isEditingHeader) {
                setState(() => _hasDraftBlocks = hasWeeks);
              } else {
                _hasDraftBlocks = hasWeeks;
              }
            },
            header: _buildOverviewHeader(
              context,
              plan,
              preview,
              state.isLoading,
            ),
          );
        },
      ),
    );
  }
}

class _PlanErrorListener extends StatelessWidget {
  final Widget child;

  const _PlanErrorListener({required this.child});

  @override
  Widget build(BuildContext context) {
    final isCurrent = ModalRoute.isCurrentOf(context) ?? true;
    return BlocListener<WorkoutPlanCubit, WorkoutPlanState>(
      listenWhen: (previous, current) =>
          isCurrent &&
          ((previous.isLoading &&
                  !current.isLoading &&
                  current.error != null) ||
              (previous.error != current.error && current.error != null)),
      listener: (context, state) {
        if (!state.isLoading && state.error != null) {
          AppSnackBar.showError(context, state.error!.description);
        }
      },
      child: child,
    );
  }
}
