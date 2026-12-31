# PR #104 — merge-readiness, simplification and performance review

**Decision: REQUEST CHANGES / do not merge this exact revision.** Fix the demonstrated correctness risks first; secure green regression/device evidence. Do not rewrite the feature set to satisfy an arbitrary line-count or speed ratio.

- PR: https://github.com/tugascript/offline-myfitnesstale/pull/104
- Review date: 2027-01-01
- Worktree: `.tree/tugascript/editor-ux-and-complex-workouts`
- Reviewed head: `b890a34a3b61095707901e2bb7050f1445bd75b1`
- PR base / merge-base: `eca076ceabf11f8564102b8c190a722fdf4a0c0b` (`master`)
- GitHub confirmed the same head/base; open, non-draft, mechanically mergeable. The worktree was clean before review.
- Scope: defect-first review, five-axis code quality, behavior-preserving simplification, performance. Independent review agents examined the change; findings are consolidated below, not votes. Runtime limitations are documented separately.
- Line references refer to this reviewed head, not future edits. Check them again after changes.

## 1. Executive summary for the builder

This PR combines deep Home navigation, draft-aware exits, reorder proxy rendering, advanced-workout group selection/cloning/deletion, shared Drop/Pyramid exercise controls, drop-weight calculation, a standardized confirmation/Undo lifecycle, checkbox changes and stale journey updates. It is materially larger than a routine UI bugfix.

**The 10× smaller / 10× faster claim is unsubstantiated.** The original functionality and its protections impose real complexity. There are specific opportunities for code reduction and one particularly strong algorithmic improvement (bulk Undo validation); other proposed speedups must be profiled. A 10× speedup of a narrow operation is not a 10× app speedup.

Required work:
1. Resolve the correctness findings in Section 2, with regression tests that reproduce the actual failure, not merely happy-path counts.
2. Fix new analysis diagnostics and ensure the documented verification claims describe this exact revision.
3. Preserve the scope and offline/data invariants in Section 6.
4. Apply the focused simplifications where beneficial; balance code reduction against new abstraction costs.
5. Measure the new batch paths and ensure existing editor performance is not regressed.

## 2. Findings — correctness and merge blockers

### R1 — [P1] Prevent queued snackbar dismissal from closing the wrong controller or asserting

**Files:** `lib/src/ui/core/design_system/widgets/feedback/app_snack_bar.dart:62–98`; `lib/src/ui/common/editors/editor_delete_helpers.dart:72–99,142–151`; `test/src/design_system/design_system_test.dart:2313–2368`.

The new per-messenger token identifies the latest *requested* snackbar, not necessarily the one currently displayed. Flutter's `ScaffoldMessengerState.clearSnackBars()` clears queued entries but retains and animates out the current snackbar. Showing B immediately after visible A therefore queues B. If a subsequent reorder/save/disposal dismisses B before A finishes exiting, the scheduled callback calls B's `controller.close()` even though B is not the first snackbar. Flutter's installed SDK `scaffold.dart:341` asserts that the controller is first; in release the operation can hide A rather than correctly cancel B. A timeout or lifecycle change before the post-frame callback is another risk. The explicit guarantee in the implementation comment is false.

**Reproduce:** show A with an Undo action; pump until visibly settled (do NOT simply pump one zero-duration frame). Show B, immediately dismiss B (while A is reversing, before its animation completes), pump the deferred callback. Test that no assertion occurs, neither stale Undo action is usable and unrelated later C survives stale dismissal. Repeat with editor disposal and latest snackbar already timed out.

**Fix:** use the messenger's token-guarded queue-level dismissal or an immediate replacement mechanism; avoid invoking a controller-specific close on a controller that may be queued. Ensure scheduling is lifecycle-safe and stale callbacks cannot dismiss a later notification. Keep one-shot Undo ownership and route guards. Do not merely catch the assertion. Confirm Android/iOS accessibility and close action remain intact. The old implementation already had controller-specific dismissal; the new global token/queue mechanism and increased Undo consumers make this a required fix in this PR.

### R2 — [P2; potential P1 draft-loss race] Do not allow Undo to mutate a draft while its editor is locked or leaving

