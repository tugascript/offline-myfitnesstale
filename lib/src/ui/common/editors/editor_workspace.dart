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

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/design_system/design_system.dart';
import 'editor_choice_modal.dart';
import 'editor_draft_session.dart';

enum _DraftRecoveryChoice { resume, discard, leave }

enum _LeaveEditorChoice { keepDraft, continueEditing, discard }

class EditorWorkspace extends StatefulWidget {
  final String scope;
  final String title;
  final String addLabel;
  final String? sectionTitle;
  final int? itemCount;
  final Widget header;
  final Widget? child;
  final Widget? sliver;
  final ScrollController? scrollController;
  final List<Map<String, Object?>> Function() buildItems;
  final int? dataVersion;
  final ValueListenable<int>? dataVersionListenable;
  final ValueChanged<List<Map<String, dynamic>>> restore;
  final VoidCallback? add;
  final Future<bool> Function() save;
  final bool busy;
  final bool editingHeader;
  final bool autoResume;
  final bool isUnpublished;
  final bool initiallyDirty;
  final bool forceFullSave;
  final bool skipResume;
  final VoidCallback? onDraftDiscarded;
  final Map<String, Object?>? metadata;
  final ValueChanged<Map<String, dynamic>>? restoreMetadata;
  final Future<bool> Function()? saveMetadata;
  final String revision;

  const EditorWorkspace({
    super.key,
    this.metadata,
    this.restoreMetadata,
    this.saveMetadata,
    this.revision = '',
    this.sectionTitle,
    this.itemCount,
    this.autoResume = false,
    this.isUnpublished = false,
    this.initiallyDirty = false,
    this.forceFullSave = false,
    this.skipResume = false,
    this.onDraftDiscarded,
    required this.buildItems,
    this.dataVersion,
    this.dataVersionListenable,
    required this.scope,
    required this.title,
    required this.header,
    this.child,
    this.sliver,
    this.scrollController,
    required this.restore,
    required this.add,
    required this.addLabel,
    required this.save,
    required this.busy,
    this.editingHeader = false,
  }) : assert(dataVersion != null || dataVersionListenable != null),
       assert(child != null || sliver != null);

  @override
  State<EditorWorkspace> createState() => _EditorWorkspaceState();
}

