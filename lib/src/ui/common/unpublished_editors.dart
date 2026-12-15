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

import '../core/design_system/design_system.dart';
import '../core/view_models/editor_draft_cubit.dart';

class UnpublishedEditors extends StatefulWidget {
  final List<String> kinds;
  final ValueChanged<Map<String, dynamic>> onSelect;
  const UnpublishedEditors({
    super.key,
    required this.kinds,
    required this.onSelect,
  });
  @override
  State<UnpublishedEditors> createState() => _UnpublishedEditorsState();
}

class _UnpublishedEditorsState extends State<UnpublishedEditors> {
  final _draft = EditorDraftCubit('unpublished');
  late final _entries = _draft.unpublished(widget.kinds);
  @override
  void dispose() {
    _draft.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _entries,
    builder: (ctx, snapshot) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final data in snapshot.data ?? const <Map<String, dynamic>>[])
          AppTextButton(
            label: 'Resume ${data["name"]}',
            onPressed: () => widget.onSelect(data),
          ),
      ],
    ),
  );
}
