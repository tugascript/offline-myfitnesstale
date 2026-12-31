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
import '../../../../core/design_system/design_system.dart';
import '../editors/set_exercise_search_modal.dart';
import './complex_set_editor_rules.dart';

/// Modal that maps unique source exercises from selected set groups to
/// optional replacement strength exercises, returning only changed entries.
class CloneExerciseMappingModal extends StatefulWidget {
  final List<CloneSourceExercise> sources;
  final bool isLoading;

  const CloneExerciseMappingModal({
    super.key,
    required this.sources,
    required this.isLoading,
  });

  @override
  State<CloneExerciseMappingModal> createState() =>
      _CloneExerciseMappingModalState();
}

class _CloneExerciseMappingModalState extends State<CloneExerciseMappingModal> {
  final Map<int, ExerciseDto> _replacements = {};
  bool _isPicking = false;

  Future<void> _pickReplacement(CloneSourceExercise source) async {
    if (widget.isLoading || _isPicking) return;
    setState(() => _isPicking = true);
    try {
      final picked = await showAppModal<ExerciseDto>(
        context: context,
        builder: (dialogContext) => SetExerciseSearchModal(
          isLoading: widget.isLoading,
          title: 'Replace ${source.name}',
          onExerciseSelected: (exercise) =>
              Navigator.of(dialogContext).pop(exercise),
        ),
      );
      if (!mounted || picked == null) return;
      setState(() {
        if (picked.id == source.exerciseId) {
          _replacements.remove(source.exerciseId);
        } else {
          _replacements[source.exerciseId] = picked;
        }
      });
    } finally {
      if (mounted) {
        setState(() => _isPicking = false);
      } else {
        _isPicking = false;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final isLocked = widget.isLoading || _isPicking;

    return AppModal(
      title: 'Clone & swap exercises',
      icon: Icons.swap_horiz,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Tap any exercise to swap it. Targets and alternatives clear only on swapped exercises.',
            style: TextStyle(
              fontSize: sizes.smallFontSize,
              color: colors.textMuted,
            ),
          ),
          SizedBox(height: sizes.betweenSpacing),
          for (int i = 0; i < widget.sources.length; i++) ...[
            if (i > 0) SizedBox(height: sizes.halfSpacing),
            _buildSourceCard(
              context,
              sizes,
              colors,
              widget.sources[i],
              isLocked,
            ),
          ],
          SizedBox(height: sizes.spacing),
          AppButtonRow(
            children: [
              AppOutlinedButton(
                label: 'Cancel',
                isDense: true,
                onPressed: _isPicking
                    ? null
                    : () => Navigator.of(context).pop(),
              ),
              AppElevatedButton(
                key: const ValueKey('clone-map-apply'),
                label: 'Clone',
                icon: Icons.copy_all,
                isDense: true,
                onPressed: (_replacements.isEmpty || isLocked)
                    ? null
                    : () =>
                          Navigator.of(context)
                              .pop(Map<int, ExerciseDto>.of(_replacements)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSourceCard(
    BuildContext context,
    AppSizes sizes,
    AppColorsExtension colors,
    CloneSourceExercise source,
    bool isLocked,
  ) {
    final replacement = _replacements[source.exerciseId];
    final isSwapped = replacement != null;

    return AppCard(
      fullWidth: true,
      borderColor: isSwapped ? colors.primary : colors.borderSubtle,
      padding: EdgeInsets.all(sizes.halfPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            source.name,
            style: TextStyle(
              fontSize: sizes.fontSize,
              fontWeight: FontWeight.w600,
              color: colors.textPrimary,
            ),
          ),
          SizedBox(height: sizes.quarterSpacing),
          Wrap(
            spacing: sizes.halfSpacing,
            runSpacing: sizes.quarterSpacing,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AppBadge(
                label: isSwapped ? 'Swapped' : 'Unchanged',
                color: isSwapped ? colors.primary : colors.borderSubtle,
                textColor: isSwapped ? colors.textPrimary : colors.textMuted,
                isCompact: true,
              ),
              if (isSwapped)
                ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: sizes.minTapTarget,
                    minHeight: sizes.minTapTarget,
                  ),
                  child: AppTextButton(
                    key: ValueKey('clone-map-reset-${source.exerciseId}'),
                    label: 'Reset',
                    isDense: true,
                    onPressed: isLocked
                        ? null
                        : () => setState(
                            () => _replacements.remove(source.exerciseId),
                          ),
                  ),
                ),
            ],
          ),
          SizedBox(height: sizes.quarterSpacing),
          AppSelectionButton(
            key: ValueKey('clone-map-slot-${source.exerciseId}'),
            label: replacement?.name ?? source.name,
            icon: isSwapped ? Icons.swap_horiz : Icons.fitness_center,
            isSelected: isSwapped,
            enabled: !isLocked,
            onPressed: () => _pickReplacement(source),
          ),
        ],
      ),
    );
  }
}
