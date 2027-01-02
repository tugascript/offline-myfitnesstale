# My Fitness Tale — UX Guidelines

This document is the authoritative **interaction and UX handbook** for humans and AI agents building or modifying UI in My Fitness Tale.

For visual tokens, square geometry, colors, typography, and component primitives, see [DESIGN_SYSTEM.md](DESIGN_SYSTEM.md). For editor rebuild and sliver benchmarks, see [PERF.md](PERF.md).

---

## 1. Perceived Performance & Latency Budgets

Grounded in Nielsen Norman Group response-time limits and offline-first mobile expectations:

| Threshold | UX Rule in My Fitness Tale |
|---|---|
| **≤ 100ms** (instantaneous) | Every tap, toggle, clear, and keypress must show immediate visual feedback (ripple, checkbox toggle, text update, clear button visibility). |
| **< 300ms** (no flicker) | Never flash a full-screen spinner or skeleton for fast local queries. Debounce text search at **250ms** (`Debouncer`) so queries run after a brief typing pause. |
| **≤ 1s** (flow continuity) | Keep the user's keyboard focus, scroll context, and visible list intact while re-querying. |
| **> 1s** (progressive feedback) | Show continuous non-blocking progress (top indeterminate `AppLinearProgressBar`, pagination footer, or `AppSkeleton` on initial empty loads). |

### Keep the Main UI Thread Free
- **Zero per-keystroke parent rebuilds**: Use `ValueListenableBuilder<TextEditingValue>` inside `LiveSearchField` so typing only updates the clear button when empty ↔ non-empty — never call `setState()` in a search form's `onChanged`.
- **Offload heavy row/JSON decoding**: SQLite queries run on `sqflite`'s native background executor; decode raw SQLite rows (`jsonDecode` + `Model.fromMap`) off the UI isolate via `decodeRowsInIsolate` (`lib/src/data/utils/isolate_mapper.dart`) for JSON-heavy (`threshold: 64`, `kJsonModelIsolateThreshold`) and flat (`threshold: 128`, `kFlatModelIsolateThreshold`) search/selection paths.
- **Scoped list rebuilds**: Track list-scoped `isLoading*Initial`, `isRefreshing*`, and `isLoadingMore*` flags instead of binding whole screens to a shared `state.isLoading`.

---

## 2. Live Search & Filtering Standard

Grounded in Material Design 3 Search, Apple HIG Search Fields, and NN/g filtering guidelines:

- **No manual Search button**: All list screens (`Exercises`, `Workouts`, `Workout Plans`, `Equipment`, `Foods`, `Recipes`) and entity-picker modals (`SetExerciseSearchModal`, `CardioExerciseSearchModal`, `WorkoutPlanWorkoutSearchModal`, `EquipmentSearchModal`) use **live search** — do not reintroduce `AppSearchButton`.
- **Debounce vs. immediate triggers**:
  - **Text typing**: 250ms trailing debounce via `Debouncer` (`lib/src/utils/debouncer.dart`).
  - **Discrete filters** (favorites, created-by, difficulty, muscle group, equipment, rarity, category, cardio mode/unit): **0ms immediate submit**, canceling any pending debounce timer.
  - **Clear (`X`) & Clear All**: **0ms immediate submit**, canceling any pending debounce timer.
  - **Keyboard Search (`TextInputAction.search`)**: **0ms immediate submit** (bypassing duplicate suppression so users can retry failed queries) and dismiss the soft keyboard so results can be scrolled immediately.
- **Never lock the search field during queries**: Keep `LiveSearchField` and discrete filters enabled while a search request is in flight. Only lock controls when a parent editor mutation is actively saving (`widget.isLoading` in modals).
- **Consistent whitespace handling**: Trim search terms inside SQLite `WhereBuilder`, never before storing pagination/draft text — prevents trailing spaces from being deleted while typing between words.
- **Request ordering & stale-response dropping**: Every Cubit list query increments a monotonic `requestId` and discards out-of-order responses. Duplicate suppression compares trimmed text plus all active discrete filters.
- **Reset scroll on same-tab re-query**: Call the Cubit search method **first**, then `jumpTo(0)` (when `hasClients && positions.length == 1 && offset > 0`) so users see the top of fresh results and never trigger momentum auto-pagination at the bottom of a shortened list.

