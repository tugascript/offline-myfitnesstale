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

import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../core/design_system/design_system.dart';
import 'editor_choice_modal.dart';
import 'editor_draft_session.dart';

enum _DraftReentryChoice { resume, discard, leave }

enum _DraftLeaveChoice { keepAndLeave, continueEditing, discard }

enum _DraftLifecycle {
  loading,
  readFailed,
  reentryDiscardFailed,
  editing,
  submitting,
  cleanupPending,
  completed,
}

const String _publishedTombstonePayload = '{"v":1,"published":true}';
const String _cleanupPendingMessage =
    'Saved, but could not clear the local draft. Retry cleanup to continue.';

/// Reusable full-screen single-form editor shell backed by [EditorDraftSession].
///
/// Uses the canonical draft envelope required by
/// `EditorDraftRepository.listUnpublishedDrafts`:
/// `{"v": 1, "base": <fingerprint>, "items": {"details": ..., "form": ...}}`.
class DraftFormScaffold extends StatefulWidget {
  final String title;
  final String scope;
  final bool isNew;
  final String baseFingerprint;
  final Set<String> legacyBaseFingerprints;
  final int formVersion;
  final bool isBusy;
  final bool isDirty;
  final String? errorMessage;
  final String? Function() encodeDraft;
  final bool Function(Map<String, dynamic> formJson) onRestoreDraft;
  final Future<bool> Function() onSave;
  final VoidCallback? onDraftCleared;
  final bool consumesDraftInSave;
  final Widget child;

  const DraftFormScaffold({
    super.key,
    required this.title,
    required this.scope,
    required this.isNew,
    required this.baseFingerprint,
    this.legacyBaseFingerprints = const {},
    required this.formVersion,
    required this.isBusy,
    required this.isDirty,
    this.errorMessage,
    required this.encodeDraft,
    required this.onRestoreDraft,
    required this.onSave,
    this.onDraftCleared,
    this.consumesDraftInSave = false,
    required this.child,
  });

  @override
  State<DraftFormScaffold> createState() => _DraftFormScaffoldState();
}