**Files:** `lib/src/ui/workouts/widgets/details/basic_editor/basic_editor.dart:374–387`, `lib/src/ui/workouts/widgets/details/cardio_editor/cardio_editor.dart:375–388`, `lib/src/ui/workout_plans/widgets/editor/weeks/workout_plan_weeks_editor.dart:276–302`, `lib/src/ui/workouts/widgets/details/advanced_editor/advanced_editor.dart:273–287`, `lib/src/ui/common/editors/editor_workspace.dart:322–325,631–670,965–1004`.

A snackbar lives outside the disabled sliver. Several outer editor Undo callbacks check only mounted/busy or save state; they do not consult the workspace's interactive phase or the header edit flag. AdvancedEditor dismisses on header-edit entry, but the other outer editors do not. Delete a row, enter inline metadata editing, and the persistent Undo action can still restore it despite the locked list. More seriously, leave via Home (Keep draft): once the confirmation modal is gone, the workspace is in `leaving` while the asynchronous draft write is pending. An Undo tap can change rows after the payload is captured; `_onDataVersionChanged` ignores changes outside the interactive phase. The user may see a restoration that is not in the retained draft. The header-lock defect is a direct source-backed violation; the delayed-write data-loss scenario is a source-backed race hypothesis to confirm with a controllable draft write on a test-capable host. Treat the latter as P1 if reproduced.

**Fix:** centralize the live mutation gate using the existing workspace bridge/controller (attach appropriately in all outer editors), dismiss/invalidate owned Undo before entering header editing or beginning save/leave/draft flush, and check the gate again when any deferred Undo callback executes. Maintain nested current-route checks. If the user cancels the leave, the workspace becomes interactive again; a deliberately invalidated Undo must not unexpectedly reappear. Do not solve by skipping draft flush or weakening transaction/data ownership.

**Regression:** delete a row then enter header editing, attempt Undo; verify no mutation. Use a controllable delayed draft write; select Keep draft & go Home, invoke pending Undo while the write is in progress; verify the persisted row snapshot agrees with the visible accepted edits and resumes correctly. Test cancellation, write failure, and successful navigation, and repeat for basic, cardio, advanced and plan editors.

### R3 — [P2] Disable accessible reorder actions while selecting or loading

**Files:** `lib/src/ui/core/design_system/widgets/inputs/app_dynamic_list_input.dart:202–211,295–303,435–440,629–653`.

Selection mode hides drag handles and item action menus, but the same `SliverReorderableList` remains active. Flutter's reorderable-list implementation supplies custom semantics move actions; these are not dependent on visible drag handles. `_handleReorder` mutates the list without checking selection/loading/deletion state. TalkBack/VoiceOver or a stale accessible action can reorder selected rows while the UI claims it is in selection/disabled mode, or mutate the list during a pending confirmation.

**Fix:** suppress reorder semantics when mutation is disallowed (e.g. a non-reorderable lazy list in selection mode if it preserves row identity) **and** guard the actual reorder/menu/delete mutations using live widget state. Do not remove accessible reordering in normal mode. Keep lazy construction.

**Regression:** verify semantics actions are absent or cannot mutate in Select and busy states; normal mode still moves rows accessibly. Verify selected IDs, order, draft dataVersion and Undo remain valid if an action is attempted during an open delete/clone dialog.

### R4 — [P2] Validate weight conversion before rounding or storing a gram value

**Files:** `lib/src/ui/workouts/widgets/details/advanced_editor/drop_weight_calculator_modal.dart:82–87,114–131,148–159`; `lib/src/ui/core/utils/formatters.dart:156–162`; `lib/src/ui/core/utils/converters.dart:39–49`.

The input formatter permits an arbitrarily long numeric string. The modal checks only the parsed double's finiteness/positivity, then calls a converter that multiplies by 1000 (kg) or 453.592 (lb) and rounds. A finite sufficiently large pasted value overflows after multiplication and can throw during build; finite but out-of-range values can saturate an integer conversion and create nonsensical targets. The user does not need developer tools to trigger this.

