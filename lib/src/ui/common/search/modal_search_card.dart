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
  final VoidCallback onTap;
  final Widget? subtitle;

  const ModalSearchCard({
    super.key,
    required this.name,
    required this.isFavorite,
    required this.onTap,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return AppCard(
      margin: EdgeInsets.symmetric(vertical: sizes.quarterSpacing),
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                ModalSearchEntityName(name: name, isFavorite: isFavorite),
                if (subtitle != null) ...[
                  SizedBox(height: sizes.quarterSpacing),
                  subtitle!,
                ],
              ],
            ),
          ),
          SizedBox(width: sizes.halfSpacing),
          Icon(Icons.add, color: colors.primary, size: sizes.iconMd),
        ],
      ),
    );
  }
}
