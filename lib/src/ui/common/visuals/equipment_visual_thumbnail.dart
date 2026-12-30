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

import '../../../data/repositories/exercises/dtos/equipment_dto.dart';
import 'entity_visual_thumbnail.dart';
import 'equipment_svg_resolver.dart';

/// Leading thumbnail for [EquipmentDto] cards: shows the offline photo when
/// present, otherwise renders a blueprint equipment schematic SVG.
class EquipmentVisualThumbnail extends StatelessWidget {
  final EquipmentDto equipment;

  const EquipmentVisualThumbnail({super.key, required this.equipment});

  @override
  Widget build(BuildContext context) {
    return EntityVisualThumbnail.emblem(
      picture: equipment.picture,
      resolveAssetPath: () =>
          EquipmentSvgResolver.resolveAssetPath(equipment.name),
    );
  }
}