**Fix:** reject non-finite or out-of-domain converted values before integer rounding, with an explicit validation message and disabled Apply. Align the maximum with the existing accepted workout-weight/storage domain; do not invent inconsistent caps in other screens. Preserve decimals, integer grams and units. See R5 for the independent rounding issue.

**Regression:** paste very large finite numbers in both units; test normal values, empty/zero, 0%/100%, decimal percentages, and metric/imperial rounding. Assert no exception, no invalid Apply result, valid ordinary inputs unchanged.

### R5 — [P2] Prevent a percentage drop from producing a higher load

**File:** `lib/src/ui/workouts/widgets/details/advanced_editor/complex_set_editor_rules.dart:263–302`.

The first value retains exact working grams, but the first drop rounds to the nearest gym grid. For a valid 1.40 kg working weight and 5% reduction, 1.33 kg rounds to 1.50 kg (higher than the working set). Another valid input, 10.30 kg and 0.1% reduction, rounds to 10.50 kg. A nearest-grid approximation can therefore contradict the calculator's reduction labels.

**Fix:** explicitly confirm intended rounding semantics. Recommended default: when the nearest grid point exceeds the preceding load, use the highest permitted grid point at or below the preceding load, rather than increasing it. Define the meaning of 0% and keep current rounding behavior where it already represents a reduction. If nearest-grid approximation allowing an increase is a deliberate product decision, clarify the copy instead and test that decision.

**Regression:** both unit systems, non-grid exact working loads, tiny and zero percentage, compounding and cumulative modes, 100% and multiple steps; ensure non-increasing targets if reduction is the chosen invariant. Preserve zero and all valid existing rounding cases.

### R6 — [P3] Resolve diagnostics and correct misleading verification documentation

**Files:** `lib/src/ui/common/editors/editor_workspace.dart:188,659,665`; `PROJECT_STATE.md` editor UX section; PR description.

Direct Dart analysis of the reviewed source returned three `use_build_context_synchronously` infos on changed code. The PR description and project state call these pre-existing in an *untouched* file, but `editor_workspace.dart` gained 207 lines and removed 46, and all three sites are in the new Home/feedback logic. This is not proof that a use-after-dispose is currently reachable: `_showDraftUpdateError` checks context mounted internally. Make the post-await context safety explicit at the call site or restructure to avoid passing BuildContext across async gaps; preserve error reporting when the initiating route has gone. Correct the claim and record the actual analysis output. Also update `UX_GUIDELINES.md:91`: it still advertises adjacent-combo cloning, but the final UI instead uses unified Select → Clone (including single-group selection). Do not blanket-ignore the lint.

**Regression:** failing flush/discard while navigating or disposing does not use a stale context or leave the editor stuck; analyzer is clean for changed code.


## 3. Size and scope — what is actually large?

Measured with `git diff --numstat <merge-base> HEAD`, excluding generated/ignored files:

| Area | Files | Added | Deleted | Net |
|---|---:|---:|---:|---:|
| Production Dart (lib/) | 58 | 3,534 | 608 | +2,926 |
| Host tests | 5 | 2,849 | 23 | +2,826 |
| Device tests | 7 | 122 | 46 | +76 |
| Documentation | 3 | 21 | 8 | +13 |
| **Total** | **73** | **6,526** | **685** | **+5,841** |

Test additions are 2,971 lines, 45.5% of all additions. `workout_editor_complex_and_delete_test.dart` alone adds 1,601 lines. Deleting tests or counting only compacted lines is not a behavior-preserving simplification. A tenfold reduction versus gross production additions would mean ~353 added lines for all these features; versus net production growth it would mean ~293 net lines. Neither is supported by a concrete alternative design. Do not confuse additions/deletions with total source size.

Large touched production files (current total vs previous where useful):

| File | Base → head LOC | Net growth |
|---|---:|---:|
| editor_workspace.dart | 854 → 1,015 | +161 |
| advanced_editor.dart | 509 → 910 | +401 |
| advanced_set_editor.dart | 721 → 969 | +248 |
| app_dynamic_list_input.dart | 490 → 699 | +209 |
| draft_form_scaffold.dart | 819 current | inspect exit-state duplication |

