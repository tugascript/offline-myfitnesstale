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

import '../../../../data/utils/display_names.dart';
import '../../../../data/utils/enums.dart';
import '../../../core/design_system/design_system.dart';

class EquipmentRarityBadge extends StatelessWidget {
  final EquipmentRarity? rarity;
  final bool isCompact;
  final FontWeight? fontWeight;

  const EquipmentRarityBadge({
    super.key,
    required this.rarity,
    this.isCompact = true,
    this.fontWeight = FontWeight.w600,
  });

  @override
  Widget build(BuildContext context) {
    return AppBadge(
      label: EnumDisplayNames.getEquipmentRarityDisplayName(rarity),
      color: _rarityColor(rarity, context.appColors),
      isCompact: isCompact,
      fontWeight: fontWeight,
    );
  }

  Color _rarityColor(EquipmentRarity? r, AppColorsExtension colors) {
    switch (r) {
      case EquipmentRarity.veryCommon:
        return colors.disabled;
      case EquipmentRarity.common:
        return colors.success;
      case EquipmentRarity.uncommon:
        return colors.info;
      case EquipmentRarity.rare:
        return colors.accentPurple;
      case EquipmentRarity.legendary:
        return colors.accentAmber;
      case null:
        return colors.disabled;
    }
  }
}
