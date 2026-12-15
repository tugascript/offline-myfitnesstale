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
  final ValueChanged<CardioSetEditorData> onChanged;

  const CardioSetEditor({
    super.key,
    required this.setData,
    required this.isLoading,
    required this.onChanged,
  });

  @override
  State<CardioSetEditor> createState() => _CardioSetEditorState();
}

class _CardioSetEditorState extends State<CardioSetEditor> {
  late CardioSetEditorData _workingSetData;

  CardioSetEditorData _cloneSetData(CardioSetEditorData source) {
    return CardioSetEditorData(
      internalId: source.internalId,
      id: source.id,
      position: source.position,
      setType: source.setType,
      restSecs: source.restSecs,
      rounds: source.rounds,
      exercises: source.exercises
          .map(
            (exercise) => CardioSetExerciseEditorData(
              internalId: exercise.internalId,
              id: exercise.id,
              position: exercise.position,
              exerciseId: exercise.exerciseId,
              exerciseName: exercise.exerciseName,
              exerciseDefaultMode: exercise.exerciseDefaultMode,
              exerciseUnitType: exercise.exerciseUnitType,
              exerciseUnit: exercise.exerciseUnit,
              mode: exercise.mode,
              quantity: exercise.quantity,
              restSecs: exercise.restSecs,
            ),
          )
          .toList(),
    );
  }

  @override
  void initState() {
    super.initState();
    _workingSetData = _cloneSetData(widget.setData);
  }

  @override
  void didUpdateWidget(covariant CardioSetEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    _workingSetData = _cloneSetData(widget.setData);
  }

  void _emitSetChange(void Function(CardioSetEditorData setData) update) {
    final nextSet = _cloneSetData(_workingSetData);
    update(nextSet);
    _workingSetData = _cloneSetData(nextSet);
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

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final setData = widget.setData;
    final isInterval = setData.setType == CardioSetType.interval;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppDropdown<CardioSetType>(
            isLoading: widget.isLoading,
            value: setData.setType,
            emptyLabel: 'Set Type',
            labelText: 'Set Type',
            showEmptyValue: false,
            items: CardioSetType.values,
            labelBuilder: EnumDisplayNames.getCardioSetTypeDisplayName,
            onChanged: (setType) async {
              if (setType == CardioSetType.constant &&
                  (setData.exercises.length > 1 ||
                      setData.rounds > 1 ||
                      setData.exercises.any((e) => e.restSecs > 0))) {
                final yes = await showAppConfirmationDialog(
                  context: context,
                  title: 'Switch to constant?',
                  content: 'Only the first activity will remain. Interval rounds and rests will be removed.',
                  onConfirm: () {},
                  isDestructive: true,
                );
                if (!mounted || yes != true) return;
              }
              if (widget.isLoading || setType == null) return;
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
            onSaved: (setType) {
              if (widget.isLoading || setType == null) return;
              _emitSetChange((next) {
                next.setType = setType;
              });
            },
            filled: true,
          ),
          SizedBox(height: sizes.halfSpacing),
          if (isInterval)
            Row(
              children: [
                Expanded(
                  child: CardioRoundsInput(
                    initialRounds: setData.rounds,
                    enabled: !widget.isLoading,
                    onChanged: (rounds) {
                      _emitSetChange((next) {
                        next.rounds = rounds;
                      });
                    },
                  ),
                ),
                SizedBox(width: sizes.halfSpacing),
                Expanded(
                  child: CardioDurationInput(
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
          SizedBox(height: sizes.halfSpacing),
          AppExpandingSection(
            icon: Icons.directions_run,
            dense: true,
            title:
                '${setData.exercises.length} exercise${setData.exercises.length == 1 ? '' : 's'}',
            titleFontSize: sizes.fontSize,
            initiallyExpanded: setData.exercises.isEmpty,
            titleFontWeight: FontWeight.w500,
            contentPadding: EdgeInsets.all(sizes.halfSpacing),
            children: [
              AppDynamicListInput<CardioSetExerciseEditorData>(
                addButtonHeight: sizes.fontSize * 3,
                filled: true,
                items: setData.exercises,
                isLoading: widget.isLoading,
                addEnabled: _canAddExercise(setData),
                addLabel: 'Add Exercise',
                keyBuilder: (item) => ValueKey(item.id ?? item.internalId),
                onAdd: () => _openAddExerciseModal(context),
                onChanged: (items) {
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
              ),
            ],
          ),
        ],
      ),
    );
  }
}