New code includes two substantial new modal UIs (205 + 270 lines), new clone/calculation rules (306 total including former code), new checkbox (133), workspace scope (72), and Undo helpers (153). Some separation is justified by the project rule of one public widget per file. These sizes are inspection signals, not automatic failures.

### Five-axis assessment

- **Correctness:** changes have substantial tests, but lifecycle/accessible input and numeric edge cases above are not adequately covered. Fix before release.
- **Readability:** orchestration is growing in large widgets. Favor one typed, behavior-specific lifecycle over parallel duplicate states; simplify forwarding and dead APIs instead of compressing code.
- **Architecture:** diff spans shared design-system primitives, workspace flows and feature widgets, but introduces no repository/DAO/SQLite/dependency changes. Retain design-system boundaries and existing MVVM flow. Pure editor transformations are appropriately separate from persistence; avoid forcing ephemeral form state into SQLite or global Cubits solely to reduce widget LOC.
- **Security/data integrity:** no direct new SQL, network, auth or secret handling; local draft preservation and bounded numeric conversion are the important risk surfaces. No independent security certification is implied.
- **Performance:** no evidence for whole-app speedup. Existing per-row and lazy work must remain; bulk Undo has demonstrable avoidable work (Section 5).

For a solo developer, a broad rewrite now increases re-review costs. If splitting is still practical, separate stale journey repairs, navigation/draft safety, generic list/Undo controls, and complex authoring into reviewable commits on the existing branch (or stacked PRs if desired). Do not require rebasing or history rewriting just for aesthetics; each fix should be small enough to independently verify.

## 4. Behavior-preserving simplification backlog

Prioritize by reduction of concepts/duplicated paths, not raw LOC. These are not blanket merge blockers; implement the ones directly supporting R1–R5 first. Any estimated savings are order-of-magnitude source estimates, **not measured implementations**.

| ID | Candidate and location | Recommended move / constraints |
|---|---|---|
| S1 | `advanced_editor.dart:554–611` + `cardio_editor.dart:236–291` — ~114 lines of matching sheet→page promotion | Extract a typed helper alongside `openEditorForm`, e.g. `openPromotableEditorForm<T>`, with only the actual varying title, type and builder. Preserve promoted flag, current-route/mounted checks, draft bridge, initial dirty on new page, cancel/no result, title and sheet dismissal protection. ~35–45 net lines potentially removed; stronger win is one async lifecycle instead of two. |
| S2 | `workout_plan_weeks_editor.dart:276–302` and `plan_block_overview.dart:278–316` duplicate `showRowsUndo` checks | Reuse `editor_delete_helpers.dart:96–140` with captured schedule/duration guards, restore renumbering and metadata notification. Keep fixed-day restore special because uniqueness of day number additionally matters. Preserve historical over-capacity restoration. Factor only after all Undo mutation gates are correct. |
| S3 | `app_dynamic_list_input.dart:133–159,247–289` | Delete ~26 forwarding-getter lines now that stateful implementation has `widget`; refer directly to `widget.field`; remove unused BuildContext arguments. Keep derived `_hasMenu` and live identity guard. ~25–30 lines is a low-risk cleanup. |
| S4 | `editor_item.dart:40,58,78,93` | No external production EditorItem caller explicitly supplies the new workspaceBridge argument; explicit callers use `openEditorForm`. Remove unused EditorItem parameter and forwarding only after checking all tests/usages. Do not remove the actual scope or workspace bridge. |
| S5 | `advanced_editor.dart:187–195,428–438` | One iterable-based position normalizer for group and step positions, called on live row values or save snapshot. Do not allocate a redundant list solely to renumber. |
| S6 | `advanced_set_editor.dart:856–912` | Share Drop/Pyramid step construction with explicit per-type +/- reps, failure/difficulty rules and alternatives. ~20–25 lines potential; partly pre-existing, optional if it can be accomplished cleanly without new abstraction. |
| S7 | `cardio_set_editor.dart:252–282` | Compose rest input once in interval/constant branches instead of two identical controls. ~10–15 lines potential; optional neighboring duplication. |

