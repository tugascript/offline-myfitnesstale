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
import 'package:go_router/go_router.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/design_system/design_system.dart';
import 'editor_choice_modal.dart';
import 'editor_draft_session.dart';
import 'editor_workspace_scope.dart';

enum _DraftRecoveryChoice { resume, discard, leave }

enum _LeaveEditorChoice { keepDraft, continueEditing, discard }

enum _Phase { loading, loadFailed, idle, leaving, saving, closing }

enum _RestoreOutcome { restored, discarded, left, failed }

class EditorWorkspace extends StatefulWidget {
  final EditorWorkspaceController? controller;
  final String scope;
  final String title;
  final String addLabel;
  final String? sectionTitle;
  final int? itemCount;
  final Widget Function(BuildContext context, bool disabled)?
  sectionTrailingBuilder;
  final Widget Function(BuildContext context, bool disabled)? bottomBarBuilder;
  final VoidCallback? onBackOverride;
  final VoidCallback? onBeforeSave;
  final Widget header;
  final Widget sliver;
  final ScrollController? scrollController;
  final List<Map<String, Object?>> Function() buildItems;
  final List<Map<String, Object?>> Function()? buildBaselineItems;
  final ValueListenable<int> dataVersion;
  final ValueChanged<List<Map<String, dynamic>>> restore;
  final VoidCallback? add;
  final Future<bool> Function() save;
  final bool busy;
  final bool editingHeader;
  final bool autoResume;
  final bool isUnpublished;
  final bool startsDirty;
  final bool skipResume;
  final VoidCallback? onDraftDiscarded;
  final Map<String, Object?>? metadata;
  final Map<String, Object?>? baselineMetadata;
  final ValueChanged<Map<String, dynamic>>? restoreMetadata;
  final Future<bool> Function()? saveMetadata;
  final String revision;

  const EditorWorkspace({
    super.key,
    this.controller,
    this.metadata,
    this.baselineMetadata,
    this.restoreMetadata,
    this.saveMetadata,
    this.revision = '',
    this.sectionTitle,
    this.itemCount,
    this.sectionTrailingBuilder,
    this.bottomBarBuilder,
    this.onBackOverride,
    this.onBeforeSave,
    this.autoResume = false,
    this.isUnpublished = false,
    this.startsDirty = false,
    this.skipResume = false,
    this.onDraftDiscarded,
    required this.buildItems,
    this.buildBaselineItems,
    required this.dataVersion,
    required this.scope,
    required this.title,
    required this.header,
    required this.sliver,
    this.scrollController,
    required this.restore,
    required this.add,
    required this.addLabel,
    required this.save,
    required this.busy,
    this.editingHeader = false,
  });

  @override
  State<EditorWorkspace> createState() => _EditorWorkspaceState();
}

