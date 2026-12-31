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

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../../../data/utils/display_names.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../../data/utils/exercise_details.dart';
import '../../../../common/common.dart';
import '../../../../core/design_system/design_system.dart';
import './cardio_exercise_search_modal.dart';
import './cardio_rounds_input.dart';
import './cardio_set_editor_data.dart';
import './cardio_set_exercise_editor.dart';

const int _defaultTimeQuantitySecs = 60;
const int _defaultUnitsQuantity = 1;
const int _maxIntervalExercises = 10;

class CardioSetEditor extends StatefulWidget {
  final CardioSetEditorData setData;
  final bool isLoading;
  final bool wrapInCard;
  final ValueChanged<CardioSetEditorData>? onPromoteToPage;
  final ValueChanged<CardioSetEditorData> onChanged;

  const CardioSetEditor({
    super.key,
    required this.setData,
    required this.isLoading,
    this.wrapInCard = true,
    this.onPromoteToPage,
    required this.onChanged,
  });

  @override
  State<CardioSetEditor> createState() => _CardioSetEditorState();
}

class _CardioSetEditorState extends State<CardioSetEditor> {
  final _undoSnackBar = EditorUndoSnackBarController();
  late CardioSetEditorData _workingSetData;
  int _setTypeResetCount = 0;

  @override
  void initState() {
    super.initState();
    _workingSetData = widget.setData.copy();
  }