A focused pass suggests tens to low hundreds of lines might be removable without behavioral risk, not thousands. The quantified candidates S1/S3/S6/S7 alone sum to roughly 90–115 lines if implemented successfully; additional helper reuse is possible but unmeasured. Do not treat additive estimates as guaranteed final reduction.

**Do not simplify away:**

- workspace scope/bridge and lifecycle guards: imperative routes are siblings and cannot always inherit ancestor editor scope;
- one-shot Undo ownership/IDs, stale callback and disposal protections, confirmation, restored row identity and ordering;
- row-level notifiers, sliver virtualization, drag-owner scope and stable keys (protect prior measured performance and child State);
- clone fresh DB/internal IDs, source-based swap/chain mapping, target flags and alternatives semantics;
- integer grams, meaningful metric/imperial rounding and per-set target override disclosure;
- draft flush/rollback, repository transactions, historical versioning, local-only data ownership, or regression tests.

## 5. Performance — measurable work first

### O1 (performance backlog) — Reduce bulk Undo to one restoration and validation pass

**Files:** `lib/src/ui/common/editors/editor_delete_helpers.dart:113–137`; `lib/src/ui/common/editors/editor_rows_controller.dart:141–152,219–229`.

The bulk deletion path collects removed groups in original index order. Undo uses `rows.insertData` for each removed group; each insertion calls `_recomputeInvalid`, scanning all current rows. This is repeated even though `mutateRows` triggers a single overall version update. It is avoidable quadratic work for large selections, independent of device speed.

| Scenario | Current validation calls | Proposed single-pass calls | Reduction of validation calls |
|---|---:|---:|---:|
| 100 groups, restore 50 into surviving 50 | 3,775 | 100 | 37.75× |
| 100 groups, restore all 100 | 5,050 | 100 | 50.5× |
| 500 groups, restore 250 into surviving 250 | 93,875 | 500 | 187.75× |

Counts are algebraic sums of collection lengths at each call, not wall-clock benchmarks or app speed ratios. List shifting and repeated traversal also contribute.

**Implementation:** introduce a single batch restoration on the existing row controller, merging sorted original indices into surviving row notifiers in one pass. Create restored notifiers only once, preserve surviving object identity, filter duplicate internal/DB IDs, clamp/sanitize indices consistently, recompute invalidity exactly once, normalize positions and bump dataVersion once. A naive loop over `insertAllData` is not a fix for non-contiguous indices. Reuse existing helpers instead of creating multiple batch abstractions.

**Test:** 25/100/500 rows; mixed-validity groups, non-contiguous deletion, all deletion, duplicate ID prevention, surviving notifier identity, positions, first invalid key, one version bump and exact order. Assert `isInvalid` call count after batch Undo equals final row count. Run save/resume test ensuring the restored draft matches.

### O2 — Large multi-source clone mapping modal (profile first)

`clone_exercise_mapping_modal.dart:65–74,95–110,185–187` eagerly builds all source cards in one Column inside AppModal. Source count scales with all distinct exercises across selected groups, not only the per-group set capacity. A replacement/reset triggers full modal rebuild. This is an O(U) widget construction cost for U sources per change.

Benchmark 10, 100 and 500 unique sources. If build/raster traces show a user-visible cost, use the existing bounded AppModal body (`scrollable:false`) with a lazy list and a stable footer, preserving source order, replacement state, keyboard/safe-area behavior and 320dp/200% text-scale usability. Do not add a cap that removes the current cloning capability. Do not introduce gratuitous per-row notifiers unless measurement justifies them.

### O3 — Selected-ID count scan and repeated cloning passes (measure before retention)

`advanced_editor.dart:152–174,676,791–797` scans all rows for selected count in each selection-bar rebuild; the ID set is already pruned after structural replacements and cleared on restore/exit. If a test proves the invariant that every selected ID is live, `_selectedIds.length` provides O(1) count instead of O(N), including select-all comparison. Preserve stale-ID checks while async actions are open. Benchmark row builds and count work; avoid a speculative selection-state cache.

