# PR #95 · Entity photos · Builder handoff

**Request changes. Hold the merge.** An unfinished exercise photo replacement can erase the previous selection during draft recovery. Entity deletion can also commit before draft cleanup fails. The reference query can miss a surviving owner of a local file.

Reviewed [PR #95](https://github.com/tugascript/offline-myfitnesstale/pull/95) on `tugascript/entity-photos` at `c3b3f49cb6d86b44ea5536cc501e9d5f90b24e04` against `master` at `cb4343051d666c7d6d2d1413a047a5fbb3a153df`. The clean worktree matched GitHub's head before verification. The diff covers 63 files, with 4,237 additions and 628 deletions. Paths below are relative to the worktree. All three required findings concern changes introduced by this PR.

## Required before merge

### 1. High · Preserve the last valid exercise photo until replacement succeeds

**Trace** · `lib/src/ui/common/media/entity_picture_form_field.dart:180–216, 233–238, 259–268, 474–480` → `lib/src/ui/exercises/widgets/details/exercise_form.dart:802–819` → `lib/src/ui/exercises/screens/exercise_edit_screen.dart:118–123, 221–229, 570–573`.

Open an exercise with a saved photo URL. Select Upload and cancel the picker. Keep the draft, reopen it, and save. Switching modes emits a selection with a null picture before the user picks a file. The exercise form copies that null into the snapshot. If writing a replacement fails, the screen reapplies the snapshot that already lost the URL. The draft encodes an explicit null, so recovery treats the incomplete replacement as an intentional removal. Saving after recovery clears the original photo.

There is a second path to the same loss. Stage a local file in an exercise draft, switch to URL, and pause with an incomplete URL for longer than the 350 ms autosave delay. The invalid selection emits null. Overwriting the draft can delete its only file reference while the Upload tab still holds the URI. Switching back can then save a reference to a missing file. See `lib/src/ui/common/editors/editor_draft_session.dart:65–75` and `lib/src/data/repositories/core/editor_draft_repository.dart:91–97`.

**Builder change** · Keep the last valid selection in the snapshot until a valid URL, a successfully staged file, or explicit removal replaces it. Keep busy and validation notifications separate from committed photo changes. Wire the field's busy callback through the exercise save action and restore the last valid selection after cancellation or storage failure.

**Regression tests** · Inject a cancelled picker and a failed file write with an existing URL. Assert that recovery and save preserve the URL. Autosave a draft-only upload, enter an invalid URL, advance the debounce, switch back, and verify the file exists after reopening. Explicit Remove must still clear it. These paths were traced in source and need widget verification.

### 2. High · Commit each entity and its drafts in one SQLite transaction

| Repository under `lib/src/data/repositories/` | Operations |
| --- | --- |
| `exercises/exercise_repository.dart:1257–1274` | Exercise and `exercise:edit:<id>` |
| `workouts/workout_repository.dart:1101–1117` | Workout and `workout:<id>` |
| `workout_plans/workout_plan_repository.dart:834–851` | Plan, `plan:<id>` and `plan-mode:<id>` |

Each path commits the entity delete first. A later draft error returns an operation failure after the entity has disappeared. The remaining draft can point at a deleted entity, and a retry finds no entity to clean up. On the compatibility path, reading and deleting the draft also run separately when the caller omits the transaction.

**Evidence** · In a minimal in-memory SQLite fixture, a trigger aborted the draft delete. With the current statement boundaries, zero entities and one draft survived. Wrapping the same operations in one transaction preserved both rows. This was a SQLite failure-injection probe. The repository tests currently cover successful deletion at `test/src/repositories/picture_file_manager_test.dart:328`.

**Builder change** · Pass one transaction to the entity lookup, delete, draft consumption, and plan mode delete. Return the previous picture and consumed payload from the transaction. Run file cleanup after commit. Use the existing transaction arguments in `dao.dart:70,396` and `editor_draft_dao.dart:85–100`. Wrap standalone fallback read/delete in a transaction too.

**Regression tests** · Inject failure at draft deletion and again at plan mode deletion. Assert that the entity, drafts and files survive, then retry successfully. Exercise both SQLite branches and retain the shared-file assertions.

### 3. High · Make the reference check safe for equivalent paths

**Trace** · `lib/src/data/repositories/core/picture_file_manager.dart:46–74, 90–108, 159–166, 175–195, 210–217` and `lib/src/data/services/storage/local_file_storage_service.dart:547–564`.

The SQL filter searches raw JSON for the normalized target before Dart can decode and normalize each stored URI. This can exclude the last surviving reference. A zero count authorizes physical deletion.

**Reproduction** · Create a managed file at `sub/a.jpg` and reference it from two entities as `sub/a.jpg` and `sub/./a.jpg`. Delete the first entity. The second path resolves to the same file. The extracted Dart normalizer produced the same relative target for an equivalent pair of paths, while the PR's SQLite query returned zero candidates for the remaining row. The same mismatch occurs for `sub/x/../a.jpg`. A raw JSON escape such as `exercise\u005f100.jpg` also missed the literal underscore lookup. This affects noncanonical stored values. The normal upload generator produces flat, sanitized filenames.

**Builder change** · Make the final deletion decision against decoded, normalized references. One schema-v1-compatible option is to stream bounded batches of non-null references through a DAO, checking all pending cleanup targets together. Preserve the root containment checks. Treat an incomplete scan as a reason to retain the file.

**Regression tests** · Put the alias in a second entity and then in a draft. Verify the file survives while either owner remains, and disappears after the final reference is removed. Keep controls for bare filenames, managed absolute paths, literal wildcards and external paths.

## Performance and simplification

**Optional · Batch reference checks when an editor closes.** The SQL query uses six leading-wildcard searches. `rawQuery` materializes the results before Dart can stop at the first reference. The editor also holds every staged URI until cleanup, including URIs previously checked on draft replacement. See `picture_file_manager.dart:164–166`, `exercise_edit_screen.dart:95–101`, `workout_edit_screen.dart:195–201` and `workout_plan_edit_screen.dart:75–81`.

I ran the six-branch SQL from the PR against in-memory SQLite 3.50.2 with 1,000 photo-bearing workouts, 100 roughly 4 KiB drafts, and the indicated number of exercise records with null pictures. Each sample searched for absent filenames. The table shows median elapsed time after warm-up across nine samples. These are host SQL timings excluding Flutter, filesystem and device overhead.

| Exercise records | One lookup | Ten successive lookups |
| ---: | ---: | ---: |
| 1,000 | 0.38 ms | 3.43 ms |
| 10,000 | 0.45 ms | 4.65 ms |
| 50,000 | 1.07 ms | 11.39 ms |

`EXPLAIN QUERY PLAN` showed scans of all six tables. Consider checking a deduplicated set in one pass while fixing finding 3. Compare the same fixtures and record query count, elapsed time and peak rows buffered. Device frame time remains unmeasured.

**Optional · Simplify staged upload ownership.** The workout and plan create pages and edit screens each coordinate upload, busy state, unmount cleanup, and a staged URI set. Once the regression tests are in place, share the upload and release logic through the existing picture manager and a small editor helper. Keep entity inputs in their owning screens. In the exercise editor, replace the field-by-field snapshot reconstruction at `exercise_edit_screen.dart:126–143` with a picture-specific copy operation. The screen always supplies the staging callback, so the second byte-save branch at lines 307–326 is redundant for that caller. Check standalone form callers before removing their bytes fallback.

**FYI · Architecture and input handling.** The shared field and offline thumbnails consolidate UI behavior across features. The reference query binds parameters and escapes LIKE wildcards. The storage resolver checks containment for managed paths. The new six-table query in the repository belongs in the SQLite service layer under the project's DAO rules. The new exercise, workout and plan screens stage files through Cubits. The PR adds no packages or migration. Backups contain photo metadata only, which makes accidental local deletion especially consequential.

## Verification and merge gate

- **Passed on the reviewed head** · [GitHub Actions run 52415291042](https://github.com/tugascript/offline-myfitnesstale/actions/runs/52415291042) passed whitespace, formatting, static analysis, unit and widget tests, Android debug APK build, and the release signing guard.
- **Passed locally** · Dependency resolution, Dart formatting across 978 files with zero changes, `dart analyze`, `git diff --check`, and `git diff --check master...HEAD`. I used the cached SDK entry points after the Flutter launcher hit a read-only SDK cache.
- **Local runtime limits** · Flutter's local test server could not bind to loopback. Flutter reported 184 load errors before assertions ran. The isolated mutation inverted the positive-reference guard at `picture_file_manager.dart:216`. The focused Flutter run stopped at the SQLite native dependency download. The temporary copy was restored. Mutation coverage remains unverified. A separate SQLite and temporary-file model caught the inverted guard. The existing draft protection assertion is at `picture_file_manager_test.dart:216`.
- **Evidence limits** · The SQLite probes and extracted Dart path helpers ran independently of the app. The exercise workflow was source-traced. Device journeys, iOS builds and on-device profiling remain unverified.

**Ready for re-review when** all three fixes have focused regression tests, the standard checks pass on the updated head, and the builder confirms draft recovery after picker cancellation, failed replacement and explicit removal. Repeat the isolated mutation and confirm the draft protection test fails with the guard inverted and passes after restoration.
