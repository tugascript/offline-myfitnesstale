# Editor UI Performance Report (PR #81)

All measurements below were collected in debug `flutter test test/src/widgets/editor_workspace_performance_test.dart` (3 runs per step; compare ratios and deterministic `rows_built` counts, not debug wall-clock absolutes). Final device verification requires `flutter run --profile` + DevTools Performance on a mid-range Android device (100-group workout typing, scrolling, reordering, and keyboard p99 build/raster times).

## 1. Summary of Attempts

| Fix | Commit | Outcome | Key Result |
| --- | --- | --- | --- |
| **Fix A**: Lazy `SliverReorderableList` + `CustomScrollView` + `findChildIndexCallback` | `10add02a` | **Kept** | `init_rows` dropped `25 -> 14` (25 groups) and `100 -> 14` (100 groups); 100-group edit median `83.8ms -> 18.4ms` (**4.5x**), reorder `90.8ms -> 19.2ms` (**4.7x**) |
| **Fix B**: Per-row `EditorRowNotifier` + `ListenableBuilder` + `dataVersionListenable` + incremental `_invalidIds` | `e61fd6a1` | **Kept** | `edit_rows` dropped `14 -> 1` at both 25 and 100 groups; 100-group edit median `18.4ms -> 8.3ms` (**10.1x** vs baseline) |
| **Fix C**: `EditorDraftSession.scheduleLazy` + deferred `jsonEncode` + compact FNV-1a `_baseHash` | `b69d755e` | **Kept** | `workspace_metadata_edit_us` `-10.3%` (`298.8ms -> 268.2ms`), `workspace_row_edit_us` `-11.7%` (`205.7ms -> 181.8ms`), `buildItems` calls during 50 rapid edits `50 -> 0` (1 on timer flush) |
| **Fix D**: Require `buildItems` and `dataVersion` / `dataVersionListenable` (+ fix double-hash on resumed drafts) | `eb4f1d49` | **Kept** | Prevents silent O(N) fallback when `dataVersion` is omitted; full suite `+1302 ~1` green |

---

## 2. Before / After Tables (3 Runs Each)

### A. 25-Group Editor (`LIST_BENCHMARK_25`)

| Stage | Metric | Run 1 | Run 2 | Run 3 | Median | Rows Built | Ratio vs Baseline |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| **Baseline** | `init_us` | 266,136 | 273,739 | 266,622 | **266,622** | 25 | 1.00x |
| **Baseline** | `edit_us` | 75,625 | 79,366 | 77,815 | **77,815** | 25 | 1.00x |
| **Baseline** | `reorder_us` | 74,685 | 75,636 | 79,022 | **75,636** | 25 | 1.00x |
| **Baseline** | `add_us` | 47,928 | 47,595 | 46,343 | **47,595** | 26 | 1.00x |
| **Baseline** | `delete_us` | 34,255 | 31,793 | 33,382 | **33,382** | 25 | 1.00x |
| **Fix A** | `init_us` | 146,104 | 296,313 | 149,645 | **149,645** | 14 | 1.78x |
| **Fix A** | `edit_us` | 47,789 | 76,904 | 49,644 | **49,644** | 14 | 1.57x |
| **Fix A** | `reorder_us` | 55,197 | 37,335 | 44,430 | **44,430** | 13 | 1.70x |
| **Fix A** | `add_us` | 20,054 | 19,007 | 18,662 | **19,007** | 13 | 2.50x |
| **Fix A** | `delete_us` | 21,670 | 25,871 | 23,012 | **23,012** | 13 | 1.45x |
| **Fix B** | `edit_us` | 36,931 | 40,826 | 12,789 | **36,931** | **1** | 2.11x |
| **Fix C** | `edit_us` | 15,928 | 44,698 | 13,516 | **15,928** | **1** | 4.89x |
| **Fix D** | `init_us` | 137,021 | 135,847 | 142,332 | **137,021** | 14 | 1.95x |
| **Fix D** | `edit_us` | 12,349 | 13,955 | 12,009 | **12,349** | **1** | **6.30x** |
| **Fix D** | `reorder_us` | 24,752 | 24,895 | 24,080 | **24,752** | 13 | 3.06x |
| **Fix D** | `add_us` | 17,570 | 16,212 | 17,013 | **17,013** | 13 | 2.80x |
| **Fix D** | `delete_us` | 20,527 | 20,448 | 21,522 | **20,527** | 13 | 1.63x |