`advanced_editor.dart:292–335` and `complex_set_editor_rules.dart:81–130,189–231` copy templates, normalize shared exercise identity, extract source IDs and then make independent clone copies. Consider collapsing redundant scans/normalization only when measured and when ownership tests ensure source drafts and outputs never alias. Output size itself is unavoidable: 100 source groups × 20 selected destinations = 2,000 groups. Removing copies or target clearing to reduce latency is not acceptable. Profile cloning, memory, serialization and draft write latency; preserve partial/identity mappings and deterministic ordering.

### O4 — Drag surfaces / normal-row build regression guard

`app_dynamic_list_input.dart:543–563` adds Builder + AnimatedBuilder per materialized row even when not dragging. The existing implementation wisely keeps actual row content as AnimatedBuilder.child, uses lazy sliver construction, caches the key-to-index map lazily and hoists base-border lookup. Do not undo these protections. Verify frame costs during drag and normal edits; optimize regular-row wrappers only if the trace identifies them. Preserve box/sliver modes, no white gap, row State and theme semantics.

### What to benchmark, and acceptance

- Existing tests: `test/src/widgets/editor_workspace_performance_test.dart`, `test/src/widgets/workout_plan_editor_performance_test.dart`. Preserve ≤16 initial rows built at 25/100 groups, one edited row rebuilt in the scoped list, and no per-keystroke eager draft serialization. The prior `PERF.md` *PR #81* final 100-group edit median was 83.847 ms → 9.620 ms (8.72×); an intermediate stage reached 10.12×. These are historical debug measurements, not claims about PR #104.
- Compare merge-base vs original PR head for common journeys. Compare original PR head vs each proposed fix for features absent in base. Same device, Flutter version, dataset, warm-up, profile build and measurement budget. Repeat; use median/p95/p99 and variability, not a single debug elapsed value.
- New benchmarks: selection toggle/all; clone same/different (one and multiple sources, 1–20 destinations); bulk delete/Undo; large mapping modal; reorder during scroll; draft autosave/flush/restore after batch actions. Record built-row counts, validation calls, allocations/heap, draft bytes/write latency and UI/raster frame time. Profile on representative Android and iOS devices; aim within refresh-dependent frame budget (16.7 ms at 60 Hz, 8.3 ms at 120 Hz); do not assert every frame must be perfect.
- No new dependency/index/cache/isolate/server/telemetry recommendation without a measured bottleneck. This PR does not change SQL or schema. Local profiling only, preserving the zero third-party telemetry policy.
- Log attempts in `PERF.md`: baseline, candidate, result, variance, kept/reverted, test evidence. Revert changes whose only purpose was performance if gains are not distinguishable from noise. No blanket 10× acceptance requirement; keep deterministic work-count wins and measured user-facing gains.

## 6. Functional parity specification (non-negotiable)

The builder should treat these as acceptance tests, not suggestions for feature removal:

