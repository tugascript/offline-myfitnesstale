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

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/exercises/dtos/equipment_dto.dart';
import '../../../../data/services/storage/local_file_storage_service.dart';
import '../../../../utils/debouncer.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../../view_models/exercise_cubit.dart';
import '../../view_models/states/exercise_state.dart';
import 'create_equipment_modal.dart';
import 'equipment_form.dart';

/// Case-insensitive name comparator with deterministic exact-name and ID
/// tie-breakers for equipment entries.
int compareEquipmentEntries(MapEntry<int, String> a, MapEntry<int, String> b) {
  final lower = a.value.toLowerCase().compareTo(b.value.toLowerCase());
  if (lower != 0) return lower;
  final exact = a.value.compareTo(b.value);
  if (exact != 0) return exact;
  return a.key.compareTo(b.key);
}

/// Multi-select live-search modal for choosing equipment in [ExerciseForm],
/// with inline equipment creation that never overwrites `selectedEquipment`.
class EquipmentSearchModal extends StatefulWidget {
  final Set<int> initialSelectedIds;
  final Map<int, String> extraEquipmentNames;
  final ValueChanged<EquipmentDto>? onEquipmentCreated;
  final LocalFileStorageService? storageService;
  final EquipmentImagePicker? pickImageBytes;
  final EquipmentPictureEditor? editPictureBytes;

  const EquipmentSearchModal({
    super.key,
    required this.initialSelectedIds,
    this.extraEquipmentNames = const {},
    this.onEquipmentCreated,
    this.storageService,
    this.pickImageBytes,
    this.editPictureBytes,
  });

  @override
  State<EquipmentSearchModal> createState() => _EquipmentSearchModalState();
}

