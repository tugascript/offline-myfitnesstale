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

/// Shared modal shell for searching & selecting an entity (e.g. exercises,
/// cardio exercises, workouts). Replaces raw `Dialog(...)` wrappers.
class EntitySearchModal extends StatelessWidget {
  final String title;
  final IconData? icon;
  final Widget? header;
  final Widget searchForm;
  final Widget results;

  const EntitySearchModal({
    super.key,
    required this.title,
    this.icon,
    this.header,
    required this.searchForm,
    required this.results,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.8;

    return AppModal(
      title: title,
      icon: icon,
      scrollable: false,
      maxWidth: sizes.modalMaxWidth,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (header != null) ...[header!, SizedBox(height: sizes.spacing)],
            searchForm,
            SizedBox(height: sizes.spacing),
            Expanded(child: results),
          ],
        ),
      ),
    );
  }
}