| Area | Preserve / verify |
|---|---|
| Home and navigation | Return to Home tab at the intended depth, correct root stack and Home reset; hide action for active workout, logging nutrition and descendants, record/target and onboarding/profile creation flows. Clean and dirty route exits; Keep draft, Discard, Continue editing. Nested form dirty with clean/dirty outer draft; ancestor dirty, current nested form clean. Draft flush success/failure and cancellation; load-failure exit. Test real creation modal → editor → nested page, not just mock router or stub workspace. |
| Draft persistence | Existing local draft autosave, recovery, idempotent save, failure handling, nested form edits vs outer draft, no mid-save mutation or hidden Undo. SQLite remains authoritative. Preserve historical data and local ownership. |
| List controls | Confirm then remove; do not show Undo on cancellation; one-shot immediate visible Undo for all nine editor delete paths; redo/reorder/duplicate/add/route change/save/dispose invalidates stale bars appropriately. Stable internal and DB IDs, no duplicate restoration; fixed-day uniqueness and historical >3 workout-day restoration; moving schedule duration/ordering rules. |
| Reordering and accessibility | Box and sliver drag proxy has no white gap; dragging preserves child state, nested scope, border/accent, light/dark themes and square corners. Normal keyboard/accessible move actions remain; selection/busy modes lock them. Selection checkboxes ≥48dp hit target and checked/disabled semantics. |
| Clone | Same exercise(s) for every complex set type; fresh IDs, targets flagged for persistence, clone after the last selected row in selection order; one unique source can clone to several strength exercises; multiple sources use swap/chain-safe map. Partial mapping/identity mapping keeps unchanged targets/alternatives; replacements clear only changed slots. Unassigned templates permit same clone but not different clone. Select all/deselect all/cancel/back, noncontiguous bulk delete/Undo. Test actual save and reload to ensure targets persisted, not only widget labels. |
| Shared Drop/Pyramid | All steps use top-level exercise/alternatives, locked step pickers, step-specific reps/targets/difficulty, labels and step capacity. Changing identity clears incompatible targets; existing persisted data and version history respected. Preserve step creation, remove and Undo. |
| Drop calculator | Exact working weight in integer grams, configurable percentage per step, step-by-step vs cumulative reductions, gym-practical metric/imperial grids, per-step rep preservation, documented replacement of per-set overrides; prevent invalid conversion/undesired increases. |
| Plans and cardio | Moving/fixed schedule, optionality, day/time, block counts, rest days, interval/constant exercise editing, all nested deletion paths. Keep existing versioned template and record behavior. |
| UI / device | Existing common/design-system components, 320dp/200% text scale, dark/light, portrait, keyboard and touch/accessibility. No raw feature-level Material components or unapproved hardcoded sizing. |
| Offline data | No account, backend, network, AI or paid dependency for local flows. No schema-version changes, 49 tables (44 exported), gram/UTC integer conventions, transactions and historical versioning intact, no third-party telemetry. |

## 7. Verification and evidence