class _EquipmentSearchModalState extends State<EquipmentSearchModal> {
  final TextEditingController _searchController = TextEditingController();
  final Debouncer _debouncer = Debouncer();
  String _query = '';
  late final Set<int> _selectedIds = {...widget.initialSelectedIds};
  final Map<int, String> _locallyCreatedNames = {};
  bool _isOpeningCreateModal = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final cubit = context.read<ExerciseCubit>();
      if (!cubit.state.hasLoadedEquipmentSelection &&
          !cubit.state.isLoadingEquipmentsSelection) {
        cubit.getSelectionEquipments();
      }
    });
  }

  @override
  void dispose() {
    _debouncer.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String _) {
    _debouncer.run(() {
      if (!mounted) return;
      setState(() => _query = _searchController.text);
    });
  }

  void _clearSearch() {
    _debouncer.cancel();
    _searchController.clear();
    setState(() => _query = '');
  }

  void _toggleId(int id) {
    setState(() {
      if (!_selectedIds.add(id)) {
        _selectedIds.remove(id);
      }
    });
  }

  Future<void> _openCreateEquipment() async {
    if (_isOpeningCreateModal) return;
    setState(() => _isOpeningCreateModal = true);
    try {
      final created = await showAppModal<EquipmentDto?>(
        context: context,
        builder: (_) => CreateEquipmentModal(
          selectOnCreate: false,
          storageService: widget.storageService,
          pickImageBytes: widget.pickImageBytes,
          editPictureBytes: widget.editPictureBytes,
        ),
      );
      if (created == null || !mounted) return;
      widget.onEquipmentCreated?.call(created);
      _debouncer.cancel();
      final activeText = _searchController.text.trim();
      setState(() {
        _locallyCreatedNames[created.id] = created.name;
        _localVersion++;
        _selectedIds.add(created.id);
        if (activeText.isNotEmpty &&
            !created.name.toLowerCase().contains(activeText.toLowerCase())) {
          _searchController.clear();
          _query = '';
        } else if (_query != _searchController.text) {
          _query = _searchController.text;
        }
      });
    } finally {
      if (mounted) {
        setState(() => _isOpeningCreateModal = false);
      }
    }
  }

  Map<int, String>? _cachedCatalogSource;
  bool? _cachedIsLoaded;
  int _cachedLocalVersion = 0;
  int _localVersion = 0;
  String? _cachedQuery;
  List<({MapEntry<int, String> entry, String lowerName})> _cachedSortedEntries =
      const [];
  List<MapEntry<int, String>> _cachedFilteredEntries = const [];

  void _ensureSortedCatalog(Map<int, String> knownMap, bool isLoaded) {
    if (identical(_cachedCatalogSource, knownMap) &&
        _cachedIsLoaded == isLoaded &&
        _cachedLocalVersion == _localVersion) {
      return;
    }
    _cachedCatalogSource = knownMap;
    _cachedIsLoaded = isLoaded;
    _cachedLocalVersion = _localVersion;
    _cachedQuery = null;
    final items = knownMap.entries
        .map((entry) => (entry: entry, lowerName: entry.value.toLowerCase()))
        .toList();
    items.sort((a, b) {
      final lower = a.lowerName.compareTo(b.lowerName);
      if (lower != 0) return lower;
      final exact = a.entry.value.compareTo(b.entry.value);
      if (exact != 0) return exact;
      return a.entry.key.compareTo(b.entry.key);
    });
    _cachedSortedEntries = items;
  }

  List<MapEntry<int, String>> _filteredEntries() {
    final trimmed = _query.trim().toLowerCase();
    if (_cachedQuery == trimmed) return _cachedFilteredEntries;
    _cachedQuery = trimmed;
    _cachedFilteredEntries = trimmed.isEmpty
        ? _cachedSortedEntries.map((item) => item.entry).toList(growable: false)
        : _cachedSortedEntries
              .where((item) => item.lowerName.contains(trimmed))
              .map((item) => item.entry)
              .toList(growable: false);
    return _cachedFilteredEntries;
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ExerciseCubit, ExerciseState>(
      listenWhen: (prev, curr) =>
          !prev.hasLoadedEquipmentSelection &&
          curr.hasLoadedEquipmentSelection &&
          !curr.equipmentSelectionLoadFailed,
      listener: (_, _) {
        if (_locallyCreatedNames.isNotEmpty && mounted) {
          setState(() {
            _locallyCreatedNames.clear();
            _localVersion++;
          });
        }
      },
      buildWhen: (prev, curr) =>
          prev.isLoadingEquipmentsSelection !=
              curr.isLoadingEquipmentsSelection ||
          prev.hasLoadedEquipmentSelection !=
              curr.hasLoadedEquipmentSelection ||
          prev.equipmentSelectionLoadFailed !=
              curr.equipmentSelectionLoadFailed ||
          !mapEquals(prev.equipmentSelection, curr.equipmentSelection),
      builder: (context, state) {
        final sizes = context.appSizes;
        final colors = context.appColors;
        final isLoaded =
            state.hasLoadedEquipmentSelection &&
            !state.equipmentSelectionLoadFailed;
        final knownMap = isLoaded
            ? (_locallyCreatedNames.isEmpty
                  ? state.equipmentSelection
                  : {...state.equipmentSelection, ..._locallyCreatedNames})
            : {
                ...widget.extraEquipmentNames,
                ...state.equipmentSelection,
                ..._locallyCreatedNames,
              };
        _ensureSortedCatalog(knownMap, isLoaded);
        final knownSelectedIds = _selectedIds
            .where(knownMap.containsKey)
            .toSet();
        final preservedUnloadedIds = isLoaded
            ? const <int>{}
            : _selectedIds.where((id) => !knownMap.containsKey(id)).toSet();
        final knownSelectedEntries = _cachedSortedEntries
            .where((item) => _selectedIds.contains(item.entry.key))
            .map((item) => item.entry)
            .toList(growable: false);
        final hasSelectionChanged = !setEquals(
          _selectedIds,
          widget.initialSelectedIds,
        );
        final showSelectionTray =
            knownSelectedEntries.isNotEmpty ||
            hasSelectionChanged ||
            preservedUnloadedIds.isNotEmpty;
        final filtered = _filteredEntries();
        final showLoadFailedBanner =
            state.equipmentSelectionLoadFailed && knownMap.isNotEmpty;

        Widget mainBody;
        if (state.isLoadingEquipmentsSelection && knownMap.isEmpty) {
          mainBody = AppSkeleton.listPlaceholder();
        } else if (state.equipmentSelectionLoadFailed && knownMap.isEmpty) {
          mainBody = SingleChildScrollView(
            child: AppErrorState(
              title: 'Could not load equipment',
              description: 'Tap retry to load your equipment catalog.',
              actionLabel: 'Retry',
              actionIcon: Icons.refresh,
              onAction: state.isLoadingEquipmentsSelection
                  ? null
                  : () =>
                        context.read<ExerciseCubit>().getSelectionEquipments(),
            ),
          );
        } else if (knownMap.isEmpty) {
          mainBody = AppEmptyState.list(
            entityName: 'equipment',
            message: 'No equipment yet.',
            actions: [
              AppOutlinedButton(
                key: const ValueKey('equipment-search-modal-create-btn'),
                label: 'Create Equipment',
                icon: Icons.add,
                onPressed: _isOpeningCreateModal ? null : _openCreateEquipment,
              ),
            ],
          );
        } else if (filtered.isEmpty) {
          mainBody = AppEmptyState.list(
            entityName: 'equipment',
            message: 'No matching equipment found.',
            actions: [
              AppButtonRow(
                children: [
                  AppOutlinedButton(
                    key: const ValueKey(
                      'equipment-search-modal-clear-search-btn',
                    ),
                    label: 'Clear Search',
                    icon: Icons.clear,
                    onPressed: _clearSearch,
                  ),
                  AppOutlinedButton(
                    key: const ValueKey('equipment-search-modal-create-btn'),
                    label: 'Create Equipment',
                    icon: Icons.add,
                    onPressed: _isOpeningCreateModal
                        ? null
                        : _openCreateEquipment,
                  ),
                ],
              ),
            ],
          );
        } else {
          final itemCount = filtered.length + (showLoadFailedBanner ? 1 : 0);
          mainBody = ListView.builder(
            itemCount: itemCount,
            itemBuilder: (context, index) {
              if (showLoadFailedBanner && index == 0) {
                return Padding(
                  padding: EdgeInsets.only(bottom: sizes.halfSpacing),
                  child: AppCallout(
                    tone: AppCalloutTone.warning,
                    icon: Icons.warning_amber_outlined,
                    message: 'Could not refresh full equipment catalog.',
                    action: AppTextButton(
                      label: 'Retry',
                      isDense: true,
                      onPressed: state.isLoadingEquipmentsSelection
                          ? null
                          : () => context
                                .read<ExerciseCubit>()
                                .getSelectionEquipments(),
                    ),
                  ),
                );
              }
              final entry = filtered[showLoadFailedBanner ? index - 1 : index];
              final isSelected = _selectedIds.contains(entry.key);
              return Semantics(
                checked: isSelected,
                child: AppCard(
                  key: ValueKey('equipment-search-row-${entry.key}'),
                  margin: EdgeInsets.symmetric(vertical: sizes.quarterSpacing),
                  onTap: () => _toggleId(entry.key),
                  child: Row(
                    children: [
                      Expanded(
                        child: ModalSearchEntityName(
                          name: entry.value,
                          isFavorite: false,
                        ),
                      ),
                      SizedBox(width: sizes.halfSpacing),
                      Icon(
                        isSelected ? Icons.check : Icons.add,
                        color: isSelected
                            ? colors.primaryEmphasis
                            : colors.primary,
                        size: sizes.iconMd,
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        }

        return EntitySearchModal(
          title: knownSelectedIds.isEmpty
              ? 'Select equipment'
              : 'Select equipment (${knownSelectedIds.length})',
          icon: Icons.fitness_center,
          searchForm: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showSelectionTray) ...[
                AppCallout(
                  tone: AppCalloutTone.accent,
                  padding: EdgeInsets.all(sizes.halfPadding),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (knownSelectedEntries.isNotEmpty) ...[
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final entry in knownSelectedEntries)
                                Padding(
                                  padding: EdgeInsets.only(
                                    right: sizes.quarterSpacing,
                                  ),
                                  child: AppChip(
                                    label: entry.value,
                                    isCompact: true,
                                    onDeleted: () => _toggleId(entry.key),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        SizedBox(height: sizes.halfSpacing),
                      ],
                      AppElevatedButton(
                        key: const ValueKey('equipment-search-modal-apply-btn'),
                        label: knownSelectedEntries.isEmpty
                            ? 'Done'
                            : 'Add selected',
                        icon: Icons.check,
                        isDense: true,
                        fullWidth: true,
                        onPressed: () => Navigator.of(context).pop<Set<int>>(
                          knownSelectedIds.union(preservedUnloadedIds),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: sizes.halfSpacing),
              ],
              LiveSearchField(
                controller: _searchController,
                inputKey: const ValueKey('equipment-search-modal-input'),
                hintText: 'Search equipment...',
                onChanged: _onSearchChanged,
                onCleared: _clearSearch,
                onSubmitted: (value) {
                  _debouncer.cancel();
                  setState(() => _query = value);
                },
              ),
            ],
          ),
          results: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (state.isLoadingEquipmentsSelection && knownMap.isNotEmpty)
                const AppLinearProgressBar(value: null),
              Expanded(child: mainBody),
            ],
          ),
        );
      },
    );
  }
}