class _EditorWorkspaceState extends State<EditorWorkspace>
    with WidgetsBindingObserver
    implements EditorWorkspaceHomeBridge {
  static final Logger _logger = Logger('EditorWorkspace');
  late final EditorDraftSession _draft = EditorDraftSession(
    scope: widget.scope,
    context: context,
    onStatusChanged: () {
      if (!mounted) return;
      if (_lastWriteFailure != _draft.hasWriteFailure ||
          _lastCanPop != _canPop) {
        setState(() {});
      }
    },
  );
  bool _lastWriteFailure = false;
  bool _lastCanPop = true;

  bool get _canPop =>
      widget.onBackOverride == null &&
      ((!_dirty &&
              !_draft.hasPending &&
              !widget.busy &&
              !widget.editingHeader &&
              _interactive) ||
          _phase == _Phase.loadFailed);

  @override
  bool get isMounted => mounted && !_disposing;

  @override
  bool get isInteractive =>
      isMounted && _interactive && !widget.busy && !widget.editingHeader;

  @override
  bool get isDirtyOrPending =>
      _dirty ||
      _draft.hasPending ||
      _draft.hasWriteFailure ||
      _itemsStale ||
      _metadataStale;

  @override
  Future<void> leaveToHome(BuildContext dialogContext) =>
      _leave(goHome: true, dialogContext: dialogContext);

  @override
  Future<bool> flushDraftForHome(BuildContext feedbackContext) async {
    if (!isInteractive) return false;
    final hadPending = _draft.hasPending;
    _draft.cancelPending();
    setState(() => _phase = _Phase.leaving);
    try {
      _syncSnapshot(scheduleAutosave: false);
      _materializeSnapshot(notifyUi: false);
      final flushed = await _draft.flush(
        _materializePayload(),
        retryOnFailure: true,
      );
      if (flushed) {
        _phase = _Phase.closing;
        return true;
      }
      if (hadPending || _dirty) {
        _draft.scheduleLazy(_materializePayload);
      }
      if (feedbackContext.mounted) {
        AppSnackBar.showError(feedbackContext, 'Could not update draft.');
      } else if (mounted) {
        AppSnackBar.showError(context, 'Could not update draft.');
      }
      return false;
    } finally {
      if (mounted && _phase != _Phase.closing) {
        setState(() => _phase = _Phase.idle);
      }
    }
  }

  @override
  Future<bool> discardDraftForHome(BuildContext feedbackContext) async {
    if (!isInteractive) return false;
    final hadPending = _draft.hasPending;
    _draft.cancelPending();
    setState(() => _phase = _Phase.leaving);
    try {
      final cleared = await _draft.flush(null, retryOnFailure: false);
      if (cleared) {
        _phase = _Phase.closing;
        return true;
      }
      if (hadPending || _dirty) {
        _draft.scheduleLazy(_materializePayload);
      }
      if (feedbackContext.mounted) {
        AppSnackBar.showError(feedbackContext, 'Could not update draft.');
      } else if (mounted) {
        AppSnackBar.showError(context, 'Could not update draft.');
      }
      return false;
    } finally {
      if (mounted && _phase != _Phase.closing) {
        setState(() => _phase = _Phase.idle);
      }
    }
  }

  late String _baseSnapshot;
  late String _baseHash;
  String? _legacyBaseSnapshot;
  String? _legacyBaseHash;
  late String _initialItems;
  late String _current;
  late String _currentItemsJson;
  late String _snapshotPrefix;
  int? _syncedDataVersion;
  late String _syncedRevision;
  Map<String, Object?>? _syncedMetadata;
  Map<String, Object?>? _syncedBaselineMetadata;
  _Phase _phase = _Phase.loading;
  bool _suppressNextAutosave = false;
  bool _dirty = false;
  bool _disposing = false;
  bool _itemsStale = false;
  bool _metadataStale = false;

  bool get _interactive => _phase == _Phase.idle;
  bool get _ready => _phase != _Phase.loading && _phase != _Phase.loadFailed;

  int get _effectiveDataVersion => widget.dataVersion.value;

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

  String _buildSnapshotPrefix() {
    final baseDetailsPart = widget.baselineMetadata == null
        ? ''
        : ',"baseDetails":${jsonEncode(widget.baselineMetadata)}';
    return '{"revision":${jsonEncode(widget.revision)}$baseDetailsPart,"details":${jsonEncode(widget.metadata)},"rows":';
  }

  String _encodeSnapshot(String itemsJson) => '$_snapshotPrefix$itemsJson}';

  String _buildBaselineSnapshot(String baselineItemsJson) {
    if (widget.baselineMetadata == null) {
      return _encodeSnapshot(baselineItemsJson);
    }
    return '{"revision":${jsonEncode(widget.revision)},"baseDetails":${jsonEncode(widget.baselineMetadata)},"details":null,"rows":$baselineItemsJson}';
  }

  void _materializeSnapshot({required bool notifyUi}) {
    if (!_itemsStale && !_metadataStale) {
      return;
    }
    if (_itemsStale) {
      _currentItemsJson = jsonEncode(_resolveItems());
      _itemsStale = false;
    }
    if (_metadataStale) {
      _snapshotPrefix = _buildSnapshotPrefix();
      _metadataStale = false;
    }
    _current = _encodeSnapshot(_currentItemsJson);
    final isDirty = _forceFullSave || _baseSnapshot != _current;
    if (_dirty != isDirty) {
      _dirty = isDirty;
      if (notifyUi && !_disposing && mounted) {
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

  void _recordSyncedInputs({bool includeMetadata = true}) {
    _syncedDataVersion = _effectiveDataVersion;
    if (!includeMetadata) return;
    _syncedRevision = widget.revision;
    _syncedMetadata = widget.metadata == null
        ? null
        : Map<String, Object?>.of(widget.metadata!);
    _syncedBaselineMetadata = widget.baselineMetadata == null
        ? null
        : Map<String, Object?>.of(widget.baselineMetadata!);
  }

  void _exitEditor({bool goHome = false}) {
    if (goHome) {
      _phase = _Phase.closing;
      AppScaffold.navigateHome(context);
      return;
    }
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      _phase = _Phase.closing;
      navigator.pop();
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      _phase = _Phase.closing;
      router.go('/');
      return;
    }
    if (mounted && _phase == _Phase.loading) {
      setState(() => _phase = _Phase.idle);
    }
  }

  void _onDataVersionChanged() {
    if (!mounted || !_interactive) {
      return;
    }
    final wasDirty = _dirty;
    _syncSnapshot(scheduleAutosave: true);
    if (_dirty != wasDirty) {
      setState(() {});
    }
  }

  static bool _deepEquals(Object? a, Object? b) {
    if (identical(a, b)) return true;
    if (a is Map && b is Map) {
      if (a.length != b.length) return false;
      for (final entry in a.entries) {
        if (!b.containsKey(entry.key) ||
            !_deepEquals(entry.value, b[entry.key])) {
          return false;
        }
      }
      return true;
    }
    if (a is List && b is List) {
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (!_deepEquals(a[i], b[i])) return false;
      }
      return true;
    }
    return a == b;
  }

  void _syncSnapshot({required bool scheduleAutosave}) {
    final effectiveVersion = _effectiveDataVersion;
    final dataVersionChanged =
        _syncedDataVersion == null || effectiveVersion != _syncedDataVersion;
    final metadataChanged =
        widget.revision != _syncedRevision ||
        !_deepEquals(widget.metadata, _syncedMetadata) ||
        !_deepEquals(widget.baselineMetadata, _syncedBaselineMetadata);

    if (!dataVersionChanged && !metadataChanged) {
      if (scheduleAutosave && _suppressNextAutosave) {
        _suppressNextAutosave = false;
      }
      return;
    }

    if (dataVersionChanged) _itemsStale = true;
    if (metadataChanged) _metadataStale = true;
    _recordSyncedInputs(includeMetadata: metadataChanged);
    _dirty = true;

    if (scheduleAutosave) {
      if (_suppressNextAutosave) {
        _suppressNextAutosave = false;
      } else {
        _draft.scheduleLazy(_materializePayload);
      }
    }
  }

  late bool _forceFullSave;

  @override
  void initState() {
    super.initState();
    _forceFullSave = widget.startsDirty;
    _initialItems = _currentItemsJson = jsonEncode(_resolveItems());
    final baselineItemsJson = widget.buildBaselineItems != null
        ? jsonEncode(widget.buildBaselineItems!())
        : _currentItemsJson;
    _snapshotPrefix = _buildSnapshotPrefix();
    _recordSyncedInputs();
    _current = _encodeSnapshot(_currentItemsJson);
    _baseSnapshot = _buildBaselineSnapshot(baselineItemsJson);
    _baseHash = _hashSnapshot(_baseSnapshot);
    final baseMeta = widget.baselineMetadata;
    if (baseMeta != null && baseMeta.containsKey('picture')) {
      final legacyMeta = Map<String, Object?>.of(baseMeta)..remove('picture');
      final legacySnap =
          '{"revision":${jsonEncode(widget.revision)},"baseDetails":${jsonEncode(legacyMeta)},"details":null,"rows":$baselineItemsJson}';
      _legacyBaseSnapshot = legacySnap;
      _legacyBaseHash = _hashSnapshot(legacySnap);
    }
    _dirty = _forceFullSave || _baseSnapshot != _current;
    widget.controller?.attach(this);
    widget.dataVersion.addListener(_onDataVersionChanged);
    WidgetsBinding.instance.addObserver(this);
    _resume();
  }

  Future<_DraftRecoveryChoice?> _promptDraftRecovery(bool matches) {
    if ((matches || widget.isUnpublished) && widget.autoResume) {
      return Future.value(_DraftRecoveryChoice.resume);
    }
    return showEditorChoiceModal<_DraftRecoveryChoice>(
      context,
      title: matches ? 'Resume unfinished changes?' : 'Saved version changed',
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

  Future<void> _resume() async {
    if (widget.skipResume) {
      _syncSnapshot(scheduleAutosave: false);
      _materializeSnapshot(notifyUi: false);
      if (!mounted) return;
      setState(() => _phase = _Phase.idle);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _interactive && _dirty) {
          _draft.flush(_materializePayload());
        }
      });
      return;
    }

    final readResult = await _draft.tryRead();
    if (!mounted) return;
    if (!readResult.ok) {
      setState(() => _phase = _Phase.loadFailed);
      AppSnackBar.showError(context, 'Could not load local draft.');
      return;
    }
    final raw = readResult.payload;

    var restoredFromDraft = false;
    if (raw != null) {
      final outcome = await _restoreFromRecord(raw);
      if (!mounted) return;
      if (outcome == _RestoreOutcome.left) {
        _exitEditor();
        return;
      }
      restoredFromDraft = outcome == _RestoreOutcome.restored;
    }

    if (!mounted) return;
    _syncSnapshot(scheduleAutosave: false);
    _materializeSnapshot(notifyUi: false);
    setState(() => _phase = _Phase.idle);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_suppressNextAutosave) {
        _suppressNextAutosave = false;
      }
      if (!restoredFromDraft &&
          raw == null &&
          widget.startsDirty &&
          _interactive &&
          _dirty) {
        _draft.scheduleLazy(_materializePayload);
      }
    });
  }

  Future<_RestoreOutcome> _restoreFromRecord(String raw) async {
    final previousBaseSnapshot = _baseSnapshot;
    final previousBaseHash = _baseHash;
    final String savedBase;
    final List<Map<String, dynamic>> rows;
    final Map<String, dynamic>? details;
    try {
      final record = jsonDecode(raw) as Map<String, dynamic>;
      savedBase = record['base'] as String;
      final data = record['items'] as Map<String, dynamic>;
      rows = (data['rows'] as List).cast<Map<String, dynamic>>();
      details = data['details'] as Map<String, dynamic>?;
    } catch (error, stackTrace) {
      _logger.warning('Failed to parse draft record', error, stackTrace);
      await _draft.flush(null);
      if (mounted) AppSnackBar.showError(context, 'Unable to restore draft.');
      return _RestoreOutcome.failed;
    }

    try {
      final matches =
          savedBase == _baseHash ||
          savedBase == _baseSnapshot ||
          (_legacyBaseHash != null && savedBase == _legacyBaseHash) ||
          (_legacyBaseSnapshot != null && savedBase == _legacyBaseSnapshot);
      final answer = await _promptDraftRecovery(matches);
      if (!mounted) return _RestoreOutcome.failed;
      if (answer == _DraftRecoveryChoice.resume) {
        widget.restore(rows);
        if (details != null) {
          widget.restoreMetadata?.call(details);
        }
        if (!matches) {
          _baseHash = savedBase;
          _baseSnapshot = '';
        }
        _suppressNextAutosave = true;
        return _RestoreOutcome.restored;
      }
      if (answer == _DraftRecoveryChoice.discard) {
        await _draft.flush(null);
        if (!mounted) return _RestoreOutcome.failed;
        widget.onDraftDiscarded?.call();
        return _RestoreOutcome.discarded;
      }
      return _RestoreOutcome.left;
    } catch (error, stackTrace) {
      _logger.warning('Failed to restore draft', error, stackTrace);
      _baseSnapshot = previousBaseSnapshot;
      _baseHash = previousBaseHash;
      _suppressNextAutosave = false;
      if (mounted) AppSnackBar.showError(context, 'Unable to restore draft.');
      return _RestoreOutcome.failed;
    }
  }

  @override
  void didUpdateWidget(EditorWorkspace old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller?.detach(this);
      widget.controller?.attach(this);
    }
    if (old.dataVersion != widget.dataVersion) {
      old.dataVersion.removeListener(_onDataVersionChanged);
      widget.dataVersion.addListener(_onDataVersionChanged);
    }
    if (!_interactive) return;
    _syncSnapshot(scheduleAutosave: true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _interactive) {
      _draft.flushPending();
    }
  }

  Future<_LeaveEditorChoice?> _promptLeaveChoice({
    required bool goHome,
    BuildContext? dialogContext,
  }) {
    final effectiveContext = (dialogContext != null && dialogContext.mounted)
        ? dialogContext
        : context;
    return showEditorChoiceModal<_LeaveEditorChoice>(
      effectiveContext,
      title: goHome ? 'Go to Home?' : 'Leave editor?',
      message: goHome
          ? 'Keep a local draft to resume later, continue editing, or discard your changes.'
          : 'Keep a local draft to resume later, continue editing, or discard your changes.',
      icon: goHome ? Icons.home_outlined : Icons.exit_to_app,
      dismissible: false,
      options: [
        EditorChoiceOption(
          label: goHome ? 'Keep draft & go Home' : 'Keep draft and leave',
          value: _LeaveEditorChoice.keepDraft,
          isPrimary: true,
        ),
        const EditorChoiceOption(
          label: 'Continue editing',
          value: _LeaveEditorChoice.continueEditing,
        ),
        const EditorChoiceOption(
          label: 'Discard',
          value: _LeaveEditorChoice.discard,
          isDestructive: true,
        ),
      ],
    );
  }

  void _retryResume() {
    if (_phase != _Phase.loadFailed) return;
    setState(() => _phase = _Phase.loading);
    _resume();
  }

  Future<void> _leave({
    bool goHome = false,
    BuildContext? dialogContext,
  }) async {
    if (_phase == _Phase.loadFailed) {
      _exitEditor(goHome: goHome);
      return;
    }
    if (!_interactive || widget.busy || widget.editingHeader) return;
    final hadPending = _draft.hasPending;
    _draft.cancelPending();
    setState(() => _phase = _Phase.leaving);
    try {
      _syncSnapshot(scheduleAutosave: false);
      _materializeSnapshot(notifyUi: false);
      if (_dirty) {
        final choice = await _promptLeaveChoice(
          goHome: goHome,
          dialogContext: dialogContext,
        );
        if (!mounted) return;
        if (choice == null || choice == _LeaveEditorChoice.continueEditing) {
          if (hadPending || _draft.hasPending) {
            _draft.scheduleLazy(_materializePayload);
          }
          return;
        }
        final isDiscard = choice == _LeaveEditorChoice.discard;
        final flushed = await _draft.flush(
          isDiscard ? null : _materializePayload(),
          retryOnFailure: !isDiscard,
        );
        if (!flushed) {
          if (isDiscard && (hadPending || _dirty)) {
            _draft.scheduleLazy(_materializePayload);
          }
          if (dialogContext != null && dialogContext.mounted) {
            AppSnackBar.showError(dialogContext, 'Could not update draft.');
          } else if (mounted) {
            AppSnackBar.showError(context, 'Could not update draft.');
          }
          return;
        }
      } else if (hadPending) {
        final cleared = await _draft.flush(null);
        if (!cleared) {
          if (dialogContext != null && dialogContext.mounted) {
            AppSnackBar.showError(dialogContext, 'Could not update draft.');
          } else if (mounted) {
            AppSnackBar.showError(context, 'Could not update draft.');
          }
          return;
        }
      }
      if (mounted) {
        _exitEditor(goHome: goHome);
      }
    } finally {
      if (mounted && _phase != _Phase.closing) {
        setState(() => _phase = _Phase.idle);
      }
    }
  }

  Future<void> _save() async {
    if (!_interactive || widget.busy) return;
    widget.onBeforeSave?.call();
    _draft.cancelPending();
    setState(() => _phase = _Phase.saving);
    try {
      _syncSnapshot(scheduleAutosave: false);
      _materializeSnapshot(notifyUi: false);
      final currentRowsJson = _currentItemsJson;
      final saved = await _persist(currentRowsJson);
      if (!saved) return;
      await _afterSaved(currentRowsJson);
    } finally {
      if (mounted && _phase != _Phase.closing) {
        _syncSnapshot(scheduleAutosave: false);
        _materializeSnapshot(notifyUi: false);
        setState(() => _phase = _Phase.idle);
      }
    }
  }

  Future<bool> _persist(String currentRowsJson) async {
    if (!(_dirty || currentRowsJson == '[]')) {
      return true;
    }
    final canUseMetadataOnlySave =
        !_forceFullSave &&
        currentRowsJson == _initialItems &&
        widget.metadata != null &&
        widget.saveMetadata != null;
    final saveAction = canUseMetadataOnlySave
        ? widget.saveMetadata!
        : widget.save;
    if (await saveAction()) return true;
    if (mounted) {
      _syncSnapshot(scheduleAutosave: false);
      _materializeSnapshot(notifyUi: false);
      if (_dirty) {
        await _draft.flush(_materializePayload());
      }
    }
    return false;
  }

  Future<void> _afterSaved(String currentRowsJson) async {
    _phase = _Phase.closing;
    final cleared = await _draft.flush(null);
    if (mounted && !cleared) {
      AppSnackBar.showError(
        context,
        'Saved, but the recovery draft could not be removed.',
      );
    }
    if (!mounted) return;
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(true);
      return;
    }
    _forceFullSave = false;
    _initialItems = _currentItemsJson = currentRowsJson;
    _snapshotPrefix = _buildSnapshotPrefix();
    _recordSyncedInputs();
    final encoded = _encodeSnapshot(currentRowsJson);
    _baseSnapshot = encoded;
    _baseHash = _hashSnapshot(_baseSnapshot);
    _current = encoded;
    _itemsStale = false;
    _metadataStale = false;
    _dirty = false;
    _phase = _Phase.idle;
  }

  @override
  void dispose() {
    _disposing = true;
    widget.controller?.detach(this);
    widget.dataVersion.removeListener(_onDataVersionChanged);
    WidgetsBinding.instance.removeObserver(this);
    _draft.dispose();
    super.dispose();
  }

  Widget _buildDirtyCue(AppSizes sizes, AppColorsExtension colors) {
    final failed = _draft.hasWriteFailure;
    final color = failed ? colors.danger : colors.primaryEmphasis;
    final icon = failed ? Icons.sync_problem_outlined : Icons.save_as_outlined;
    final label = !_dirty && failed
        ? 'Local draft could not be removed'
        : failed
        ? 'Unsaved changes · Local draft failed to save'
        : 'Unsaved changes · Draft saved locally';
    return Row(
      children: [
        Icon(icon, size: sizes.iconXs, color: color),
        SizedBox(width: sizes.quarterSpacing),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: sizes.smallFontSize,
              color: color,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSectionHeader(
    BuildContext context,
    AppSizes sizes,
    AppColorsExtension colors,
    bool effectiveDisabled,
  ) {
    final trailingAction = widget.sectionTrailingBuilder?.call(
      context,
      effectiveDisabled,
    );
    Widget? trailing;
    if (widget.itemCount != null && trailingAction != null) {
      trailing = Wrap(
        spacing: sizes.quarterSpacing,
        runSpacing: sizes.quarterSpacing,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.end,
        children: [
          AppBadge(
            label: '${widget.itemCount}',
            color: colors.textSubtle,
            isCompact: true,
          ),
          trailingAction,
        ],
      );
    } else if (widget.itemCount != null) {
      trailing = AppBadge(
        label: '${widget.itemCount}',
        color: colors.textSubtle,
        isCompact: true,
      );
    } else {
      trailing = trailingAction;
    }

    return AppFormSectionHeader(
      title: widget.sectionTitle!,
      trailing: trailing,
    );
  }

  Widget _buildSaveAction(
    AppSizes sizes,
    AppColorsExtension colors,
    bool emphasizeSave,
    bool disabled,
  ) {
    final onPressed = disabled || widget.editingHeader ? null : _save;
    return Center(
      child: Padding(
        padding: EdgeInsets.only(right: sizes.halfPadding),
        child: AppTextButton(
          label: 'Save',
          isDense: true,
          fontWeight: emphasizeSave ? FontWeight.w700 : FontWeight.w500,
          color: emphasizeSave ? colors.primaryEmphasis : colors.textPrimary,
          onPressed: onPressed,
        ),
      ),
    );
  }

  Widget _buildBottomAddBar(
    AppSizes sizes,
    AppColorsExtension colors,
    bool disabled,
  ) {
    return DecoratedBox(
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
    );
  }

  Widget _buildSliverBody(
    AppSizes sizes,
    AppColorsExtension colors,
    bool disabled,
    bool effectiveDisabled,
  ) {
    return CustomScrollView(
      controller: widget.scrollController,
      slivers: [
        SliverPadding(
          padding: EdgeInsets.all(sizes.viewPadding),
          sliver: SliverMainAxisGroup(
            slivers: [
              SliverToBoxAdapter(
                child: AbsorbPointer(absorbing: disabled, child: widget.header),
              ),
              SliverToBoxAdapter(child: SizedBox(height: sizes.spacing)),
              if (_ready) ...[
                if (_dirty || _draft.hasWriteFailure) ...[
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
                    child: _buildSectionHeader(
                      context,
                      sizes,
                      colors,
                      effectiveDisabled,
                    ),
                  ),
                  SliverToBoxAdapter(
                    key: const ValueKey('editor_section_gap'),
                    child: SizedBox(height: sizes.halfSpacing),
                  ),
                ],
                SliverIgnorePointer(
                  key: const ValueKey('editor_sliver_body'),
                  ignoring: effectiveDisabled,
                  sliver: widget.sliver,
                ),
              ] else if (_phase == _Phase.loadFailed)
                SliverToBoxAdapter(
                  child: AppCard(
                    fullWidth: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Could not load local draft',
                          style: TextStyle(
                            fontSize: sizes.subtitleFontSize,
                            fontWeight: FontWeight.w600,
                            color: colors.textPrimary,
                          ),
                        ),
                        SizedBox(height: sizes.quarterSpacing),
                        Text(
                          'Editing is paused to avoid overwriting unfinished local changes.',
                          style: TextStyle(
                            fontSize: sizes.smallFontSize,
                            color: colors.textMuted,
                          ),
                        ),
                        SizedBox(height: sizes.spacing),
                        AppElevatedButton(
                          label: 'Retry',
                          icon: Icons.refresh,
                          fullWidth: true,
                          onPressed: _retryResume,
                        ),
                      ],
                    ),
                  ),
                )
              else
                SliverToBoxAdapter(
                  child: AppSkeleton.detailPlaceholder(scrollable: false),
                ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final disabled = widget.busy || !_interactive;
    final effectiveDisabled = disabled || widget.editingHeader;
    final emphasizeSave = _dirty || widget.startsDirty || widget.isUnpublished;
    _lastWriteFailure = _draft.hasWriteFailure;
    _lastCanPop = _canPop;

    final bottomBar = widget.bottomBarBuilder != null
        ? DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surface,
              border: Border(top: BorderSide(color: colors.divider, width: 1)),
            ),
            child: SafeArea(
              top: false,
              child: widget.bottomBarBuilder!(context, effectiveDisabled),
            ),
          )
        : _buildBottomAddBar(sizes, colors, disabled);

    return EditorWorkspaceScope(
      bridge: this,
      hasDirtyNestedAncestor: false,
      child: PopScope(
        canPop: _lastCanPop,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) return;
          final backOverride = widget.onBackOverride;
          if (backOverride != null) {
            backOverride();
            return;
          }
          _leave();
        },
        child: AppScaffold(
          title: widget.title,
          onBack: widget.onBackOverride ?? _leave,
          onHome: () => _leave(goHome: true),
          homeEnabled: !effectiveDisabled || _phase == _Phase.loadFailed,
          showBackButton: true,
          scrollable: false,
          isEntity: true,
          actions: [_buildSaveAction(sizes, colors, emphasizeSave, disabled)],
          bottomNavigationBar: bottomBar,
          body: _buildSliverBody(sizes, colors, disabled, effectiveDisabled),
        ),
      ),
    );
  }
}