| Check | Result for reviewed revision |
|---|---|
| GitHub PR metadata | Open, non-draft, mergeable; head/base match local SHA. Mergeable is not a quality approval. |
| GitHub Actions | **Success**, [CI run 53042589702](https://github.com/tugascript/offline-myfitnesstale/actions/runs/53042589702), fetched for the exact head. Format, Analyze & Test job 164245391102: dependencies, whitespace, format, static analysis, unit/widget tests succeeded. Android Debug Build job 164248225164: debug APK and release-fails-closed-without-keystore steps succeeded. |
| Local git diff check | `git diff --check origin/master...HEAD` passed; clean original checkout. |
| Local formatting | Direct installed Dart binary reported **1,024 formatted files, 0 changes**; telemetry file write then failed on read-only HOME. GitHub formatter step passed. |
| Local static analysis | Direct installed Dart binary reported three infos, all `use_build_context_synchronously` in modified workspace code (R6). Telemetry write afterwards failed. Do not claim a clean analyzer result or a new analyzer error beyond these infos. |
| Local package resolution | `flutter pub get` blocked by read-only SDK engine stamp/realm paths. GitHub's enforce-lockfile dependency install passed. |
| Local host tests | Initial Flutter command blocked by SDK cache lock; a temporary writable copy reached the test runner, but loopback server-socket creation was prohibited (`127.0.0.1:0`, OS error 1). 203 test files failed to **load** in this environment, not 203 test assertions. No independent local runtime or mutation test results. |
| Author-reported host/device tests | PR body reports 2,000 host tests passed, one skipped; seven updated Android journeys and five affected editor journeys passed. CI confirms host suite and Android debug build passed, but device counts and timing remain author-reported, not independently replayed. No independent iOS run. |
| Runtime / performance tests | Existing PERF.md history is available but PR #104 has no verified before/after speed measurements. New regression reproductions and mutation checks need a normal Flutter test environment. |

The four review skills were applied as separate review tracks: defect-first (production diff, changed tests/call sites), quality/security/architecture (shared primitives and editor paths), simplification (size/duplicate code), performance (existing benchmarks and algorithm analysis). Three delegated agents ran simultaneously; the fourth began when a slot became available. No implementation files were changed or pushed. Review findings are static code/SDK-backed until their regressions are exercised on a normal host. No external GitHub review comment was posted.

### Builder command checklist

Use the requested worktree, not master; validate the current branch and check the incremental diff against the reviewed head. Run:

```sh
git status --short --branch
git rev-parse HEAD
flutter pub get
dart format --output=none --set-exit-if-changed lib test integration_test
dart analyze
flutter test
git diff --check
git diff --check origin/master...HEAD
```

Run focused tests first while addressing each issue:

```sh
flutter test test/src/design_system/design_system_test.dart
flutter test test/src/widgets/editor_workspace_and_plan_overview_test.dart
flutter test test/src/widgets/editor_regressions_test.dart
flutter test test/src/widgets/workout_editor_complex_and_delete_test.dart
flutter test test/src/widgets/editor_workspace_performance_test.dart
flutter test test/src/widgets/workout_plan_editor_performance_test.dart
flutter test test/src/architecture/design_system_guard_test.dart
```

Run the actual editor/device journeys on a representative device:

```sh
flutter test integration_test/editor_draft_and_plan_undo_journey_test.dart -d <device-id>
flutter test integration_test/editor_modes_journey_test.dart -d <device-id>
flutter test integration_test/beta_workout_plan_journey_test.dart -d <device-id>
```

Also run the full integration suite if practical (Flutter test integration_test -d <device-id>). Exercise the actual creation modal → pageless editor → nested page(s) → Home route for each draft choice, not just the stubbed router tests. The updated profile/weight device test mocks permission handling; separately verify denied reminder permission and rollback on Android and iOS without touching production app.db. Test database remains integration_test.db. Record device/OS, commands, commit and results.

## 8. Builder handoff — sequence and definition of done

1. **First, correctness:** fix R1 (snackbar queue). Add a reproducer that fails on reviewed head and passes with fix. Then R2 (workspace mutation lock + controlled delayed draft write), R3 (accessible reorder lockdown), R4/R5 (calculator input and desired reduction invariant). Keep each fix reviewable. Fix R6 analyzer/docs. Push no code until tests establish behavior.
2. **Then, coherent simplification:** implement S1–S5 only where it clearly reduces moving parts, ideally while resolving related correctness; do not turn the PR into a generic framework rewrite. S6–S7 can be deferred as explicitly optional neighboring duplication if risk exceeds value.
3. **Then, measured performance:** implement O1 as one batch operation and verify exact operation counts and timings. Execute O2–O4 benchmarks and keep only improvements justified by evidence. Document failed experiments as well as kept ones.
4. **Finally, verify:** run baseline, all focused tests and device journeys; update PROJECT_STATE.md / UX_GUIDELINES.md / PERF.md as applicable with concrete evidence. Keep schema/data invariants. Provide a short delta report with changed SHA, which issues were fixed, test results, actual before/after counts/latency and any intentional deviations.

### Merge gate

- [ ] R1 regression passes with fully visible A, queued B and immediate B dismiss; old callbacks cannot hide C or mutate disposed routes.
- [ ] R2 interaction lock enforced across all outer editors; controlled delayed-write and recover-draft tests pass.
- [ ] R3 selection/busy accessibility actions cannot mutate; normal accessible move remains.
- [ ] R4 calculator overflow invalid inputs return validation errors; normal metric/imperial cases pass.
- [ ] R5 rounding policy confirmed and covered; no undocumented increase.
- [ ] R6 changed-code analysis/documentation corrected.
- [ ] O1 batch Undo has one full validation pass, order/identity parity, one data version notification; larger batch performance documented or explicitly accepted by owner after measurement.
- [ ] All standard checks green, CI green on the **new** exact head; focused behavioral tests pass without weakening existing expectations.
- [ ] Actual Android and iOS device smoke coverage for navigation, selection, drag and Undo, or clearly documented outstanding iOS release gate accepted by owner.
- [ ] No DB schema/dependency changes or regression in local-first behavior; feature parity checklist verified.
- [ ] No artificial 90% LOC reduction target; no unmeasured speed claims. Any numerical performance claim names metric, device, dataset, baseline, and variation.

**Final recommendation:** do not merge head b890a34a unchanged. The CI is genuinely encouraging, and the overall feature design does not warrant a wholesale rewrite. Address the concrete bugs, batch the restore path, consolidate duplicated state/lifecycle code and prove parity. Re-review the new head; the human owner makes the final merge decision.

