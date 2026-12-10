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

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/exercises/dtos/equipment_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../core/design_system/design_system.dart';
import 'equipment_card.dart';

const _skeletonEquipment = EquipmentDto(
  id: 0,
  name: 'Loading Equipment',
  rarity: EquipmentRarity.common,
  isFavorite: false,
  createdBy: CreatedBy.system,
);

void _noopTap() {}

class EquipmentsGrid extends StatelessWidget {
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final VoidCallback? onLoadMore;
  final List<EquipmentDto> equipments;
  final ScrollController? scrollController;

  const EquipmentsGrid({
    super.key,
    required this.isLoading,
    this.isLoadingMore = false,
    this.hasMore = false,
    this.onLoadMore,
    required this.equipments,
    this.scrollController,
  });

  static const _gridDelegate = SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: 2,
    childAspectRatio: 3.25,
  );

  @override
  Widget build(BuildContext context) {
    return AppPaginatedGrid<EquipmentDto>(
      items: equipments,
      gridDelegate: _gridDelegate,
      padding: EdgeInsets.zero,
      controller: scrollController,
      isLoading: isLoading && equipments.isEmpty,
      isLoadingMore: isLoadingMore || (isLoading && equipments.isNotEmpty),
      hasMore: hasMore,
      onLoadMore: onLoadMore,
      emptyState: AppEmptyState.list(entityName: 'equipments'),
      loadingPlaceholder: AppSkeleton(
        enabled: true,
        child: GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: _gridDelegate,
          itemCount: 6,
          itemBuilder: (_, _) => const EquipmentCard(
            equipment: _skeletonEquipment,
            onTap: _noopTap,
          ),
        ),
      ),
      itemBuilder: (context, equipment, _) => EquipmentCard(
        equipment: equipment,
        onTap: () => context.push('/equipments/${equipment.id}'),
      ),
    );
  }
}