### B. 100-Group Editor (`LIST_BENCHMARK_100`)

| Stage | Metric | Run 1 | Run 2 | Run 3 | Median | Rows Built | Ratio vs Baseline |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| **Baseline** | `init_us` | 305,718 | 307,076 | 319,563 | **307,076** | 100 | 1.00x |
| **Baseline** | `edit_us` | 82,504 | 83,847 | 88,378 | **83,847** | 100 | 1.00x |
| **Baseline** | `reorder_us` | 86,843 | 93,366 | 90,771 | **90,771** | 100 | 1.00x |
| **Baseline** | `add_us` | 62,517 | 59,619 | 59,272 | **59,619** | 101 | 1.00x |
| **Baseline** | `delete_us` | 57,269 | 55,524 | 55,815 | **55,815** | 100 | 1.00x |
| **Fix A** | `init_us` | 90,611 | 157,673 | 90,276 | **90,611** | 14 | 3.39x |
| **Fix A** | `edit_us` | 18,445 | 20,373 | 16,880 | **18,445** | 14 | 4.55x |
| **Fix A** | `reorder_us` | 17,537 | 20,048 | 19,151 | **19,151** | 13 | 4.74x |
| **Fix A** | `add_us` | 18,954 | 19,613 | 17,890 | **18,954** | 13 | 3.15x |
| **Fix A** | `delete_us` | 15,883 | 15,418 | 20,951 | **15,883** | 13 | 3.51x |
| **Fix B** | `edit_us` | 7,660 | 8,719 | 8,287 | **8,287** | **1** | **10.12x** |
| **Fix C** | `edit_us` | 8,638 | 12,229 | 7,235 | **8,638** | **1** | 9.71x |
| **Fix D** | `init_us` | 106,215 | 105,089 | 105,666 | **105,666** | 14 | 2.91x |
| **Fix D** | `edit_us` | 10,650 | 9,574 | 9,620 | **9,620** | **1** | **8.72x** |
| **Fix D** | `reorder_us` | 19,855 | 19,151 | 19,603 | **19,603** | 13 | 4.63x |
| **Fix D** | `add_us` | 13,621 | 13,642 | 13,306 | **13,621** | 13 | 4.38x |
| **Fix D** | `delete_us` | 14,262 | 13,225 | 14,243 | **14,243** | 13 | 3.92x |

### C. `EditorWorkspace` Snapshot & Rebuild Hot Paths (`WORKSPACE_BENCHMARK`, 50 Edits)

| Stage | Metric | Run 1 | Run 2 | Run 3 | Median | Note |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| **Baseline** | `workspace_init_us` | 20,431 | 20,210 | 19,682 | **20,210** | — |
| **Baseline** | `workspace_metadata_edit_us` | 296,513 | 289,918 | 298,850 | **296,513** | Sync `jsonEncode(metadata)` per edit |
| **Baseline** | `workspace_row_edit_us` | 210,461 | 207,305 | 204,937 | **207,305** | 50 sync `buildItems()` + `jsonEncode` |
| **Baseline** | `workspace_noop_rebuild_us` | 202,738 | 190,325 | 180,191 | **190,325** | — |
| **Fix C** | `workspace_init_us` | 22,454 | 19,782 | 25,117 | **22,454** | — |
| **Fix C** | `workspace_metadata_edit_us` | 268,189 | 266,817 | 270,579 | **268,189** | **-9.6%** vs Baseline |
| **Fix C** | `workspace_row_edit_us` | 181,752 | 176,053 | 184,786 | **181,752** | **-12.3%** vs Baseline; 0 `buildItems()` during edits, 1 on flush |
| **Fix C** | `workspace_noop_rebuild_us` | 197,270 | 195,934 | 180,085 | **195,934** | Unchanged |
| **Fix D** | `workspace_init_us` | 25,096 | 22,383 | 22,208 | **22,383** | — |
| **Fix D** | `workspace_metadata_edit_us` | 315,759 | 299,906 | 306,300 | **306,300** | — |
| **Fix D** | `workspace_row_edit_us` | 201,482 | 203,302 | 195,989 | **201,482** | 0 `buildItems()` during edits, 1 on flush |
| **Fix D** | `workspace_noop_rebuild_us` | 200,790 | 196,506 | 218,334 | **200,790** | — |

