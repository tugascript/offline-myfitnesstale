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

/// Shared inline load-more retry block for paginated history lists.
class HistoryLoadMoreErrorTile extends StatelessWidget {
  final String message;
  final Key? retryButtonKey;
  final VoidCallback onRetry;

  const HistoryLoadMoreErrorTile({
    super.key,
    required this.message,
    this.retryButtonKey,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return Padding(
      padding: EdgeInsets.all(sizes.padding),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: sizes.fontSize),
          ),
          SizedBox(height: sizes.halfSpacing),
          AppTextButton(
            key: retryButtonKey,
            isLoading: false,
            isDense: true,
            label: 'Retry',
            icon: Icons.refresh,
            onPressed: onRetry,
          ),
        ],
      ),
    );
  }
}
