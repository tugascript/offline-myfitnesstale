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

import '../../../data/repositories/core/dtos/picture_dto.dart';
import '../common.dart';
import '../../core/design_system/design_system.dart';

class DraftEntityHeaderCard extends StatelessWidget {
  final String name;
  final bool isFavorite;
  final PictureDto? picture;
  final List<Widget> badges;
  final String? subtitleMetadata;
  final String? description;
  final Key? editButtonKey;
  final String editTooltip;
  final VoidCallback onEdit;

  const DraftEntityHeaderCard({
    super.key,
    required this.name,
    required this.isFavorite,
    this.picture,
    required this.badges,
    this.subtitleMetadata,
    this.description,
    this.editButtonKey,
    required this.editTooltip,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return AppCard(
      fullWidth: true,
      borderColor: colors.borderSubtle,
      padding: EdgeInsets.symmetric(
        horizontal: sizes.padding,
        vertical: sizes.halfPadding + sizes.quarterPadding,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  name,
                  style: TextStyle(
                    fontSize: sizes.subtitleFontSize,
                    fontWeight: FontWeight.bold,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              if (isFavorite) ...[
                SizedBox(width: sizes.halfSpacing),
                Icon(Icons.favorite, size: sizes.iconSm, color: colors.danger),
              ],
              AppEditIconButton(
                key: editButtonKey,
                tooltip: editTooltip,
                onEdit: onEdit,
              ),
            ],
          ),
          if (AppPicture.hasValidPicture(picture)) ...[
            SizedBox(height: sizes.halfSpacing),
            AppPicture(picture: picture!, aspectRatio: 4 / 3),
          ],
          if (badges.isNotEmpty) ...[
            SizedBox(height: sizes.quarterSpacing),
            Wrap(
              spacing: sizes.halfSpacing,
              runSpacing: sizes.quarterSpacing,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: badges,
            ),
          ],
          if (subtitleMetadata != null && subtitleMetadata!.isNotEmpty) ...[
            SizedBox(height: sizes.halfSpacing),
            Text(
              subtitleMetadata!,
              style: TextStyle(
                fontSize: sizes.smallFontSize,
                color: colors.textSubtle,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
          if (description != null && description!.isNotEmpty) ...[
            SizedBox(height: sizes.halfSpacing),
            Text(
              description!,
              style: TextStyle(
                fontSize: sizes.smallFontSize,
                color: colors.textMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