class _EditorWorkspaceState extends State<EditorWorkspace>
    with WidgetsBindingObserver {
  static final Logger _logger = Logger('EditorWorkspace');
  late final _draft = EditorDraftSession(scope: widget.scope, context: context);
  late String _baseSnapshot;
  late String _baseHash;
  late String _initialItems;
  late String _current;
  late String _currentItemsJson;
  late String _snapshotPrefix;
  int? _syncedDataVersion;
  late String _syncedRevision;
  Map<String, Object?>? _syncedMetadata;
  bool _ready = false;
  bool _closing = false;
  bool _saving = false;
  bool _leaving = false;
  bool _suppressNextAutosave = false;
  bool _dirty = false;
  bool _itemsStale = false;
  bool _metadataStale = false;

  int get _effectiveDataVersion =>
      widget.dataVersionListenable?.value ?? widget.dataVersion!;

  static String _hashSnapshot(String input) {
    int h1 = 0x811c9dc5;
    int h2 = 0x9e3779b9;
    for (int i = 0; i < input.length; i++) {
      final c = input.codeUnitAt(i);
      h1 = ((h1 ^ c) * 0x01000193) & 0xffffffff;
      h2 = ((h2 ^ (c + i)) * 0x85ebca6b) & 0xffffffff;
    }
    return 'h1:${h1.toRadixString(16).padLeft(8, '0')}${h2.toRadixString(16).padLeft(8, '0')}';
  }

  List<Map<String, Object?>> _resolveItems() => widget.buildItems();

  String _buildSnapshotPrefix() =>
      '{"revision":${jsonEncode(widget.revision)},"details":${jsonEncode(widget.metadata)},"rows":';

  String _encodeSnapshot(String itemsJson) => '$_snapshotPrefix$itemsJson}';

  void _materializeSnapshot({required bool notifyUi}) {
    if (_itemsStale) {
      _currentItemsJson = jsonEncode(_resolveItems());
      _itemsStale = false;
    }
    if (_metadataStale) {
      _snapshotPrefix = _buildSnapshotPrefix();
      _metadataStale = false;
    }
    _current = _encodeSnapshot(_currentItemsJson);
    final isDirty = _baseSnapshot != _current;
    if (_dirty != isDirty) {
      _dirty = isDirty;
      if (notifyUi && mounted) {
        setState(() {});
      }
    }
  }

  String? _materializePayload() {
    _materializeSnapshot(notifyUi: true);
    return _dirty
        ? '{"base":${jsonEncode(_baseHash)},"items":$_current}'
        : null;
  }

  void _recordSyncedInputs() {
    _syncedDataVersion = _effectiveDataVersion;
    _syncedRevision = widget.revision;
    _syncedMetadata = widget.metadata == null
        ? null
        : Map<String, Object?>.of(widget.metadata!);
  }

  void _onDataVersionChanged() {
    if (!mounted || !_ready || _closing || _saving) return;
    final wasDirty = _dirty;
    _syncSnapshot(scheduleAutosave: true);
    if (_dirty != wasDirty) {
      setState(() {});
    }
  }

  void _syncSnapshot({required bool scheduleAutosave}) {
    final effectiveVersion = _effectiveDataVersion;
    final dataVersionChanged =
        _syncedDataVersion == null || effectiveVersion != _syncedDataVersion;
    final metadataChanged =
        widget.revision != _syncedRevision ||
        !mapEquals(widget.metadata, _syncedMetadata);

    if (!dataVersionChanged && !metadataChanged) {
      if (scheduleAutosave && _suppressNextAutosave) {
        _suppressNextAutosave = false;
      }
      return;
    }

    if (dataVersionChanged) _itemsStale = true;
    if (metadataChanged) _metadataStale = true;
    _recordSyncedInputs();
    _dirty = true;

    if (scheduleAutosave) {
      if (_suppressNextAutosave) {
        _suppressNextAutosave = false;
      } else {
        _draft.scheduleLazy(_materializePayload);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _initialItems = _currentItemsJson = jsonEncode(_resolveItems());
    _snapshotPrefix = _buildSnapshotPrefix();
    _recordSyncedInputs();
    final encoded = _encodeSnapshot(_currentItemsJson);
    _current = encoded;
    _baseSnapshot = widget.initiallyDirty ? '' : encoded;
    _baseHash = _baseSnapshot.isEmpty ? '' : _hashSnapshot(_baseSnapshot);
    _dirty = _baseSnapshot != _current;
    widget.dataVersionListenable?.addListener(_onDataVersionChanged);
    WidgetsBinding.instance.addObserver(this);
    _resume();
  }

  Future<void> _resume() async {
    if (widget.skipResume) {
      _syncSnapshot(scheduleAutosave: false);
      _materializeSnapshot(notifyUi: false);
      setState(() => _ready = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_closing && _dirty) {
          _draft.flush(_materializePayload());
        }
      });
      return;
    }

    final raw = await _draft.read();
    if (!mounted) return;

    var restoredFromDraft = false;
    if (raw != null) {
      final previousBaseSnapshot = _baseSnapshot;
      final previousBaseHash = _baseHash;
      try {
        final record = jsonDecode(raw) as Map<String, dynamic>;
        final savedBase = record['base'] as String;
        final matches = savedBase == _baseHash || savedBase == _baseSnapshot;
        final _DraftRecoveryChoice? answer;
        if ((matches || widget.isUnpublished) && widget.autoResume) {
          answer = _DraftRecoveryChoice.resume;
        } else {
          answer = await showEditorChoiceModal<_DraftRecoveryChoice>(
            context,
            title: matches
                ? 'Resume unfinished changes?'
                : 'Saved version changed',
            message: matches
                ? 'Continue from your local recovery draft or discard it to start from the saved version.'
                : 'The saved template changed since this draft was created. Discard the outdated draft or leave the editor.',
            icon: matches ? Icons.restore : Icons.warning_amber_outlined,
            dismissible: false,
            options: matches
                ? const [
                    EditorChoiceOption(
                      label: 'Resume',
                      value: _DraftRecoveryChoice.resume,
                      isPrimary: true,
                    ),
                    EditorChoiceOption(
                      label: 'Discard',
                      value: _DraftRecoveryChoice.discard,
                      isDestructive: true,
                    ),
                  ]
                : const [
                    EditorChoiceOption(
                      label: 'Discard',
                      value: _DraftRecoveryChoice.discard,
                      isDestructive: true,
                    ),
                    EditorChoiceOption(
                      label: 'Leave',
                      value: _DraftRecoveryChoice.leave,
                    ),
                  ],
          );
        }
        if (!mounted) return;
        if (answer == _DraftRecoveryChoice.resume) {
          final data = record['items'] as Map<String, dynamic>;
          final rows = (data['rows'] as List).cast<Map<String, dynamic>>();
          final details = data['details'] as Map<String, dynamic>?;
          _baseHash = savedBase;
          if (!matches) {
            _baseSnapshot = '';
          }
          _suppressNextAutosave = true;
          widget.restore(rows);
          if (details != null) {
            widget.restoreMetadata?.call(details);
          }
          restoredFromDraft = true;
        } else if (answer == _DraftRecoveryChoice.discard) {
          await _draft.flush(null);
          if (!mounted) return;
          widget.onDraftDiscarded?.call();
        } else {
          if (Navigator.of(context).canPop()) Navigator.of(context).pop();
          return;
        }
      } catch (error, stackTrace) {
        _logger.warning('Failed to restore draft', error, stackTrace);
        _baseSnapshot = previousBaseSnapshot;
        _baseHash = previousBaseHash;
        _suppressNextAutosave = false;
        await _draft.flush(null);
        if (mounted) AppSnackBar.showError(context, 'Unable to restore draft.');
      }
    }

    if (!mounted) return;
    _syncSnapshot(scheduleAutosave: false);
    _materializeSnapshot(notifyUi: false);
    setState(() => _ready = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_suppressNextAutosave) {
        _suppressNextAutosave = false;
      }
      if (!restoredFromDraft &&
          raw == null &&
          widget.initiallyDirty &&
          !_closing &&
          _dirty) {
        _draft.scheduleLazy(_materializePayload);
      }
    });
  }

  @override
  void didUpdateWidget(EditorWorkspace old) {
    super.didUpdateWidget(old);
    if (old.dataVersionListenable != widget.dataVersionListenable) {
      old.dataVersionListenable?.removeListener(_onDataVersionChanged);
      widget.dataVersionListenable?.addListener(_onDataVersionChanged);
    }
    if (!_ready || _closing || _saving) return;
    _syncSnapshot(scheduleAutosave: true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && !_closing && _ready) {
      _draft.flushPending();
    }
  }

  Future<void> _leave() async {
    if (_closing || _saving || _leaving || widget.busy || !_ready) return;
    setState(() => _leaving = true);
    try {
      _materializeSnapshot(notifyUi: false);
      if (_dirty) {
        final choice = await showEditorChoiceModal<_LeaveEditorChoice>(
          context,
          title: 'Leave editor?',
          message: 'Keep a local draft to resume later, continue editing, or discard your changes.',
          icon: Icons.exit_to_app,
          dismissible: false,
          options: const [
            EditorChoiceOption(
              label: 'Keep draft and leave',
              value: _LeaveEditorChoice.keepDraft,
              isPrimary: true,
            ),
            EditorChoiceOption(
              label: 'Continue editing',
              value: _LeaveEditorChoice.continueEditing,
            ),
            EditorChoiceOption(
              label: 'Discard',
              value: _LeaveEditorChoice.discard,
              isDestructive: true,
            ),
          ],
        );
        if (!mounted ||
            choice == null ||
            choice == _LeaveEditorChoice.continueEditing) {
          return;
        }
        final flushed = await _draft.flush(
          choice == _LeaveEditorChoice.discard ? null : _materializePayload(),
        );
        if (!flushed) {
          if (mounted) {
            AppSnackBar.showError(context, 'Could not update draft.');
          }
          return;
        }
      }
      if (mounted && Navigator.of(context).canPop()) {
        _closing = true;
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted && !_closing) setState(() => _leaving = false);
    }
  }

  Future<void> _save() async {
    if (_saving || _leaving || widget.busy || !_ready) return;
    setState(() => _saving = true);
    try {
      _syncSnapshot(scheduleAutosave: false);
      _materializeSnapshot(notifyUi: false);
      final currentRowsJson = _currentItemsJson;
      if (_dirty || currentRowsJson == '[]' || widget.forceFullSave) {
        final canUseMetadataOnlySave =
            !widget.forceFullSave &&
            currentRowsJson == _initialItems &&
            widget.metadata != null &&
            widget.saveMetadata != null;
        final saveAction = canUseMetadataOnlySave
            ? widget.saveMetadata!
            : widget.save;
        if (!await saveAction()) {
          if (mounted) {
            _syncSnapshot(scheduleAutosave: false);
            _materializeSnapshot(notifyUi: false);
            if (_dirty) {
              await _draft.flush(_materializePayload());
            }
          }
          return;
        }
      }
      _closing = true;
      final cleared = await _draft.flush(null);
      if (mounted && !cleared) {
        AppSnackBar.showError(
          context,
          'Saved, but the recovery draft could not be removed.',
        );
      }
      if (mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop(true);
      } else {
        if (mounted) {
          _initialItems = _currentItemsJson = currentRowsJson;
          _snapshotPrefix = _buildSnapshotPrefix();
          _recordSyncedInputs();
          final encoded = _encodeSnapshot(currentRowsJson);
          _baseSnapshot = encoded;
          _baseHash = _hashSnapshot(encoded);
          _current = encoded;
          _itemsStale = false;
          _metadataStale = false;
          _dirty = false;
        }
        _closing = false;
      }
    } finally {
      if (mounted && !_closing) {
        _syncSnapshot(scheduleAutosave: false);
        _materializeSnapshot(notifyUi: false);
        setState(() => _saving = false);
      }
    }
  }

  @override
  void dispose() {
    widget.dataVersionListenable?.removeListener(_onDataVersionChanged);
    WidgetsBinding.instance.removeObserver(this);
    _draft.dispose();
    super.dispose();
  }

  Widget _buildDirtyCue(AppSizes sizes, AppColorsExtension colors) {
    return Row(
      children: [
        Icon(
          Icons.save_as_outlined,
          size: sizes.iconXs,
          color: colors.primaryEmphasis,
        ),
        SizedBox(width: sizes.quarterSpacing),
        Expanded(
          child: Text(
            'Unsaved changes · Draft saved locally',
            style: TextStyle(
              fontSize: sizes.smallFontSize,
              color: colors.primaryEmphasis,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSectionHeader(AppSizes sizes, AppColorsExtension colors) {
    return Row(
      children: [
        Expanded(
          child: Text(
            widget.sectionTitle!,
            style: TextStyle(
              fontSize: sizes.subtitleFontSize,
              fontWeight: FontWeight.w600,
              color: colors.textMuted,
            ),
          ),
        ),
        if (widget.itemCount != null)
          AppBadge(
            label: '${widget.itemCount}',
            color: colors.textSubtle,
            isCompact: true,
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final disabled = widget.busy || _saving || _leaving || !_ready;
    final emphasizeSave =
        _dirty || widget.forceFullSave || widget.isUnpublished;
    final useSliverBody = widget.sliver != null;

    return PopScope(
      canPop: !_dirty && !_saving && !_leaving && !widget.busy && _ready,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _leave();
      },
      child: AppScaffold(
        title: widget.title,
        onBack: _leave,
        showBackButton: true,
        scrollable: !useSliverBody,
        isEntity: true,
        actions: [
          Center(
            child: Padding(
              padding: EdgeInsets.only(right: sizes.halfPadding),
              child: emphasizeSave
                  ? AppElevatedButton(
                      label: 'Save',
                      isDense: true,
                      onPressed: disabled || widget.editingHeader
                          ? null
                          : _save,
                    )
                  : AppTextButton(
                      label: 'Save',
                      isDense: true,
                      onPressed: disabled || widget.editingHeader
                          ? null
                          : _save,
                    ),
            ),
          ),
        ],
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border(top: BorderSide(color: colors.divider, width: 1)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: sizes.viewPadding,
                vertical: sizes.halfPadding,
              ),
              child: AppElevatedButton(
                label: widget.addLabel,
                icon: Icons.add,
                fullWidth: true,
                onPressed: disabled || widget.editingHeader ? null : widget.add,
              ),
            ),
          ),
        ),
        body: useSliverBody
            ? CustomScrollView(
                controller: widget.scrollController,
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.all(sizes.viewPadding),
                    sliver: SliverMainAxisGroup(
                      slivers: [
                        SliverToBoxAdapter(
                          child: AbsorbPointer(
                            absorbing: disabled,
                            child: widget.header,
                          ),
                        ),
                        SliverToBoxAdapter(
                          child: SizedBox(height: sizes.spacing),
                        ),
                        if (_ready) ...[
                          if (_dirty) ...[
                            SliverToBoxAdapter(
                              key: const ValueKey('editor_dirty_cue'),
                              child: _buildDirtyCue(sizes, colors),
                            ),
                            SliverToBoxAdapter(
                              key: const ValueKey('editor_dirty_gap'),
                              child: SizedBox(height: sizes.halfSpacing),
                            ),
                          ],
                          if (widget.sectionTitle != null) ...[
                            SliverToBoxAdapter(
                              key: const ValueKey('editor_section_header'),
                              child: _buildSectionHeader(sizes, colors),
                            ),
                            SliverToBoxAdapter(
                              key: const ValueKey('editor_section_gap'),
                              child: SizedBox(height: sizes.halfSpacing),
                            ),
                          ],
                          SliverIgnorePointer(
                            key: const ValueKey('editor_sliver_body'),
                            ignoring: disabled,
                            sliver: widget.sliver!,
                          ),
                        ] else
                          SliverToBoxAdapter(
                            child: AppSkeleton.detailPlaceholder(),
                          ),
                      ],
                    ),
                  ),
                ],
              )
            : Padding(
                padding: EdgeInsets.all(sizes.viewPadding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AbsorbPointer(absorbing: disabled, child: widget.header),
                    SizedBox(height: sizes.spacing),
                    if (_ready) ...[
                      if (_dirty) ...[
                        _buildDirtyCue(sizes, colors),
                        SizedBox(height: sizes.halfSpacing),
                      ],
                      if (widget.sectionTitle != null) ...[
                        _buildSectionHeader(sizes, colors),
                        SizedBox(height: sizes.halfSpacing),
                      ],
                      AbsorbPointer(absorbing: disabled, child: widget.child!),
                    ] else
                      AppSkeleton.detailPlaceholder(),
                  ],
                ),
              ),
      ),
    );
  }
}