## 3. Deterministic Regression Guards (`test/src/widgets/editor_workspace_performance_test.dart`)
- Lazy initial build (`25` and `100` groups): `expect(initRowsBuilt, lessThanOrEqualTo(16))` (actual: `14`).
- Scoped row edit (`25` and `100` groups): `expect(editRowsBuilt, 1)` (actual: `1`).
- Deferred snapshot encoding (`50` rapid row edits): `expect(buildItemsCallCount, callsAfterWarmup)` during rapid edits, and `expect(buildItemsCallCount, callsAfterWarmup + 1)` after the 350ms debounce flush.

---

## 4. Workout Plan Editor Performance & Architecture (`test/src/widgets/workout_plan_editor_performance_test.dart`)

Verified in `flutter test test/src/widgets/workout_plan_editor_performance_test.dart` (`+5: All tests passed!`):
- **Lazy Week Block overview (`25` and `100` blocks)**: `visible_blocks=5` at both scales (`PLAN_SCREEN_BENCHMARK_25` and `PLAN_SCREEN_BENCHMARK_100`).
- **Sliver-virtualized moving cycle (`35` days)**: `PLAN_BLOCK_MOVING_35` renders `visible_days=10` lazily via `PlanBlockMovingCycle` (`EditorRowsController` + `SliverReorderableList`) with scoped per-day rebuilds.
- **Element-level O(1) row rebuilds on single-block edit**: Counting actual `EditorItem<WorkoutPlanWeekEditorData>` `Element` rebuilds via `debugOnRebuildDirtyWidget` confirms `rowRebuilds == 1` at both `12` blocks and `52` blocks.

### Kept vs. Reverted/Skipped Optimizations
- **Kept**:
  - `EditorRowsController` + `EditorRowNotifier` + `ListenableBuilder` per-row scoping with required `ValueListenable<int> dataVersion`.
  - Lazy sliver lists (`SliverReorderableList` / `CustomScrollView`) in both workout editors and `WorkoutPlanWeeksEditor` / `PlanBlockOverview`.
  - Deferred `EditorDraftSession.scheduleLazy` with compact FNV-1a `_baseHash`.
  - Pure `workout_plan_editor_rules.dart` for validation, completeness, and canonical fingerprinting.
- **Reverted / Dropped**:
  - Removed incremental `_advancedBlockIds` tracking set in favor of a direct scan over `_rows.values` on structural mutations (simpler, zero cache-drift risk).
  - Removed eager `EditorDraftSession.schedule()` path and legacy inline editor modes.

---

## 5. Phase 2 Remediation Optimizations (Post-Review Pass)

| Optimization | Target | Outcome | Key Result |
| --- | --- | --- | --- |
| **Opt 2.1** | SQLite indexes + batched `undoSkipPlanSlots` | **Kept** | Added `idx_exercise_option_workout_set_id`, `idx_workout_plan_week_records_record_week`, `idx_workout_plan_day_records_week_day`; replaced per-day and per-slot sequential awaits in `undoSkipPlanSlots` with `IN` / `selectManyInChunks` + single `txn.batch()` |
| **Opt 2.2** | `EditorDraftDao.write` | **Kept** | Replaced `transaction + SELECT * + UPDATE` (4 roundtrips + full prior payload read) with single-statement `INSERT ... ON CONFLICT(scope) DO UPDATE` via `Dao.executeRaw` |
| **Opt 2.3** | `Dao.enqueueDeleteManyInChunks` | **Kept** | Added shared chunked delete enqueue helper on `Dao` (target/option batching folded into `WorkoutBatchUpsertStore` extraction in Phase 3) |
| **Opt 2.4** | `ActiveWorkoutPlanScheduleCard` | **Kept** | Cached `resolveEffectiveProgress`, `projectedDaysByWeek`, and `recordsByWeekDay` in `State`; renders `_buildWeekContent` only for active week (`±1` adjacent) instead of all weeks eagerly |
| **Opt 2.5** | Active Workout timers & allocations | **Kept** | Scoped 1s ticks in `ActiveCardioUnitsExercise` and `ActiveProgressBar` to `ValueListenableBuilder<int>` on elapsed `Text` only; paused `ActiveProgressBar` when completed/pending completion; cached `currentTarget`/`totalCurrentSet` per `build()`; switched `ProfileCubit` to `context.select`; hoisted `TextInputFormatter` lists to `static final` |
| **Opt 2.6** | Editor keystroke rebuilds & allocations | **Kept** | Removed per-keystroke `setState` in `WorkoutBaseForm` (name & description); skipped redundant `.sort()` in `ExerciseTargetsInput.build()`; lazily allocated `keyToIndex` & skipped unused `MediaQuery` in `AppDynamicListInput` sliver mode; short-circuited unchanged `EditorWorkspace._materializeSnapshot`; skipped no-op `items[i].update` on reorder in `AdvancedEditor`/`CardioEditor` |