class _DraftFormScaffoldState extends State<DraftFormScaffold>
    with WidgetsBindingObserver {
  late final EditorDraftSession _draft = EditorDraftSession(
    scope: widget.scope,
    context: context,
    onStatusChanged: _onDraftStatusChanged,
  );
  _DraftLifecycle _lifecycle = _DraftLifecycle.loading;
  bool _isActionInFlight = false;
  bool _allowPop = false;
  bool _isHandlingPop = false;
  bool _draftRecovered = false;
  bool _needsInitialDirtySync = false;
  String? _draftErrorMessage;
  bool _disposed = false;

  bool get _isUnavailable =>
      _lifecycle == _DraftLifecycle.loading ||
      _lifecycle == _DraftLifecycle.readFailed ||
      _lifecycle == _DraftLifecycle.reentryDiscardFailed;

  bool get _isEditable => _lifecycle == _DraftLifecycle.editing;

  bool get _isBusy =>
      widget.isBusy ||
      _lifecycle == _DraftLifecycle.submitting ||
      _isActionInFlight;

  bool get _canPopDirectly =>
      _allowPop ||
      _lifecycle == _DraftLifecycle.completed ||
      (_isUnavailable && !_isActionInFlight) ||
      (_isEditable &&
          !widget.isDirty &&
          !_isBusy &&
          !_draft.isWriting &&
          !_draft.hasWriteFailure);

  void _onDraftStatusChanged() {
    if (mounted && !_disposed) {
      setState(() {});
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_checkExistingDraft());
      }
    });
  }

  @override
  void didUpdateWidget(covariant DraftFormScaffold oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isEditable) return;
    if (widget.formVersion != oldWidget.formVersion ||
        widget.isDirty != oldWidget.isDirty) {
      if (widget.isDirty) {
        _needsInitialDirtySync = false;
        _draft.scheduleLazy(widget.encodeDraft);
      } else {
        _needsInitialDirtySync = false;
        _draft.cancelPending();
        if (_draftRecovered) _draftRecovered = false;
        unawaited(_draft.flush(null, retryOnFailure: false));
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      if (widget.isDirty && _isEditable) {
        unawaited(_draft.flushPending());
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_draft.dispose());
    super.dispose();
  }

  bool _isPublishedTombstone(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> &&
          decoded['v'] == 1 &&
          decoded['published'] == true;
    } catch (_) {
      return false;
    }
  }

  ({Object? base, Map<String, dynamic> formJson})? _parseDraftEnvelope(
    String raw,
  ) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic> || decoded['v'] != 1) return null;
      final items = decoded['items'];
      if (items is! Map<String, dynamic>) return null;
      final formJson = items['form'];
      if (formJson is! Map<String, dynamic>) return null;
      return (base: decoded['base'], formJson: formJson);
    } catch (_) {
      return null;
    }
  }

  Future<_DraftReentryChoice?> _promptReentryChoice(bool matchesBase) {
    return showEditorChoiceModal<_DraftReentryChoice>(
      context,
      title: 'Unsaved draft found',
      message: matchesBase
          ? 'Resume your saved changes or discard them?'
          : 'This item changed since your draft was saved.',
      icon: Icons.restore,
      dismissible: false,
      options: matchesBase
          ? const [
              EditorChoiceOption(
                label: 'Resume',
                value: _DraftReentryChoice.resume,
                isPrimary: true,
              ),
              EditorChoiceOption(
                label: 'Discard',
                value: _DraftReentryChoice.discard,
                isDestructive: true,
              ),
            ]
          : const [
              EditorChoiceOption(
                label: 'Discard',
                value: _DraftReentryChoice.discard,
                isDestructive: true,
              ),
              EditorChoiceOption(
                label: 'Leave',
                value: _DraftReentryChoice.leave,
              ),
            ],
    );
  }

  Future<void> _retryDraftRead() async {
    if (_lifecycle != _DraftLifecycle.readFailed || _isBusy) return;
    setState(() {
      _lifecycle = _DraftLifecycle.loading;
      _draftErrorMessage = null;
    });
    await _checkExistingDraft();
  }

  Future<void> _retryReentryDiscard() async {
    if (_lifecycle != _DraftLifecycle.reentryDiscardFailed || _isBusy) return;
    setState(() {
      _isActionInFlight = true;
      _draftErrorMessage = null;
    });
    try {
      final cleared = await _draft.flush(null, retryOnFailure: false);
      if (!mounted || _disposed) return;
      if (!cleared) {
        setState(() {
          _lifecycle = _DraftLifecycle.reentryDiscardFailed;
          _isActionInFlight = false;
          _draftErrorMessage =
              'Could not discard local draft. Please try again.';
        });
        return;
      }
      setState(() {
        _lifecycle = _DraftLifecycle.editing;
        _isActionInFlight = false;
        _draftErrorMessage = null;
      });
      widget.onDraftCleared?.call();
    } catch (_) {
      if (!mounted || _disposed) return;
      setState(() {
        _lifecycle = _DraftLifecycle.reentryDiscardFailed;
        _isActionInFlight = false;
        _draftErrorMessage = 'Could not discard local draft. Please try again.';
      });
    }
  }

  Future<void> _runPostSaveCleanup() async {
    final cleared = await _draft.flush(null, retryOnFailure: false);
    if (!mounted || _disposed) return;
    if (!cleared) {
      if (_lifecycle != _DraftLifecycle.cleanupPending) {
        await _draft.flush(_publishedTombstonePayload, retryOnFailure: false);
        if (!mounted || _disposed) return;
      }
      setState(() {
        _lifecycle = _DraftLifecycle.cleanupPending;
        _isActionInFlight = false;
        _draftErrorMessage = _cleanupPendingMessage;
      });
      return;
    }
    setState(() {
      _lifecycle = _DraftLifecycle.completed;
      _isActionInFlight = false;
      _draftErrorMessage = null;
      _allowPop = true;
    });
    widget.onDraftCleared?.call();
  }

  Future<void> _retryPostSaveCleanup() async {
    if (_lifecycle != _DraftLifecycle.cleanupPending || _isBusy) return;
    setState(() {
      _isActionInFlight = true;
      _draftErrorMessage = null;
    });
    await _runPostSaveCleanup();
  }

  Future<void> _checkExistingDraft() async {
    final result = await _draft.tryRead();
    if (!mounted || _disposed) return;

    if (!result.ok) {
      setState(() {
        _lifecycle = _DraftLifecycle.readFailed;
        _draftErrorMessage = 'Could not load local draft. Editing is paused so existing draft data is not overwritten.';
      });
      return;
    }

    final raw = result.payload;
    if (raw == null || raw.isEmpty) {
      setState(() {
        _lifecycle = _DraftLifecycle.editing;
        _needsInitialDirtySync = widget.isDirty;
        _draftErrorMessage = null;
      });
      return;
    }

    if (_isPublishedTombstone(raw)) {
      setState(() {
        _lifecycle = _DraftLifecycle.cleanupPending;
        _draftErrorMessage = _cleanupPendingMessage;
      });
      return;
    }

    final envelope = _parseDraftEnvelope(raw);
    if (envelope == null) {
      final cleared = await _draft.flush(null, retryOnFailure: false);
      if (!mounted || _disposed) return;
      if (!cleared) {
        setState(() {
          _lifecycle = _DraftLifecycle.readFailed;
          _draftErrorMessage =
              'Could not clear corrupted local draft. Editing is paused.';
        });
        return;
      }
      setState(() {
        _lifecycle = _DraftLifecycle.editing;
        _needsInitialDirtySync = widget.isDirty;
        _draftErrorMessage = null;
      });
      return;
    }

    if (widget.isNew) {
      final restored = widget.onRestoreDraft(envelope.formJson);
      if (!restored) {
        final cleared = await _draft.flush(null, retryOnFailure: false);
        if (!mounted || _disposed) return;
        if (!cleared) {
          setState(() {
            _lifecycle = _DraftLifecycle.readFailed;
            _draftErrorMessage =
                'Could not clear corrupted local draft. Editing is paused.';
          });
          return;
        }
      }
      if (!mounted || _disposed) return;
      setState(() {
        _lifecycle = _DraftLifecycle.editing;
        _draftRecovered = restored;
        _draftErrorMessage = null;
      });
      return;
    }

    final choice = await _promptReentryChoice(
      envelope.base == widget.baseFingerprint ||
          widget.legacyBaseFingerprints.contains(envelope.base),
    );
    if (!mounted || _disposed) return;
    switch (choice) {
      case _DraftReentryChoice.resume:
        final restored = widget.onRestoreDraft(envelope.formJson);
        if (!restored) {
          final cleared = await _draft.flush(null, retryOnFailure: false);
          if (!mounted || _disposed) return;
          if (!cleared) {
            setState(() {
              _lifecycle = _DraftLifecycle.readFailed;
              _draftErrorMessage =
                  'Could not clear corrupted local draft. Editing is paused.';
            });
            return;
          }
        }
        setState(() {
          _lifecycle = _DraftLifecycle.editing;
          _draftRecovered = restored;
          _draftErrorMessage = null;
        });
      case _DraftReentryChoice.discard:
        final cleared = await _draft.flush(null, retryOnFailure: false);
        if (!mounted || _disposed) return;
        if (!cleared) {
          setState(() {
            _lifecycle = _DraftLifecycle.reentryDiscardFailed;
            _draftErrorMessage =
                'Could not discard local draft. Please try again.';
          });
          return;
        }
        widget.onDraftCleared?.call();
        setState(() {
          _lifecycle = _DraftLifecycle.editing;
          _draftErrorMessage = null;
        });
      case _DraftReentryChoice.leave:
      case null:
        setState(() {
          _lifecycle = _DraftLifecycle.completed;
          _allowPop = true;
        });
        if (mounted) Navigator.of(context).pop();
    }
  }

  void _restoreEditingAfterFailedSave({
    required int versionBeforeSave,
    required bool dirtyBeforeSave,
  }) {
    setState(() => _lifecycle = _DraftLifecycle.editing);
    if (widget.isDirty) {
      if (widget.formVersion != versionBeforeSave ||
          widget.isDirty != dirtyBeforeSave ||
          _draft.hasWriteFailure ||
          _needsInitialDirtySync) {
        _needsInitialDirtySync = false;
        _draft.scheduleLazy(widget.encodeDraft);
      }
    } else if (dirtyBeforeSave) {
      _needsInitialDirtySync = false;
      _draft.cancelPending();
      if (_draftRecovered) _draftRecovered = false;
      unawaited(_draft.flush(null, retryOnFailure: false));
    }
  }

  Future<void> _handleSave() async {
    if (!_isEditable || _isBusy) return;
    final versionBeforeSave = widget.formVersion;
    final dirtyBeforeSave = widget.isDirty;
    setState(() => _lifecycle = _DraftLifecycle.submitting);
    try {
      if (widget.isDirty) {
        if (_draft.hasPending) {
          await _draft.flushPending();
        } else if (_needsInitialDirtySync) {
          final flushed = await _draft.flush(widget.encodeDraft());
          if (flushed) {
            _needsInitialDirtySync = false;
          }
        }
      }
      await _draft.awaitPendingWrites();
      if (!mounted || _disposed) return;

      final saved = await widget.onSave();
      if (saved) {
        _needsInitialDirtySync = false;
        _draft.cancelPending();
        if (widget.consumesDraftInSave) {
          _draft.notifyScopeCommitted();
        }
      }
      if (!mounted || _disposed) return;
      if (saved) {
        if (widget.consumesDraftInSave) {
          setState(() {
            _lifecycle = _DraftLifecycle.completed;
            _draftErrorMessage = null;
            _allowPop = true;
          });
          widget.onDraftCleared?.call();
          return;
        }
        await _runPostSaveCleanup();
        return;
      }
      _restoreEditingAfterFailedSave(
        versionBeforeSave: versionBeforeSave,
        dirtyBeforeSave: dirtyBeforeSave,
      );
    } catch (_) {
      if (mounted && !_disposed && _lifecycle == _DraftLifecycle.submitting) {
        _restoreEditingAfterFailedSave(
          versionBeforeSave: versionBeforeSave,
          dirtyBeforeSave: dirtyBeforeSave,
        );
      }
      rethrow;
    }
  }

  Future<void> _handlePopAttempt({bool goHome = false}) async {
    if (_isHandlingPop || _isBusy) return;
    if (_lifecycle == _DraftLifecycle.cleanupPending) {
      setState(() {
        _draftErrorMessage ??= _cleanupPendingMessage;
      });
      return;
    }

    void exitRoute() {
      if (goHome) {
        AppScaffold.navigateHome(context);
      } else {
        Navigator.of(context).pop();
      }
    }

    if (_isUnavailable || _lifecycle == _DraftLifecycle.completed) {
      setState(() => _allowPop = true);
      if (mounted) {
        if (goHome) {
          AppScaffold.navigateHome(context);
        } else {
          Navigator.of(context).maybePop();
        }
      }
      return;
    }

    _isHandlingPop = true;
    try {
      if (!widget.isDirty) {
        if (_draft.isWriting) {
          setState(() => _isActionInFlight = true);
          await _draft.awaitPendingWrites();
          if (!mounted || _disposed) return;
          setState(() => _isActionInFlight = false);
        }
        if (widget.isDirty || _draft.hasWriteFailure) {
          if (mounted && !_disposed) setState(() {});
          return;
        }
        setState(() => _allowPop = true);
        if (mounted) exitRoute();
        return;
      }

      final choice = await showEditorChoiceModal<_DraftLeaveChoice>(
        context,
        title: goHome ? 'Go to Home?' : 'Unsaved changes',
        message: 'Save your draft locally to continue later, or discard it?',
        icon: goHome ? Icons.home_outlined : Icons.edit_note,
        dismissible: true,
        options: [
          EditorChoiceOption(
            label: goHome ? 'Keep draft & go Home' : 'Keep draft and leave',
            value: _DraftLeaveChoice.keepAndLeave,
            isPrimary: true,
          ),
          const EditorChoiceOption(
            label: 'Continue editing',
            value: _DraftLeaveChoice.continueEditing,
          ),
          const EditorChoiceOption(
            label: 'Discard',
            value: _DraftLeaveChoice.discard,
            isDestructive: true,
          ),
        ],
      );
      if (!mounted || _disposed) return;
      switch (choice) {
        case _DraftLeaveChoice.keepAndLeave:
          if (!_isEditable) return;
          setState(() => _isActionInFlight = true);
          final flushed = await _draft.flush(widget.encodeDraft());
          if (!mounted || _disposed) return;
          if (!flushed) {
            setState(() => _isActionInFlight = false);
            return;
          }
          setState(() {
            _isActionInFlight = false;
            _allowPop = true;
          });
          exitRoute();
        case _DraftLeaveChoice.discard:
          if (!_isEditable) return;
          setState(() => _isActionInFlight = true);
          _draft.cancelPending();
          final cleared = await _draft.flush(null, retryOnFailure: false);
          if (!mounted || _disposed) return;
          if (!cleared) {
            setState(() {
              _isActionInFlight = false;
              _draftErrorMessage =
                  'Could not discard local draft. Please try again.';
            });
            return;
          }
          setState(() {
            _isActionInFlight = false;
            _lifecycle = _DraftLifecycle.completed;
            _draftErrorMessage = null;
            _allowPop = true;
          });
          widget.onDraftCleared?.call();
          exitRoute();
        case _DraftLeaveChoice.continueEditing:
        case null:
          break;
      }
    } finally {
      _isHandlingPop = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final emphasizeSave = widget.isDirty || widget.isNew;
    final isBusy = _isBusy;
    final canSave = _isEditable && !isBusy;
    final isSavingAction =
        _lifecycle == _DraftLifecycle.submitting || widget.isBusy;
    final showDirtyCue =
        _isEditable &&
        (widget.isDirty || _draft.hasWriteFailure || _draftRecovered);

    return PopScope(
      canPop: _canPopDirectly,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        unawaited(_handlePopAttempt());
      },
      child: AppScaffold(
        title: widget.title,
        showBackButton: true,
        showHomeButton: _lifecycle == _DraftLifecycle.cleanupPending
            ? false
            : null,
        homeEnabled: _isEditable && !_isBusy,
        scrollable: true,
        onBack: () {
          if (_canPopDirectly) {
            setState(() => _allowPop = true);
            Navigator.of(context).pop();
            return;
          }
          unawaited(_handlePopAttempt());
        },
        onHome: () => unawaited(_handlePopAttempt(goHome: true)),
        actions: _lifecycle == _DraftLifecycle.cleanupPending
            ? const []
            : [
                Padding(
                  padding: EdgeInsets.only(right: sizes.halfPadding),
                  child: AppTextButton(
                    key: const ValueKey('draft-form-save'),
                    label: 'Save',
                    isDense: true,
                    isLoading: isSavingAction,
                    fontWeight: emphasizeSave
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: emphasizeSave
                        ? colors.primaryEmphasis
                        : colors.textPrimary,
                    onPressed: canSave ? _handleSave : null,
                  ),
                ),
              ],
        body: Padding(
          padding: EdgeInsets.all(sizes.viewPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showDirtyCue) ...[
                _DraftStatusCue(
                  hasWriteFailure: _draft.hasWriteFailure,
                  isPending: _draft.isPending || _needsInitialDirtySync,
                  isDirty: widget.isDirty,
                ),
                SizedBox(height: sizes.spacing),
              ],
              if (_draftErrorMessage case final draftErr?) ...[
                AppCallout(
                  key: const ValueKey('draft-form-draft-error'),
                  tone: AppCalloutTone.danger,
                  icon: Icons.error_outline,
                  message: draftErr,
                ),
                SizedBox(height: sizes.spacing),
              ],
              switch (_lifecycle) {
                _DraftLifecycle.loading ||
                _DraftLifecycle.completed => AppSkeleton.detailPlaceholder(),
                _DraftLifecycle.readFailed => AppTextButton(
                  key: const ValueKey('draft-form-retry-read'),
                  label: 'Retry Draft Load',
                  icon: Icons.refresh,
                  isLoading: isBusy,
                  onPressed: isBusy ? null : _retryDraftRead,
                ),
                _DraftLifecycle.reentryDiscardFailed => AppTextButton(
                  key: const ValueKey('draft-form-retry-discard'),
                  label: 'Retry Discard',
                  icon: Icons.delete_outline,
                  isLoading: isBusy,
                  onPressed: isBusy ? null : _retryReentryDiscard,
                ),
                _DraftLifecycle.cleanupPending => AppElevatedButton(
                  key: const ValueKey('draft-form-retry-cleanup'),
                  label: 'Retry Cleanup',
                  icon: Icons.refresh,
                  isLoading: isBusy,
                  onPressed: isBusy ? null : _retryPostSaveCleanup,
                ),
                _DraftLifecycle.editing || _DraftLifecycle.submitting => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.errorMessage case final errorMessage?) ...[
                      AppCallout(
                        tone: AppCalloutTone.danger,
                        icon: Icons.error_outline,
                        message: errorMessage,
                      ),
                      SizedBox(height: sizes.spacing),
                    ],
                    widget.child,
                  ],
                ),
              },
              SizedBox(height: sizes.doubleSpacing),
            ],
          ),
        ),
      ),
    );
  }
}

class _DraftStatusCue extends StatelessWidget {
  final bool hasWriteFailure;
  final bool isPending;
  final bool isDirty;

  const _DraftStatusCue({
    required this.hasWriteFailure,
    required this.isPending,
    required this.isDirty,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    final String label;
    final IconData icon;
    final Color color;

    if (hasWriteFailure) {
      label = 'Could not save draft locally';
      icon = Icons.error_outline;
      color = colors.danger;
    } else if (isPending) {
      label = 'Unsaved changes · Saving draft...';
      icon = Icons.sync;
      color = colors.primaryEmphasis;
    } else if (isDirty) {
      label = 'Unsaved changes · Draft saved locally';
      icon = Icons.cloud_done_outlined;
      color = colors.primaryEmphasis;
    } else {
      label = 'Draft restored';
      icon = Icons.restore;
      color = colors.info;
    }

    return Row(
      key: const ValueKey('draft-form-dirty-cue'),
      children: [
        Icon(icon, size: sizes.iconXs, color: color),
        SizedBox(width: sizes.quarterSpacing),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: sizes.smallFontSize,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}