---

## 3. Loading, Stale, Empty & Error States

Use the **4-state visual model** on searchable list screens (and tabbed Strength ↔ Cardio screens):

| State | Visual Treatment |
|---|---|
| **1. Initial empty load** (`items.isEmpty && isLoadingInitial`) | `AppSkeleton` matching the target card/list layout. |
| **2. Cross-tab type switch** (`pendingQuery.type != pagination.type`) | `AppSkeleton(skeletonType: activeType)` — never show dimmed cards from the other entity type. |
| **3. Same-tab live refresh with existing items** (`ListLoadKind.replace && items.isNotEmpty`) | `LiveSearchResultsFrame`: stable `Stack(fit: StackFit.passthrough)` keeping the existing list mounted at `Opacity(0.55)` with `IgnorePointer` + top indeterminate `AppLinearProgressBar`. Zero skeleton flicker, zero vertical layout shift, zero lost `ScrollController`. |
| **4. Append pagination** (`ListLoadKind.append`) | Bottom pagination footer only; keep loaded rows fully interactive. |

- **Nutrition logger exception**: `LogNutritionSearchList` intentionally marks existing rows stale (`_isStaleResults`) immediately on keystroke during the 250ms debounce and keeps them blocked after a failed reset so users never accidentally log the wrong food/recipe.
- **Modal selection safety**: Modals must track exact `requestId` completion (`lastCompletedSelectionRequestId == _modalRequestedId`) so a failed query or an unrelated background preload never leaves stale rows selectable.
- **Actionable empty states**: Distinguish "no items exist yet" (offer creation CTA) from "no matches for current search/filters" (offer Clear Filters / Reset Search recovery via `AppEmptyState.list`).
- **Non-destructive inline errors**: Keep previously typed text, active filters, and loaded items visible when a query fails; show a clear message via `AppSnackBar.showError` or `AppCallout` with a retry path (and clear `error` at query start so consecutive identical failures still notify).

---

## 4. Mobile Forms, Drafts & Keyboard Ergonomics

- **Appropriate keyboard types & actions**: Use `TextInputType.number` / `TextInputType.text` and `TextInputAction.search` / `TextInputAction.next` / `TextInputAction.done` so mobile keyboards present the right key layout.
- **Persistent labels**: Do not rely solely on disappearing placeholders for multi-field forms; pair `labelText` with clear inline validation.
- **Preserve user input across async completions**: Bind form `initial*` props to the Cubit's `active*Query` (updated synchronously on submit and preserved on failure) rather than lagging completed `pagination` state, so out-of-order responses never overwrite newly typed characters or erase filters.
- **Draft protection**: Multi-step/entity editors persist unsaved work via `EditorDraftSession` with debounced lazy snapshots (see `PERF.md`).
- **Prerequisite & required fields**: Mark required inputs with `*` when a prerequisite unlocks dependent fields (e.g., `Muscle Group *` in `ExerciseForm`) and render an `AppCallout` explaining the dependency instead of silently omitting dependent sections.
- **Android keyboard resize stability**: Keep tabbed forms/loggers (e.g., `LogNutritionScreen`) in a single `NestedScrollView` so Android `adjustResize` never reparents `TabBarView` or drops IME focus.

---

## 5. Modals, Sheets & Touch Ergonomics

