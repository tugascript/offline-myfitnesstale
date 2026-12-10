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

import '../../../../data/repositories/exercises/dtos/equipment_dto.dart';
import '../../../../data/services/storage/local_file_storage_service.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import 'equipment_rarity_badge.dart';

class EquipmentHeaderCard extends StatelessWidget {
  final EquipmentDto equipment;
  final int relatedExercisesCount;
  final VoidCallback onFavoriteToggle;
  final LocalFileStorageService? storageService;

  const EquipmentHeaderCard({
    super.key,
    required this.equipment,
    required this.relatedExercisesCount,
    required this.onFavoriteToggle,
    this.storageService,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final sizes = context.appSizes;

    return AppCard(
      fullWidth: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CreatedByIcon(createdBy: equipment.createdBy),
              Expanded(child: EquipmentRarityBadge(rarity: equipment.rarity)),
              SizedBox(width: sizes.spacing),
              Row(
                mainAxisAlignment: MainAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$relatedExercisesCount ',
                    style: TextStyle(
                      fontSize: sizes.fontSize,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Icon(Icons.sports_gymnastics, size: sizes.bodyIconSize),
                ],
              ),
              SizedBox(width: sizes.spacing),
              FavoriteIconButton(
                isFavorite: equipment.isFavorite,
                onFavoriteToggle: onFavoriteToggle,
              ),
            ],
          ),
          if (equipment.picture != null &&
              equipment.picture!.uri.trim().isNotEmpty) ...[
            SizedBox(height: sizes.spacing),
            Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: sizes.modalMaxWidth),
                child: AppPicture(
                  picture: equipment.picture!,
                  storageService: storageService,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