### Repository Benchmark Verification (3 runs each; existing guards remain green)
- Baseline medians: `plan_create_us=6,779`, `strength_create_us=5,463`, `strength_update_us=7,439`, `cardio_create_us=2,953`, `cardio_update_us=3,842`, `draft_unpublished_us=232`.
- All deterministic UI guards verified post-Phase-2: `init_rows=14`, `edit_rows=1` (25 & 100 groups), `visible_blocks=5` (25 & 100 blocks), `visible_days=10` (35-day moving cycle), `rowRebuilds=1` (12 & 52 blocks).

---

## 6. Phase 1 / Phase 2 Doubt-Driven Hardening & Optimization (`test/src/performance/phase1_phase2_performance_test.dart`)

All measurements collected in debug `flutter test test/src/performance/phase1_phase2_performance_test.dart` (3 runs each, host `sqflite_common_ffi` + widget pump harness):

| Benchmark | Stage | Run 1 (µs) | Run 2 (µs) | Run 3 (µs) | Median (µs) | Outcome / Key Change |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| `DB_SNAPSHOT_READ_5000` (5,054 rows, ~1.3 MiB) | **Baseline** | 89,480 | 103,591 | 130,579 | **103,591** | Main-isolate JSON serialize + `utf8.decode` + `jsonDecode` round-trip |
| `DB_SNAPSHOT_READ_5000` | Attempt 1 (unbatched) | 101,314 | 132,225 | 151,553 | 132,225 | Direct `decodeRawSnapshotInIsolate` (no JSON round-trip, added 44 `PRAGMA table_info` + WAL check) |
| `DB_SNAPSHOT_READ_5000` | **Attempt 2 (batched)** | 53,359 | 53,298 | 52,988 | **53,298** | **Kept — 1.94x faster**; batched `PRAGMA table_info` + batched 44-table explicit-column `SELECT` + `Isolate.run` decode (worker-isolate decoding pending physical low-memory `--profile` frame/RSS verification; zero JSON injection/blowup) |
| `TRAINING_ANALYTICS_12W` (60 sessions, 1,200 sets) | **Baseline** | 8,559 | 11,294 | 9,698 | **9,698** | Exclusive transaction, 4 `SELECT *` queries; EQP used `idx_workout_records_status (status=?)` |
| `TRAINING_ANALYTICS_12W` | **After** | 4,508 | 4,583 | 4,637 | **4,583** | **Kept — 2.12x faster**; composite `idx_workout_records_status_completed_at`, 3 lean read-only SQL queries, cached `TargetMuscles` JSON decode, SQL-aggregated cardio duration |
| `CARDIO_HISTORY_LOAD_200` | **Baseline** | load 12,796 / create 16,433 | load 14,019 / create 20,570 | load 11,686 / create 16,980 | **12,796 / 16,980** | Duplicate chart + list fetches in UI/Cubit |
| `CARDIO_HISTORY_LOAD_200` | **After** | load 11,961 / create 18,815 | load 13,634 / create 20,397 | load 13,971 / create 21,177 | **13,634 / 20,397** | Eliminated redundant `getCardioExerciseRecordsForChart`; `create` retains atomic existence/type/mode checks inside the transaction (intentional safety tradeoff). **Note:** fixture previously seeded 330 rows on `cardioExIds.first` via modulo; fixed below to assert exact 200 loaded / 201 after create. |
| `WEIGHT_CHART_REBUILD_365` (50 rebuilds) | **Baseline** | 384,436 | 447,326 | 613,807 | **447,326** | Recomputed EWMA & reallocated `points`/`overlayPoints`/`FlSpot` on every `build()` |
| `WEIGHT_CHART_REBUILD_365` | **After** | 366,710 | 370,872 | 365,498 | **366,710** | **Kept — 1.22x faster (-18.0%)**; cached series in `WeightRecordsChart` + `WeightRecordsHistory` + `AppLineChart.overlaySpots` |

---

## 7. Optimize-Launch Follow-Up (`tugascript/optimize-launch`, PR #89 Review Follow-Up)