- **Touch targets**: Minimum **48×48dp** (`sizes.minTapTarget`) on all interactive controls — exceeding WCAG 2.2 AA Criterion 2.5.8 (24×24 CSS px).
- **Narrow width & text scaling**: Every screen, search form, modal, and bottom sheet must render without `RenderFlex` overflow at **320px width** and **200% OS text scaling**.
- **Accessible tooltips & semantics**: Every icon-only button requires an explicit `tooltip`; toggles and gauges must expose semantic state.
- **Avoid double-dimming**: In modals, reserve outer `AbsorbPointer` + `Opacity(0.6)` strictly for parent-editor saves (`widget.isLoading`), and let `LiveSearchResultsFrame` handle search-refresh dimming (`0.55`).
- **Preserve focus across tab switches**: Do not key `ModalSearchForm` or `CommonEntitySearchForm` by entity type (`Strength`/`Cardio`) when switching tabs — keep the input mounted, cancel pending timers, and clear incompatible filters cleanly in `didUpdateWidget`.
- **Empty-state-only inline creation in entity pickers**: Place inline create actions (e.g., `Create Equipment` in `EquipmentSearchModal`) inside empty states rather than adding persistent footer buttons, keeping picker layouts visually consistent with `SetExerciseSearchModal`.
- **Guarded editor sheets & promotion**: Multi-field editor sheets with unsaved state opt into `openEditorForm(..., guardSheetDismiss: true)` (`PopScope` discard confirmation, `isDismissible: false`, `enableDrag: false`), promoting cleanly to `EditorFormStyle.page` (`initialDirty: true`) when structural changes require a full screen.
- **Dismissible snackbars**: `AppSnackBar` shows a dismiss `X` close icon by default (overridable via `showCloseIcon: false`) while preserving drag-down dismissal.

---

## 6. Offline Fitness & Logging Flows

- **Minimum-friction logging**: Favor single-tap toggles, numeric steppers/wheel pickers, and optimistic favorite toggles serialized via `FavoriteRequestSerializer`.
- **Isolated live timers**: Active workout clocks and rest timers must scope 1-second ticks to narrow `ValueListenableBuilder` text nodes (see `PERF.md`) rather than rebuilding whole screens.
- **Destructive actions**: Confirm irreversible deletes with `AppConfirmationDialog` before committing SQLite writes. All workout and workout-plan editor list-item deletes (exercises, set groups, steps, cardio activities/exercises, week blocks, moving cycle days, fixed-day clear, plan-day workouts) require destructive confirmation **and** offer a post-removal, one-shot, dispose-safe Undo snackbar (`EditorUndoSnackBarController`), dismissing stale bars before pushing child routes, saving, or changing structure. Lightweight sub-fields (targets, alternatives, muscles) remain instant.
- **Deep navigation & complex workout authoring**: Deep pushed screens (depth ≥ 2 from Home) expose a draft-aware Home button via `AppScaffold` / `EditorWorkspaceScope` (hidden on active workout, nutrition logging, workout record/target, and onboarding/profile flows). Drop/Pyramid sets surface the shared exercise and alternatives at the top of the editor with `Working Set / Drop N` labels and an optional **Weight drops (%)** calculator, and `AdvancedEditor` supports unified multi-select `Select` mode (`Clone` same or different exercise(s), `Select all`, and bulk `Delete` with confirmation and Undo).
- **Offline truth**: Never block core flows on network connectivity; keep errors honest and local.

---

## 7. AI Agent Pre-Ship UX Checklist & Anti-Patterns

- [ ] Search fields use `LiveSearchField` + `Debouncer(250ms)` with zero `AppSearchButton`.
- [ ] Discrete filters, Clear (`X`), and keyboard Search fire immediately and cancel pending timers.
- [ ] Typing never calls parent `setState` and never disables the input during live queries.
- [ ] List screens distinguish initial empty load, cross-tab switch, same-tab replace (`LiveSearchResultsFrame`), and append pagination (`ListLoadKind`).
- [ ] `LiveSearchResultsFrame` is never used inside slivers (e.g. `ExercisesList(asSliver: true)`).
- [ ] Search/filter forms never revert user text or active filters on query failure.
- [ ] Screens and modals pass `design_system_guard_test.dart`, render cleanly at 320px width / 200% text scale, and have zero pending-timer leaks on `dispose()`.
- [ ] Heavy list/selection decoding stays off the UI isolate via `decodeRowsInIsolate`.

**Avoid:**
- Disabling search inputs while loading.
- Flashing `Skeletonizer` when same-tab results are already visible.
- Trimming text in UI screens before storing it in Cubit pagination state.
- Sharing a single `state.isLoading` flag across unrelated list, detail, and modal selection queries.
- Guarding `initState` initial loads on shared `state.isLoading` instead of the list's own `pending*Query`.
