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

import '../../core/design_system/design_system.dart';

/// Shared editable header card shell used by `WorkoutHeaderEditCard` and
/// `WorkoutPlanHeaderEditCard`.
class EntityHeaderEditCard extends StatelessWidget {
  final String title;
  final bool isLoading;
  final VoidCallback onCancel;
  final Widget child;

  const EntityHeaderEditCard({
    super.key,
    this.title = 'Details',
    required this.isLoading,
    required this.onCancel,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return AppCard(
      fullWidth: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: sizes.titleFontSize,
                    fontWeight: FontWeight.w600,
                    color: colors.textMuted,
                  ),
                ),
              ),
              AppIconButton(
                icon: Icons.close,
                tooltip: 'Close editor',
                isLoading: isLoading,
                color: colors.textMuted,
                onPressed: onCancel,
              ),
            ],
          ),
          SizedBox(height: sizes.halfSpacing),
          child,
        ],
      ),
    );
  }
}
