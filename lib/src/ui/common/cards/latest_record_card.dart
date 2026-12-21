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

/// Shared summary card shell for "Latest Record" views across exercises,
/// weight, workouts, and workout plans.
class LatestRecordCard extends StatelessWidget {
  final String title;
  final Widget child;
  final bool isLoading;
  final bool isActionLoading;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final Key? editButtonKey;
  final Key? deleteButtonKey;
  final Widget? trailing;
  final bool showChevron;
  final CrossAxisAlignment crossAxisAlignment;

  const LatestRecordCard({
    super.key,
    required this.title,
    required this.child,
    this.isLoading = false,
    this.isActionLoading = false,
    this.onTap,
    this.onEdit,
    this.onDelete,
    this.editButtonKey,
    this.deleteButtonKey,
    this.trailing,
    this.showChevron = false,
    this.crossAxisAlignment = CrossAxisAlignment.start,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return AppCard(
      fullWidth: true,
      onTap: (isLoading || isActionLoading) ? null : onTap,
      child: AppSkeleton(
        enabled: isLoading,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: crossAxisAlignment,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: sizes.titleFontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                ?trailing,
                if (onEdit != null)
                  AppEditIconButton(
                    key: editButtonKey,
                    onEdit: onEdit,
                    isLoading: isLoading || isActionLoading,
                  ),
                if (onEdit != null && onDelete != null)
                  SizedBox(width: sizes.quarterSpacing),
                if (onDelete != null)
                  AppDeleteIconButton(
                    key: deleteButtonKey,
                    onDelete: onDelete,
                    isLoading: isLoading || isActionLoading,
                  ),
                if (showChevron)
                  Icon(
                    Icons.arrow_forward_ios,
                    size: sizes.titleIconSize,
                    color: colors.textSubtle,
                  ),
              ],
            ),
            SizedBox(height: sizes.spacing),
            child,
          ],
        ),
      ),
    );
  }
}
