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
import 'modal_search_entity_name.dart';

class ModalSearchCard extends StatelessWidget {
  final String name;
  final bool isFavorite;
  final bool isSelected;
  final VoidCallback onTap;

  const ModalSearchCard({
    super.key,
    required this.name,
    required this.isFavorite,
    this.isSelected = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return Semantics(
      selected: isSelected,
      button: true,
      child: AppCard(
        margin: EdgeInsets.symmetric(vertical: sizes.quarterSpacing),
        borderColor: isSelected ? colors.primary : null,
        onTap: onTap,
        child: Row(
          children: [
            Expanded(
              child: ModalSearchEntityName(name: name, isFavorite: isFavorite),
            ),
            SizedBox(width: sizes.halfSpacing),
            Icon(
              isSelected ? Icons.check_circle : Icons.add,
              color: isSelected ? colors.primaryEmphasis : colors.primary,
              size: sizes.iconMd,
            ),
          ],
        ),
      ),
    );
  }
}