  @override
  void didUpdateWidget(covariant CardioSetEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.setData, widget.setData) &&
        !identical(_workingSetData, widget.setData)) {
      _undoSnackBar.dismiss();
      _workingSetData = widget.setData.copy();
    }
  }

  @override
  void dispose() {
    _undoSnackBar.dispose();
    super.dispose();
  }

  void _emitSetChange(void Function(CardioSetEditorData setData) update) {
    final nextSet = _workingSetData.copy();
    update(nextSet);
    _workingSetData = nextSet;
    widget.onChanged(nextSet);
  }

  List<CardioSetExerciseEditorData> _normalizeExercisePositions(
    List<CardioSetExerciseEditorData> exercises,
  ) {
    for (int i = 0; i < exercises.length; i++) {
      exercises[i].position = i + 1;
    }
    return exercises;
  }

  void _updateExerciseAtIndex(
    int index,
    void Function(CardioSetExerciseEditorData exercise) update,
  ) {
    _emitSetChange((setData) {
      final exercise = setData.exercises[index];
      update(exercise);
      setData.exercises = _normalizeExercisePositions(setData.exercises);
    });
  }

  void _applyExerciseDto(
    CardioSetExerciseEditorData target,
    ExerciseDto exercise,
  ) {
    final details = exercise.getDetails<CardioExerciseDetails>();
    final nextMode = details?.defaultMode ?? target.mode;
    final modeChanged = nextMode != target.mode;

    target.exerciseId = exercise.id;
    target.exerciseName = exercise.name;
    target.exerciseDefaultMode = details?.defaultMode;
    target.exerciseUnitType = details?.unitType;
    target.exerciseUnit = details?.unit;
    target.mode = nextMode;
    if (modeChanged || target.quantity <= 0) {
      target.quantity = nextMode == CardioBaseMode.time
          ? _defaultTimeQuantitySecs
          : _defaultUnitsQuantity;
    }
  }

  bool _canAddExercise(CardioSetEditorData setData) {
    switch (setData.setType) {
      case CardioSetType.constant:
        return setData.exercises.isEmpty;
      case CardioSetType.interval:
        return setData.exercises.length < _maxIntervalExercises;
    }
  }

  void _openAddExerciseModal(BuildContext context) {
    showAppModal<void>(
      context: context,
      builder: (dialogContext) {
        return CardioExerciseSearchModal(
          isLoading: widget.isLoading,
          onExerciseSelected: (exercise) {
            if (!dialogContext.mounted) return;
            final details = exercise.getDetails<CardioExerciseDetails>();
            final mode = details?.defaultMode ?? CardioBaseMode.time;
            _emitSetChange((setData) {
              setData.exercises.add(
                CardioSetExerciseEditorData(
                  id: null,
                  position: setData.exercises.length + 1,
                  exerciseId: exercise.id,
                  exerciseName: exercise.name,
                  exerciseDefaultMode: details?.defaultMode,
                  exerciseUnitType: details?.unitType,
                  exerciseUnit: details?.unit,
                  mode: mode,
                  quantity: mode == CardioBaseMode.time
                      ? _defaultTimeQuantitySecs
                      : _defaultUnitsQuantity,
                  restSecs: 0,
                ),
              );
            });
            Navigator.of(dialogContext).pop();
          },
        );
      },
    );
  }

  Widget _buildSettingsFields(CardioSetEditorData setData, bool isInterval) {
    final sizes = context.appSizes;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppDropdown<CardioSetType>(
          key: ValueKey((setData.setType, _setTypeResetCount)),
          isLoading: widget.isLoading,
          value: setData.setType,
          emptyLabel: 'Set Type',
          labelText: 'Set Type',
          showEmptyValue: false,
          items: CardioSetType.values,
          labelBuilder: EnumDisplayNames.getCardioSetTypeDisplayName,
          onChanged: (setType) async {
            if (widget.isLoading ||
                setType == null ||
                setType == setData.setType) {
              return;
            }
            if (setType == CardioSetType.constant &&
                (setData.exercises.length > 1 ||
                    setData.rounds > 1 ||
                    setData.exercises.any((e) => e.restSecs > 0))) {
              final yes = await showAppConfirmationDialog(
                context: context,
                title: 'Switch to constant?',
                content: 'Only the first activity will remain. Interval rounds and rests will be removed.',
                confirmLabel: 'Switch',
                isDestructive: true,
              );
              if (!mounted) return;
              if (yes != true) {
                setState(() => _setTypeResetCount++);
                return;
              }
            }
            if (widget.onPromoteToPage != null &&
                setType == CardioSetType.interval) {
              _undoSnackBar.dismiss();
              final nextSet = _workingSetData.copy()..setType = setType;
              setState(() => _setTypeResetCount++);
              widget.onPromoteToPage!(nextSet);
              return;
            }
            _undoSnackBar.dismiss();
            _emitSetChange((next) {
              next.setType = setType;
              if (setType == CardioSetType.constant) {
                next.rounds = 1;
                if (next.exercises.length > 1) {
                  next.exercises = [next.exercises.first];
                }
                for (final exercise in next.exercises) {
                  exercise.restSecs = 0;
                }
                next.exercises = _normalizeExercisePositions(next.exercises);
              }
            });
          },
          filled: true,
        ),
        SizedBox(height: sizes.halfSpacing),
        if (isInterval)
          AppResponsiveFields(
            children: [
              CardioRoundsInput(
                initialRounds: setData.rounds,
                enabled: !widget.isLoading,
                onChanged: (rounds) {
                  _emitSetChange((next) {
                    next.rounds = rounds;
                  });
                },
              ),
              CardioDurationInput(
                seconds: setData.restSecs,
                labelText: 'Rest',
                sheetTitle: 'Set Rest',
                allowHours: false,
                minSeconds: 0,
                enabled: !widget.isLoading,
                icon: Icons.timer,
                onChanged: (restSecs) {
                  _emitSetChange((next) {
                    next.restSecs = restSecs;
                  });
                },
              ),
            ],
          )
        else
          CardioDurationInput(
            seconds: setData.restSecs,
            labelText: 'Rest',
            sheetTitle: 'Set Rest',
            allowHours: false,
            minSeconds: 0,
            enabled: !widget.isLoading,
            icon: Icons.timer,
            onChanged: (restSecs) {
              _emitSetChange((next) {
                next.restSecs = restSecs;
              });
            },
          ),
      ],
    );
  }

  Widget _buildExercisesList(CardioSetEditorData setData) {
    final isConstant = setData.setType == CardioSetType.constant;
    if (isConstant && setData.exercises.length <= 1) {
      if (setData.exercises.isEmpty) {
        return AppOutlinedButton(
          label: 'Add Exercise',
          icon: Icons.add,
          uppercase: false,
          fullWidth: true,
          isLoading: widget.isLoading,
          onPressed: widget.isLoading
              ? null
              : () => _openAddExerciseModal(context),
        );
      }
      final editor = CardioSetExerciseEditor(
        exerciseData: setData.exercises.first,
        setType: setData.setType,
        isLoading: widget.isLoading,
        onExerciseChanged: (exercise) {
          _updateExerciseAtIndex(0, (target) {
            _applyExerciseDto(target, exercise);
          });
        },
        onModeChanged: (mode) {
          _updateExerciseAtIndex(0, (target) {
            if (target.mode == mode) return;
            target.mode = mode;
            target.quantity = mode == CardioBaseMode.time
                ? _defaultTimeQuantitySecs
                : _defaultUnitsQuantity;
          });
        },
        onQuantityChanged: (quantity) {
          _updateExerciseAtIndex(0, (target) {
            target.quantity = quantity;
          });
        },
        onRestSecsChanged: (restSecs) {
          _updateExerciseAtIndex(0, (target) {
            target.restSecs = restSecs;
          });
        },
      );
      return widget.wrapInCard
          ? AppCard(fullWidth: true, child: editor)
          : editor;
    }

    return AppDynamicListInput<CardioSetExerciseEditorData>(
      filled: true,
      cardWrapped: widget.wrapInCard,
      items: setData.exercises,
      isLoading: widget.isLoading,
      addEnabled: _canAddExercise(setData),
      addLabel: 'Add Exercise',
      keyBuilder: (item) => ValueKey(item.id ?? item.internalId),
      confirmDelete: (_) => confirmEditorItemDelete(
        context,
        title: 'Delete exercise?',
        content: 'Remove this exercise from the activity?',
      ),
      onDeleted: (oldIndex, entry) {
        final snapshot = entry.copy();
        final postDeleteLength = _workingSetData.exercises.length;
        final currentCap = _workingSetData.setType == CardioSetType.constant
            ? 1
            : _maxIntervalExercises;
        final restoreLimit = math.max(currentCap, postDeleteLength + 1);
        final capturedType = _workingSetData.setType;
        _undoSnackBar.show(
          context,
          message: 'Exercise removed',
          onUndo: () {
            if (!mounted || widget.isLoading) return;
            final liveCap = _workingSetData.setType == CardioSetType.constant
                ? 1
                : _maxIntervalExercises;
            final effectiveLimit = _workingSetData.setType == capturedType
                ? restoreLimit
                : liveCap;
            if (_workingSetData.exercises.length >= effectiveLimit ||
                _workingSetData.exercises.any(
                  (e) =>
                      e.internalId == snapshot.internalId ||
                      (snapshot.id != null && e.id == snapshot.id),
                )) {
              return;
            }
            _emitSetChange((next) {
              final restored = snapshot.copy();
              if (next.setType == CardioSetType.constant) {
                restored.restSecs = 0;
              }
              final insertIdx = oldIndex.clamp(0, next.exercises.length);
              next.exercises.insert(insertIdx, restored);
              _normalizeExercisePositions(next.exercises);
            });
          },
        );
      },
      onReorder: (_, _) => _undoSnackBar.dismiss(),
      onAdd: () {
        _undoSnackBar.dismiss();
        _openAddExerciseModal(context);
      },
      onChanged: (items) {
        final cap = _workingSetData.setType == CardioSetType.constant
            ? 1
            : _maxIntervalExercises;
        if (items.length > _workingSetData.exercises.length &&
            items.length > cap) {
          AppSnackBar.showError(context, 'This activity is full.');
          return;
        }
        _emitSetChange((next) {
          next.exercises = _normalizeExercisePositions(
            List<CardioSetExerciseEditorData>.from(items),
          );
        });
      },
      itemBuilder: (context, index, exerciseData) {
        return CardioSetExerciseEditor(
          exerciseData: exerciseData,
          setType: setData.setType,
          isLoading: widget.isLoading,
          onExerciseChanged: (exercise) {
            _updateExerciseAtIndex(index, (target) {
              _applyExerciseDto(target, exercise);
            });
          },
          onModeChanged: (mode) {
            _updateExerciseAtIndex(index, (target) {
              if (target.mode == mode) return;
              target.mode = mode;
              target.quantity = mode == CardioBaseMode.time
                  ? _defaultTimeQuantitySecs
                  : _defaultUnitsQuantity;
            });
          },
          onQuantityChanged: (quantity) {
            _updateExerciseAtIndex(index, (target) {
              target.quantity = quantity;
            });
          },
          onRestSecsChanged: (restSecs) {
            _updateExerciseAtIndex(index, (target) {
              target.restSecs = restSecs;
            });
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final setData = widget.setData;
    final isInterval = setData.setType == CardioSetType.interval;

    if (!widget.wrapInCard) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildSettingsFields(setData, isInterval),
          SizedBox(height: sizes.spacing),
          _buildExercisesList(setData),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppFormSection(
          title: 'Block Settings',
          icon: Icons.tune,
          child: _buildSettingsFields(setData, isInterval),
        ),
        SizedBox(height: sizes.spacing),
        AppFormSection(
          wrapInCard: false,
          title: 'Exercises',
          icon: Icons.directions_run,
          trailing: AppBadge(
            label: '${setData.exercises.length}',
            color: colors.textSubtle,
            isCompact: true,
          ),
          child: _buildExercisesList(setData),
        ),
      ],
    );
  }
}
