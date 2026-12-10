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

/// Shared modal shell for tapped `AppLineChart` record details with Edit/Delete
/// actions (unifies `ExerciseRecordPointDetailsModal` and
/// `WeightRecordPointDetailsModal`).
class ChartPointDetailsModal extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> details;
  final bool isLoading;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const ChartPointDetailsModal({
    super.key,
    required this.title,
    this.icon = Icons.insights,
    required this.details,
    this.isLoading = false,
    this.onEdit,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return AppModal(
      title: title,
      icon: icon,
      maxWidth: sizes.modalMaxWidth,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < details.length; i++) ...[
            if (i > 0) SizedBox(height: sizes.halfSpacing),
            details[i],
          ],
          if (onEdit != null || onDelete != null) ...[
            SizedBox(height: sizes.betweenSpacing),
            AppMutationButtons(
              isLoading: isLoading,
              horizontalPadding: 0,
              onEdit: onEdit,
              onDelete: onDelete,
            ),
          ],
        ],
      ),
    );
  }
}