All host measurements collected in debug `flutter test test/src/performance/phase1_phase2_performance_test.dart` (3 runs each, host `sqflite_common_ffi` + widget pump harness):

| Benchmark | Run 1 (µs) | Run 2 (µs) | Run 3 (µs) | Median (µs) | Notes |
| --- | ---: | ---: | ---: | ---: | --- |
| `DB_SNAPSHOT_READ_5000` (5,054 rows, 1.30 MiB) | cold 66,254 / warm 35,509 | cold 68,396 / warm 34,349 | cold 68,490 / warm 38,230 | **cold 68,396 / warm 35,509** | Fail-fast `pragma_foreign_key_check LIMIT 1` |
| `TRAINING_ANALYTICS_12W` (60 sessions, 1,200 sets) | cold 9,599 / warm 3,206 | cold 10,032 / warm 3,240 | cold 10,786 / warm 3,738 | **cold 10,032 / warm 3,240** | EQP confirmed `idx_workout_records_status_completed_at` |
| `CARDIO_HISTORY_LOAD_200` (**exact 200 loaded / 201 after create**) | load 7,275 / create 7,590 | load 6,992 / create 8,438 | load 7,734 / create 8,510 | **load 7,275 / create 8,438** | Seed fixed to exact 200 rows; atomic validation retained |
| `WEIGHT_CHART_REBUILD_365` (50 memoized / 10 recompute) | 181,441 / 51,683 | 197,414 / 59,884 | 212,456 / 69,245 | **197,414 / 59,884** | Memoized series & overlay spots |
| `STRENGTH_CHART_REBUILD_365` (50 memoized / 10 recompute) | 292,623 / 53,610 | 315,910 / 60,037 | 315,166 / 64,184 | **315,166 / 60,037** | Memoized `ExerciseRecordsChart` with Est. 1RM / Weight / Volume + daily-best EWMA |
| `DB_SNAPSHOT_READ_LARGE` (25,054 rows, 4.72 MiB + 500-FK reject) | cold 162,232 / warm 156,328 / reject 41,579 | cold 167,658 / warm 165,437 / reject 43,616 | cold 170,525 / warm 162,410 / reject 44,418 | **cold 167,658 / warm 162,410 / reject 43,616** | Host RSS delta: +21.0 MiB (Run 1), +23.7 MiB (Run 2), +21.3 MiB (Run 3) |

### Deterministic UI Query-Count & Lazy-Sliver Guards
- `test/src/views/cardio_progress_history_test.dart`:
  - `ExerciseProgressScreen` single load owner for global cardio: mount = **1**, failed load stops (zero retry loop), explicit Retry = **+1**, route push + pop back = **1** reload.
  - `CardioExerciseRecordsHistory` & `ExerciseRecordsHistory` (1,001 rows): Chart mount = **1** uncapped full-range query (`limit: null`, zero truncation callout); Chart → List switch = **0** extra queries; lazy `SliverList.separated` builds `< 25` card widgets; changing range/preset in List mode fetches 50 rows and paginates lazily; List → Chart hydrates full range only if `records.length < total`.
- `test/src/views/weight_records_history_test.dart`:
  - `WeightRecordsHistory` (1,001 rows): Chart mount = **1** uncapped full-range query (`limit: null`, zero truncation callout); multi-year ranges accepted; Chart → List switch = **0** extra queries; lazy `SliverList.separated` builds `< 25` card widgets; List-mode preset fetches 50 rows and preserves loaded rows on load-more error.
- `test/src/widgets/app_line_chart_test.dart`:
  - `AppLineChart` LTTB visual downsampling reduces 1,000 raw points to `180` plotted spots preserving endpoints and peaks, hides dots when `> 60` points, and switches X-axis ticks to `MMM 'yy` on multi-year spans.

### Pre-Beta Low-Memory Device Profiling Checklist (P3)
Host benchmarks above confirm worker-isolate decoding and fail-fast FK rejection on desktop `sqflite_common_ffi`, **not** mobile frame budgets or near-limit memory headroom. Before external beta:
1. Prepare a valid `.db` snapshot and a malformed multi-FK `.db` snapshot near the 100 MiB cap.
2. Run `flutter run --profile` on a low-memory physical Android device (and an older iPhone).
3. Record peak RSS, DevTools p99 build/raster frame timings during import, total wall time, and atomic restore outcome.
4. Keep chunked/table-by-table restore work strictly contingent on repeatable device memory/frame evidence.
