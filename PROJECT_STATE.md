# My Fitness Tale: Current Project State

Entity model and file structure reviewed on 31 December 2026 on `master`
(`0.1.0+1`, `com.kiwiscript.myfitnesstale`). Test results below retain their
original dates.
This file records what the code does now. See
[README.md](README.md) for the product overview and [project.md](project.md)
for planned work.

## At a glance

My Fitness Tale is a local-first Flutter fitness tracker for Android and iOS.
The implemented app covers onboarding, profiles, equipment, strength and cardio
exercises, exercise progress, strength and cardio workouts, workout history,
weight tracking, weight goals, strength and cardio goals, multi-week workout
plans, foods, recipes, macro goals, daily nutrition tracking, and local
encrypted/compressed/JSON data and SQLite snapshot backups. Data is stored in
SQLite and all implemented offline features are completely free and do not
require a backend or account.

The app is suitable for continued development and simulator testing, with
production release signing keys, store provisioning, and physical-device checks
remaining before public release. Password-encrypted (`.emftbackup`),
GZIP-compressed (`.umftbackup`), plain JSON (`.json`), and standalone SQLite
database snapshot (`.db`) local export/import, scheduled cloud/local-folder
backups (Google Drive on Android, iCloud Drive on iOS, and Local Folder on both
platforms), and direct Onboarding cloud backup restore are implemented. Bundle
identifier `com.kiwiscript.myfitnesstale` (`0.1.0+1`) and release signing
wiring (`android/key.properties.example`) are in place; production signing keys,
Google Drive OAuth, Apple iCloud container provisioning, and physical-device
checks remain manual steps in [RELEASE.md](RELEASE.md).

Repository facts at this review:

- 779 Dart source files under `lib/`;
- 49 SQLite tables (`migrations` created before transactional schema setup, plus 48 domain/backup/draft/seed tables in the frozen v1 create schema, including `cardio_exercise_records`, `workout_set_exercise_targets`, `editor_drafts`, and `seed_packs`);
- database schema version 1 (44 exported user/app tables);
- app version `0.1.0+1` (`com.kiwiscript.myfitnesstale`), exact pinned direct dependencies in `pubspec.yaml`, brand icons & light/dark native splash screens generated via `tool/generate_brand_assets.sh`;
- bundled JSON seed assets under `assets/seeds/` (`equipment.json`, `exercises.json`, `workouts.json`, `workout_plans.json`, `foods.json`, `recipes.json`), loaded via `SeedAssetLoader` and tracked in `seed_packs` (including `source = local_json`);
- 4 selectable, dependency-aware starter data packs during onboarding (`fitness_library`, `workouts_and_plans`, `foods`, `recipes`), all enabled by default, with an additive-by-name **Starter Data Packs** section in **Profile → Settings** for installing skipped packs or applying pack updates without overwriting user-edited items;
- 203 host test files and 30 device journey files (plus the shared integration harness and helpers);
- GitHub Actions CI configured in `.github/workflows/ci.yml` (format, analyze, host tests, Android debug APK build);
- no backend implementation in the current working tree.

## Editor UX & Complex Workout Authoring (`tugascript/editor-ux-and-complex-workouts`)

Resolved four workout and workout-plan editor UX bugs with zero SQLite schema
changes (schema v1 remains frozen at 49 tables) and zero new dependencies:

- **Fast return to Home**: Added an explicit `Icons.home_outlined` action in `AppScaffold` (`showHomeButton`, `homeEnabled`, `onHome`, `AppScaffold.navigateHome`) rendered on pushed routes at depth ≥ 2 from Home (`pageIndex >= 2` or imperative routes over depth ≥ 1) and nested `openEditorForm` pages. Added `AppHomeNavigationScope` (wired in `lib/my_app.dart` to suppress Home inside `LogNutritionScreen` and its descendants), `EditorWorkspaceController` / `EditorWorkspaceScope` (`EditorWorkspaceHomeBridge`), and `homeResetToken` on `MainNavigationScreen` (passed via `router.go('/', extra: Object())`) so returning Home always resets to tab index `0`. Added draft-aware Home confirmation prompts on `EditorWorkspace`, `DraftFormScaffold`, and nested `openEditorForm` pages (offering honest `"Discard form edits, keep outer draft"` vs `"Discard everything & go Home"` when both nested and outer editors are dirty), and kept the button hidden on active workout sessions, nutrition logging, workout targets, record forms, and profile creation.
- **Drag-proxy gap fix**: Fixed the white gap overflowing dragged cards in `AppDynamicListInput` on both `ReorderableListView.builder` and `SliverReorderableList` via a transparent `_proxyDecorator` with owner-scoped `_DragProxyScope`, `_SliverDragChildGlobalKey` preserving sliver child `State` across drags, `primary: false` on the box list, uniform `bottom` spacing with an add-button spacer, `ListenableBuilder` outside `AnimatedBuilder`, zero-duration `Material(type: MaterialType.card, surfaceTintColor: Colors.transparent)` for `cardWrapped: true`, and `PhysicalModel` + `DecoratedBox` for `cardWrapped: false`.
- **Complex workout authoring**: Extended `complex_set_editor_rules.dart`, `AdvancedEditor`, `AdvancedSetEditor`, and `CloneExerciseMappingModal` with unified multi-select `Select` mode (`Clone` / `Delete` / `Cancel`) supporting cloning **Same exercise(s)** (all set types, keeping exercises and targets) or **Different exercise(s)** (1 unique source via multi-select `SetExerciseSearchModal`, 2+ unique sources via swap/chain-safe `CloneExerciseMappingModal`, clearing targets/alternatives only on changed slots), plus bulk delete with confirmation and Undo. Removed overlapping per-row overflow clone actions and `AppDynamicListInput.extraMenuActions`. Moved Drop/Pyramid exercise and alternative selection to a top-level shared `ExerciseSelectionButton` + `AlternativeExercisesInput` with locked step sheets and `"Working Set"` / `"Drop N"` / `"Step N"` labels. Added optional `DropWeightCalculatorModal` (`"Weight drops (%)"`) supporting step-by-step compounding vs cumulative reductions, gym-practical rounding (`0.5 kg` / `1.0 lb`), override replacement warnings, and per-step rep preservation.
- **Uniform delete confirmation + Undo**: Standardized all 9 editor list-item delete paths (`BasicEditor`, `AdvancedEditor`, `AdvancedSetEditor`, `CardioEditor`, `CardioSetEditor`, `WorkoutPlanWeeksEditor`, `PlanBlockMovingCycle` + `PlanBlockOverview`, `PlanBlockFixedSchedule` + `PlanBlockOverview`, `WorkoutPlanDayEditor`) onto `confirmEditorItemDelete` + post-removal `AppDynamicListInput.onDeleted` + one-shot, dispose-safe `EditorUndoSnackBarController` (backed by `AppSnackBar` per-messenger `Expando<int>` token and `clearSnackBars()` without leaking `ScaffoldMessenger` outside `core/design_system/`). Removed obsolete `workout_editor_helpers.dart`.
- **Tests & Verification**: Added `test/src/widgets/workout_editor_complex_and_delete_test.dart` and expanded `test/src/design_system/design_system_test.dart`, `test/src/widgets/editor_regressions_test.dart`, and `test/src/widgets/editor_workspace_and_plan_overview_test.dart`. Full baseline passed: `dart format` (`0 changed`), `dart analyze` (zero issues in modified files; 3 pre-existing infos in untouched `editor_workspace.dart`), `flutter test` (`2000` passed, `1` skipped, `0` failed, including `design_system_guard_test.dart`), and `git diff --check`.

## First Public Beta Release Readiness (`tugascript/first-release-readiness`)

Closed the remaining in-repo technical, legal, and documentation gaps for the `0.1.0+1` public beta (`com.kiwiscript.myfitnesstale`) with zero SQLite schema changes and zero new dependencies:

- **iOS Privacy Manifest**: Added `ios/Runner/PrivacyInfo.xcprivacy` declaring `NSPrivacyTracking = false`, zero collected data types, `NSPrivacyAccessedAPICategoryUserDefaults` (`CA92.1`), and `NSPrivacyAccessedAPICategoryFileTimestamp` (`C617.1`, `DDA9.1`, `3B52.1`), wired into `ios/Runner.xcodeproj/project.pbxproj` (`PBXFileReference`, `PBXBuildFile`, `Runner` group, `PBXResourcesBuildPhase`). `ITSAppUsesNonExemptEncryption` remains intentionally unset pending App Store Connect export-compliance confirmation (documented in `RELEASE.md`).
- **Android R8 / ProGuard**: Added tight `android/app/proguard-rules.pro` (`ScheduledBackupWorker` constructor + `youtube_player_android.pigeon.**` JNI companion classes) and explicitly enabled `isMinifyEnabled = true` and `isShrinkResources = true` in `android/app/build.gradle.kts` (`buildTypes.release`) while preserving the fail-closed release signing guard.
- **In-app About & Legal UI**: Added `AboutSection` (`lib/src/ui/home/widgets/profile/about_section.dart`) mounted inside `SettingsConfig` at `_mountedStage >= 4`, displaying version (`LocalCrashLogService.appVersion`), GPLv3 / zero-telemetry notice, selectable Corresponding Source URL, an offline **Privacy & Data** modal (`AppModal`), and **Open-source licenses** (`showLicensePage`). Bundled `LICENSE`, GPLv3 Section 7 `APPLE_APP_STORE_EXCEPTION.md`, `THIRD_PARTY_LICENSES.md`, and font OFL texts (`Major Mono Display`, `Roboto Mono`) loaded concurrently with `cache: false` in `LicenseRegistry`.
- **Public repo docs & templates**: Simplified `README.md` for human readers with Free vs Paid phases and an expanded Mermaid ER diagram; reconciled `project.md`, `CONTRIBUTING.md`, and `RELEASE.md`; added `SECURITY.md`, `CHANGELOG.md`, and `.github/ISSUE_TEMPLATE/{config,bug_report,feature_request}.yml`.
- **Tests**: Added `test/src/views/about_section_test.dart`, `test/src/architecture/release_readiness_guard_test.dart`, and updated `test/src/ui/home/main_navigation_first_tap_perf_test.dart` for Frame 4 `AboutSection` staging.

## Database, Migration, & Local Observability Logging (`tugascript/database-and-observability-logging`)

Improved local-only diagnostic visibility across SQLite migrations, database lifecycle, background backups, notifications, seeds, and onboarding with zero third-party telemetry, zero PII/secrets in logs, and zero SQLite schema changes:

- **Error & stack-trace preservation**: Added shared `formatLogRecord(LogRecord)` in `lib/src/utils/log_formatting.dart` (zero-`StringBuffer` fast path when no error/stack trace is attached) and wired it into `lib/main.dart` and `kDebugMode`-gated `backup_background_entrypoint.dart` so `LogRecord.error` and `LogRecord.stackTrace` are preserved in debug without leaking unsanitized exceptions in release builds.
- **`DatabaseHelper` & migration up/down logging**: Consolidated `Logger('Database')` to a single `static final _logger` field and removed redundant wrapper logs from `main.dart` and `DatabaseHelper.initialize()`. Added structured, `isLoggable`-gated lifecycle, timing, and failure logging for `_initDb()` (path at `FINE`), `_onConfigure()` (SQLite version, journal mode, capability flags), `_onOpen()` (`create`/`upgrade`/`downgrade`/`up_to_date`), `_ensureBaselineMigrationRecord()`, `_onCreate()`, `_onUpgrade()` (upgrade plan, per-step up start/complete/duration), `rollbackTo()` & `_onDowngrade()` (invalid target warnings, downgrade plan, per-step down start/complete/duration), `_requireMigration()`, `_recordMigrationFailure()`, `exportSnapshotTo()` (`vacuum_into` vs `wal_checkpoint_copy` using basename only, with unified outer `try/catch` cleanup), `_copyDatabaseWithCheckpoint()` (WAL busy retries and exhaustion), `disableInsertReturning()`, and `assertNotInActiveTransaction()`.
- **Core service & repository observability**: Added `isLoggable`-gated outcome/duration logging to `Dao.startTransaction()`; entry-point attribution (`background`/`manual`/`foreground`), stale-run reaping, pre-delete pruning logs, and code-only destination-error warnings to `ScheduledBackupCoordinator`, `backup_background_entrypoint.dart`, `BackupSchedulerService`, `backup_destination.dart`, `LocalFolderBackupDestination`, and `ICloudBackupDestination` (without logging passkeys, bookmarks, or URIs); per-reminder error logging and sync summary counts to `LocalNotificationsService`; pack/duration logging to `SeedRepository` and `OnboardingRepository` (no PII); and directory-lookup warning logging to `LocalCrashLogService.listCrashLogs()`.
- **Tests**: Added `test/src/utils/log_formatting_test.dart`, `test/src/services/database_helper_logging_test.dart` (with `PRAGMA busy_timeout = 0` in the WAL busy retry test), `test/src/services/observability_logging_test.dart` (including Android SAF `disconnect()` warning & `formatLogRecord` non-leak checks), and transaction logging coverage in `test/src/services/dao_transaction_test.dart`.

## Live Debounced Search, SQLite Transaction Guards, & UX Guidelines (`tugascript/ux-live-search-and-sqlite-guards`)

Completed all three UX hardening items with zero SQLite schema changes (schema v1 remains frozen at 49 tables) and zero new package dependencies:

- **Agent UX documentation**: Added root [UX_GUIDELINES.md](UX_GUIDELINES.md) (grounded in Apple HIG, Material Design 3, NN/g, and WCAG 2.2 AA) and cross-linked it from [AGENTS.md](AGENTS.md) and [DESIGN_SYSTEM.md](DESIGN_SYSTEM.md) without duplicating visual tokens.
- **SQLite active-transaction Zone guardrails**: Added dev/test-time (`assert`-gated, zero release-mode overhead or enforcement) `Zone`-based active-transaction re-entrancy guards in `DatabaseHelper` (`_ActiveTransactionToken`, `assertNotInActiveTransaction()`, `isManagedDatabase()`, non-`async` `runWithActiveTransactionZone` / `runWithActiveTransactionZoneIfNeeded`, `disableUpsertForTesting()`, and `resetForTesting()` cleanup). Guarded `Dao`, `JoinDao`, `EditorDraftDao` (including cold-start ordering and deduplicated SQL), `runInTransactionOrSavepoint`, and `PictureFileManager.deleteIfUnreferencedResult` (removing double root resolution, error masking, and catching `StateError` outside `try/catch`), and moved `SeedRepository` pack-version resolution before transactions via `Result`-returning `resolveAllPackVersions()` with `try/finally` cache cleanup in `OnboardingRepository`. Documented `BackupConfigStore` / `ScheduledBackupCoordinator` as in-process transactions with best-effort compensating rollback on thrown error (not power-loss crash atomicity). Enforced by `test/src/architecture/sqlite_transaction_guard_test.dart` and `test/src/services/sqlite_transaction_deadlock_test.dart` (12 runtime cases).
- **Live debounced search without blocking the main thread**: Added `Debouncer` (`lib/src/utils/debouncer.dart`, 250ms default, post-dispose safe), `LiveSearchField` (`ValueListenableBuilder`-scoped input updates, immediate `TextInputAction.search` commit bypassing duplicate suppression for error retry and dismissing the soft keyboard, zero per-keystroke parent `setState`), and `LiveSearchResultsFrame` (stable `Stack(fit: StackFit.passthrough)` dimming + `IgnorePointer` + indeterminate `AppLinearProgressBar` for same-tab replace refreshes). Deleted `AppSearchButton` and its export from `design_system.dart`. Added `isRefreshing` to `AppPaginatedList` and `enabled` to `FavoriteCheckbox`.
- **Off-main-thread row decoding & trimming**: Added pure-Dart `lib/src/data/utils/isolate_mapper.dart` (`kJsonModelIsolateThreshold = 64`, `kFlatModelIsolateThreshold = 128`, Zone-scoped `runWithIsolateMapperConfig`, `decodeRowsInIsolate`) and wired `isolateDecodeThreshold` + consistent `name.trim()` across the search/selection repository paths (keeping zero-JSON child rows `FoodPortion` and `CardioExercise` synchronous to avoid counterproductive isolate spawns). Preserved exact `ServiceError.description` parity between sync and isolate decoding.
- **State/Cubit & UI coverage**: Added `ListLoadKind` (`replace` / `append`), `pending*LoadKind`, `active*Query` (preserved on error), `isLoadingEquipmentsSelection`, `isSelectionLoading`, and list-scoped loading getters across all 5 State/Cubit pairs (`Exercise`, `Workout`, `WorkoutPlan`, `Food`, `Recipe`). Migrated all 6 search forms (including `ModalSearchFormController`), all 6 list screens + list widgets + `EquipmentDetailsScreen`, all 3 builder modals, and `LogNutritionSearchList`. Added `test/src/data/search_isolate_mapping_test.dart` and `test/src/widgets/live_search_performance_test.dart`.
- **First-tap bottom-nav responsiveness**: Pre-warmed all active and inactive `ThemedSvgLoader` nav icon entries in `svg.cache` post-frame inside `AppBottomNavBar` (with `enableSkeletonReplace: false`), deferred off-screen neighbor weeks by 1 frame in `ActiveWorkoutPlanScheduleCard`, removed eager `allowImplicitScrolling: true` from `MacroTackerScopeWidget`'s `PageView`, replaced `EditableText`-backed `AppTextFormField` inside `AppDatePickerField` / `AppTimePickerField` with lightweight `PickerFieldFrame` (`FormField<String>` + `InkWell` + `InputDecorator` + `Text`), bypassed `AppSkeleton` in `MacroTrackerContent` when `isLoading == false`, deferred initial `_loadTrackerData()` in `MacroTrackerScreen` by 1 frame via `addPostFrameCallback`, and staged `SettingsConfig` subsections 1 per frame across 4 frames while preserving lazy tab mounting in `MainNavigationScreen`. Added regression tests in `test/src/ui/home/main_navigation_first_tap_perf_test.dart`.
- **Verification**: Full host test suite passed (`1910` passed, `1` skipped, `0` failed), `dart analyze` clean, and `dart format` / `git diff --check` clean.

## Library Fallback Visuals, `empty_search.svg`, & Home 7-Day Cadence Grid (`tugascript/library-visuals-and-cadence`)

Completed the deferred functional visual layer with zero SQLite schema changes and zero new dependencies:

- **50 total blueprint SVGs (18 existing + 32 new)**: Added 32 new assets under `assets/svgs/` (`empty_states/empty_search.svg`, 6 `cardio/`, 14 `equipment/`, 11 `nutrition/`), all `< 4 KB`, square-capped, miter-joined, corner-tick-free, with no `#E5E5E5` fills on thumbnail categories, registered in `pubspec.yaml` and `THIRD_PARTY_LICENSES.md`. Restyled `assets/svgs/muscles-front-back.svg` to sharp angular polygonal anatomy (`stroke-width="5"`, preserving all 19 leaf `<path id="$id" fill="#454545" .../>` elements). Set `svg.cache.maximumSize = 256` at startup in `lib/main.dart`.
- **Design-system primitives**: Added `musclePrimary`/`muscleSecondary`/`muscleNeutral`/`muscleOutline` to `AppColorsExtension`; added `backgroundColor`, `borderColor` (default `colors.border`), `resolveSize`, and `resolveInnerSize` to `AppThumbnailFrame`; added read-only `AppCadenceGrid` (`AppCarousel.getDryLayout`-safe, per-cell `Skeleton.replace`, `Semantics(container: true)`, shape-distinct `scheduled`/`optional` cells, vector-dash `empty` cell); defaulted `AppEmptyState.list` to `assets/svgs/empty_states/empty_search.svg` when neither `illustration` nor `icon` is passed.
- **Common domain visuals (`lib/src/ui/common/visuals/`)**: Added `EntityVisualThumbnail`, `MiniMusclesThumbnail` (caches `MusclesSvgLoader` in state), `CardioSvgResolver`, `EquipmentSvgResolver` (0 generic fallbacks across all 52 seeded equipment items and 7 seeded cardio exercises), `ExerciseVisualThumbnail`, `WorkoutVisualThumbnail`, `EquipmentVisualThumbnail`, and `FoodCategoryThumbnail` (exhaustive across all 14 `FoodCategory` values). Added optional lazy frameless `errorFallbackBuilder` to `AppPicture` / `EntityThumbnail` (with `EntityThumbnail` intentionally using `AppThumbnailFrame`'s default responsive `thumbnailSize` so photo cards match SVG fallback card dimensions) and optional `neutralMuscleColor` / `outlineColor` to `MusclesSvgLoader`.
- **Library cards & Home `ActivePlanWidget`**: Wired leading visual thumbnails across all 6 library cards (`ExerciseCard`, `EquipmentCard`, `WorkoutCard`, `WorkoutPlanCard`, `FoodListItemWidget`, `RecipeListItemWidget`). Added single-index `WorkoutPlanScheduleUtils.resolveWeekCadence(..., {DateTime? now})` and rendered `Week N` + `AppCadenceGrid` + `WorkoutVisualThumbnail` + accurate `"Today's Workout"` vs `"Next Workout"` labeling on Home's `ActivePlanWidget`. Cleaned up explicit empty-state icons on `WorkoutPlansList` and `NutritionTimelineWidget`.

## Entity Photos & Reference-Counted Picture Lifecycle (`tugascript/entity-photos`)

Wired optional user-attached photos (`PictureDto` / `PictureData`) end-to-end with zero SQLite schema changes and zero new dependencies:

- **Reference-counted local storage (`PictureFileManager`)**: Manages `<appDocs>/pictures/` across all 5 JSON-picture tables (`equipment`, `exercises`, `exercise_records`, `workouts`, `workout_plans`) plus `editor_drafts`. Normalizes bare filenames vs managed absolute paths (rejecting `..` traversal and external paths), protects files shared across duplicated entities or saved drafts, and cleans up unreferenced files on replace, delete, or draft discard. `EditorDraftRepository.delete` uses a single-hop fast path for non-picture draft scopes (`food:`, `recipe:`, `macro_goal:`, `plan-mode:`).
- **Shared media primitives**: Added `AppThumbnailFrame` + `AppSizes.compactThumbnailSize` (`core/design_system/`), extended `AppPicture` with `showBorder`, `compactFallback`, `cacheWidth`/`cacheHeight` (list/player pass `cacheHeight` only to avoid `ResizeImagePolicy.exact` squashing), `allowNetwork`, and `AppPicture.hasValidPicture`, and added `EntityPictureFormField` (`common/media/`).
- **Editors, drafts, & Cubits**: Added `savePictureBytes` and `deletePictureIfUnreferenced` delegating helpers on `ExerciseCubit`, `WorkoutCubit`, and `WorkoutPlanCubit`. Refactored `EquipmentForm` onto `EntityPictureFormField(keyPrefix: 'equipment-photo')` (removing modal-side delete in favor of repository cleanup) and wired `EntityPictureFormField` + staged URI cleanup + draft metadata `'picture'` persistence + `comparePicture: true` unchanged checks across Exercise, Workout, and Workout Plan editors.
- **Offline-safe display surfaces**: Detail headers (`ExerciseHeaderCard`, `WorkoutHeaderCard`, `WorkoutPlanHeader`) keep `allowNetwork: true`. List cards (`EquipmentCard`, `ExerciseCard`, `WorkoutCard`, `WorkoutPlanCard`), Home "Today's Workout" (`ActivePlanWidget`), and Live Workout Player (`ActiveExerciseCard`, `ActiveCardioExerciseCard`) suppress `PictureStorage.network` photos and render local photos with `allowNetwork: false`.

## Functional Visuals Pilot (`tugascript/functional-visuals-pilot`)

Added a pure-UI geometric visual layer with zero SQLite schema changes and zero new package dependencies:

- **Design-system primitives (`lib/src/ui/core/design_system/`)**: `ThemedSvgLoader` (`ColorMapper` mapping `#FF6B00`, `#111111`, `#777777`, `#E5E5E5` with primitive `Color` fields and `SvgAssetLoader` cache-key isolation), `AppIllustration` (`emblem` / `emptyState`), `AppSegmentedGauge`, `AppStackedRatioBar` + `AppRatioSegment`, `AppEmptyState(illustration:)`, and responsive visual sizing getters on `AppSizes`. All `CustomPaint` gauges avoid `LayoutBuilder` (`AppCarousel.getDryLayout`-safe), use `Skeleton.replace` for `skeletonizer 3.0.0`, expose `Semantics(container: true)`, isolate animated repaints via `RepaintBoundary`, and bypass `TweenAnimationBuilder` when `MediaQuery.disableAnimationsOf(context)` is `true` or `animate: false`.
- **Curated blueprint SVGs (7 files, 100% original GPL-3.0 geometric compositions)**: `assets/svgs/categories/{workout_plans,weight_goals,exercises,nutrition}.svg` (`64×64`) and `assets/svgs/empty_states/{empty_workout_plan,empty_macro_goal,empty_meals}.svg` (`160×100`), documented in `THIRD_PARTY_LICENSES.md` and registered via `LicenseRegistry.addLicense` in `lib/main.dart`. Every SVG is referenced by live UI and validated by `test/src/ui/common/visuals/asset_bundle_integrity_test.dart`.
- **Unified macro colors (`MacroColors` + `MacroRatioStrip`)**: Standardized P/C/F to `info` (blue) / `accentTeal` (teal) / `accentPurple` (purple) across all 5 nutrition widgets (`MacroTrackerDayWidget`, `CurrentMacroGoal`, `MacroPreviewCallout`, `FoodDetailsWidget`, `RecipeDetailsWidget`), keeping Calories on brand orange (`primary`/`primaryEmphasis`) and freeing `warning`/`danger` for overfill/errors.
- **Screen & card upgrades**: Home Quick Actions blueprint emblems, contrast-fixed Home Active Plan/Macro Goal inner banners (`surfaceVariant` + `3px` `primaryEmphasis` left border), Home/Plan/Macro Tracker empty-state illustrations (keeping Today's current-hour meal quick-log row intact), `AppSegmentedGauge` on Active Plan & Macro Tracker (with unclamped calorie overfill `+N kcal` badge), `WaterLevelGauge` on Water Intake, sharp square `ProfileHeader` monogram with corner ticks and grapheme-safe `.characters` initials, color-coded `P:`/`C:`/`F:` summaries + slim `MacroRatioStrip` on `FoodListItemWidget` & `RecipeListItemWidget`, and Material icons replacing raw emojis on `WorkoutPlanCard` & `WorkoutPlanHeader`.

Backup foundations were updated on 16 November 2026 after commit `38ab351`,
local JSON data export was added on 4 December 2026 on branch
`tugascript/add-json-exports-imports`, and password-encrypted (`.emftbackup`) /
GZIP-compressed (`.umftbackup`) binary backups were added on 7 December 2026.
The create schema registers `backups`, `backup_configs`, and `backup_passkeys`
with their indexes. `BackupPasskeys` stores only Argon2id PHC verification
hashes (`sodium` `SodiumSumo` `pwhash.str`, 64 MiB memory, 3 operations), and
manual encrypted exports never persist passkeys or derived keys. Scheduled
encrypted backups store the passkey strictly on-device in hardware-backed
`SecureStorageService` (see OS backup exclusions below).
All SQLite models and `JsonData` helpers implement `toJson()` and `fromJson()`.
`BackupRepository` supports exporting all 44 user/app data tables (omitting
`migrations`, `editor_drafts`, `backup_configs`, `backup_passkeys`, and
`backups`, and including `seed_packs` and `cardio_exercise_records`) atomically
inside a SQLite transaction to:
- `.emftbackup` (v1 binary `MFTB` header, flags `0x03`, GZIP level 3, random
  16-byte salt, random 24-byte nonce, Argon2id 64 MiB / ops 3 / 32-byte key,
  XChaCha20-Poly1305 IETF AEAD with full 46-byte header as AAD, `SecureKey.dispose()`,
  executed in a single worker isolate);
- `.umftbackup` (v1 binary `MFTB` header, flags `0x02`, GZIP level 3, executed
  in a worker isolate); and
- plain `.json` (`exportDataToJson()`).
Separately, `BackupRepository.exportDatabaseSnapshot()` exports a standalone
SQLite `.db` snapshot (via `VACUUM INTO` with a WAL checkpoint fallback) that
scrubs `backup_passkeys` (with `PRAGMA foreign_keys = ON` and
`PRAGMA secure_delete = ON` so `backups.backup_passkey_id` is set to `NULL`
and freed pages are zeroed without a second full-DB `VACUUM`) while
retaining all 44 user/app tables plus `migrations`, `backup_configs`, and
`backups` metadata.
Exports stage files under `<appDocs>/exports/` via `LocalFileStorageService`,
invoke `presentExportFile` (Android SAF `ACTION_CREATE_DOCUMENT` / iOS
`UIActivityViewController`), and clean up staging files afterward. `BackupCubit`
and `BackupState` are provided at the app root and wired to `"Export data"`
(opening `ExportDataModal` and `BackupPasskeyModal` for encrypted exports) and
`"Database snapshot"` in Profile's `DataExport` widget.
On import, `BackupRepository.pickImportBackup()` and
`importBackupFromStagedFile()` stage files via `LocalFileStorageService.pickImportBackupFile()`
(Android SAF `ACTION_OPEN_DOCUMENT` returning `OpenableColumns.DISPLAY_NAME` /
iOS `UIDocumentPickerViewController` returning `sourceURL.lastPathComponent`
over `myfitnesstale/file_import`), enforce strict extension + `MFTB` header +
GZIP magic (`0x1F 0x8B`) agreement, authenticate/decrypt and stream-decompress
with 50 MiB compressed / 100 MiB decompressed limits in a worker isolate before
touching SQLite, restore all 44 tables atomically in FK-safe order with
`PRAGMA foreign_key_check`, and clean up `<appDocs>/imports/`.
Standalone `.db` SQLite snapshots are also accepted on import via read-only
`BackupDbSnapshotReader` validation and the same atomic
`_restoreDecodedImport` path (see `docs/BACKUP_FORMAT.md`).
`OnboardingScreen` exposes `"Import data"` (`ImportDataModal` +
`CloudBackupPickerModal` for Google Drive / iCloud Drive restore +
`ImportPasswordModal` for `.emftbackup` decryption with retry on wrong password).
Scheduled backups are wired in `BackupSettingsConfig` (Daily/Weekly/Monthly,
platform-scoped Google Drive / iCloud / Local Folder, Wi-Fi-only toggle for
cloud providers, optional encryption with passkey change, error/reconnect
callout, `"Back up now"` trigger, 7-backup rolling retention, Android WorkManager
+ iOS `BGProcessingTask` background workers, and foreground launch/resume
catch-up).

Android backup rules exclude the secure-storage plugin's encrypted
preferences, wrapped keys, and configuration files as well as plaintext JSON
exports/imports under `app_flutter/exports` and `app_flutter/imports` from
legacy backup and Android 12+ cloud backup/device transfer. On iOS,
`LocalFileStorageService` sets `NSURLIsExcludedFromBackupKey` on `exports/`,
`imports/`, and staged export/import files via a native method channel. Other
app data retains its existing OS backup behavior. When scheduled encrypted
backups are enabled, the passkey is stored strictly on-device in hardware-backed
`SecureStorageService` (`first_unlock_this_device` without iCloud Keychain sync
on iOS; Android Keystore excluded from OS backup) so background jobs can produce
standard `.emftbackup` files; disabling scheduled encryption/backups or
completing a restore deletes the stored passkey immediately. Manual encrypted
exports still never persist passkeys.

## Implemented capabilities

### Home active plans

- Workout plan (`ActivePlanWidget`) and active macro goal (`ActiveMacroGoalWidget`)
  cards share a horizontally swipeable carousel with tappable line indicators
  above Workout and Macros labels and one static “Active plans” heading;
  both empty slides remain available.
- The selector spans the card width, with equal-width Workout and Macros
  buttons and full-width line indicators. The empty workout card offers a
  Browse Plans button linking to the workout plans library; the empty macro goal
  card (`EmptyMacroGoal`) offers a Set Macro Goal button linking to macro goals.
- Feature Cubits remain independent (`WorkoutPlanRecordCubit` and
  `MacroTrackingCubit`). Both cards stay mounted and the carousel
  stretches both cards to the taller card's natural height, including at large
  text scales.
- The active macro goal card uses the workout card's spacing, themed highlight,
  and empty-state styling. Tapping an active macro goal card opens the macro
  tracker.

### Home shortcuts

- Quick Actions has four categories: Workout Plans, Weight Goals,
  Exercises, and Nutrition. Their modal bottom sheets expose all
  fourteen entries, including Exercise Progress as the entry to records and Training Analytics.
- Menus have a title, close button, destination icons and chevrons. They support
  swipe, outside-tap, and system Back dismissal; selecting a destination closes
  the sheet completely before opening the existing routed page.
- Quick-action sheets have square corners; Foods uses a generic food icon.
- Home category cards use theme-adapted blueprint SVG emblems (`assets/svgs/categories/`); submenu destinations retain Material icons.
- The bottom navigation bar uses `AppBottomNavBar` with 2-state blueprint SVGs (`assets/svgs/navigation/`) and a sharp RTL-aware top active indicator bar; `lib/src/ui/` enforces zero emojis (excluding text checkmark `\u2713`).
- Empty history sections across weight, exercise, cardio, strength/cardio goals, macro goals, workout, and workout plan history screens center vertically and horizontally in remaining viewport via `SliverFillRemaining(hasScrollBody: false)`.
- Back returns directly to Home with its scroll position retained. Category
  cards use at most two columns, falling back to one on narrow screens or with
  large text. Sheets size to content and scroll when necessary.
- Home has no separate History section. Workout History and Workout Plan History
  appear in the Workout Plans quick-action menu, opening the respective libraries
  to select an item and review its history. Exercise Progress and Weight Records
  remain in their corresponding quick-action menus. Reminder preferences remain
  outside these four feature groups.
- Removed the unused History section, former Activity screen, obsolete workout
  and plan widgets, unused error-screen components, and empty settings widget file.
  Activity-only tests were removed; current quick-action navigation and responsive
  coverage remains in the grouped-menu and Home tests.
- Cleanup verification on 21 October 2026: 327 host tests passed and one skipped;
  dependency resolution, repository-wide formatting, and whitespace checks passed.
  Import traversal from `lib/main.dart` found no unreachable Dart files under `lib/`.
  `dart analyze` stalled without diagnostics and was stopped; analysis remains
  unverified for this cleanup.

### Onboarding and settings

- Creates a single local profile, system settings, reminder preferences, and
  seed data in one transaction.
- Optionally installs 4 starter data packs (`fitness_library`, `workouts_and_plans`,
  `foods`, `recipes`), all enabled by default, with an additive-by-name
  **Starter Data Packs** section in **Profile → Settings** for installing
  skipped packs or applying pack updates without overwriting user-edited items.
- Marks setup complete only after every other write succeeds.
- Preserves the form after failure and supports a clean retry.
- Saves profile, theme, units, and both reminder switches.
- Shows save errors while keeping the Profile screen available. Failed profile
  edits stay in the form so they can be retried.

Enabling any reminder (workouts, macro tracking, or weight records) first requests
notification permission through the existing `ProfileCubit` permission flow. Only a
granted result saves the enabled preference; denial leaves it unchanged and shows
settings guidance. Disabling reminders does not request permission. Reminder
controls are disabled during the permission request/update, and responses after
widget disposal are ignored.

Reminder switches, clock times, and weekly weekday selections schedule,
reschedule, and cancel recurring local OS notifications on Android and iOS via
`LocalNotificationsService` (`flutter_local_notifications` + `timezone` +
`flutter_timezone`): daily reminders for workouts (ID `1001`) and macro
tracking (ID `1002`), and a weekly reminder for weight records (ID `1003`).
Android uses `AndroidScheduleMode.inexactAllowWhileIdle` with
`ScheduledNotificationReceiver` and `ScheduledNotificationBootReceiver`
(`RECEIVE_BOOT_COMPLETED`) so schedules persist across reboots; iOS configures
`UNUserNotificationCenter` delegate without requesting permissions until the
user enables a switch. Schedules are reconciled on app startup (including after
JSON import) and post-commit after onboarding, and SQLite updates roll back if
OS scheduling fails.

Notification permission requests during onboarding flow through
`ProfileCubit -> OnboardingRepository -> PermissionsService` in
`lib/src/data/services/permissions/permissions_service.dart`. The service wraps
`permission_handler`; the repository maps platform failures to typed results.
The form handles granted/denied feedback through the Cubit and ignores responses
after disposal. Permission requests run separately from the atomic setup
transaction; after onboarding commits, `OnboardingRepository` syncs the saved
reminder preferences to `LocalNotificationsService`.

### Equipment, exercises, and progress

- Browses, searches, filters, favorites, creates, edits, and deletes equipment
  (including persisted `equipments.rarity`) and strength or cardio exercises
  (persisted via `exercises.type` plus 1:1 subtype tables `strength_exercises`
  — storing `muscle_group`, JSON `muscles`, and `weight_progress` — and
  `cardio_exercises` — storing `default_mode`, `unit_type`, and `unit`, with
  `ON DELETE CASCADE` from `exercises` and standard SQL filtering without
  `json_extract`) using guarded modal flows for equipment (`CreateEquipmentModal`,
  `EditEquipmentModal` via `AppGuardedModal`), full-screen draft-backed editors
  for exercises (`ExerciseEditScreen` at `/exercises/create` and
  `/exercises/:id/edit` via `DraftFormScaffold`, with `duplicateExercise` and
  collapsible search filters via `AppCollapsibleFilters`), and shared
  `EquipmentInput` / `ExerciseInput` PUT semantics (`Nullable<T>` in `copyWith`
  clears omitted nullable fields and replaces equipment links atomically;
  exercise type is selectable on creation and locked when editing, and cardio
  `unitType` and `unit` are rejected on update and disabled in
  `ExerciseEditScreen` once the exercise is referenced by any cardio workout set,
  workout record, or cardio goal).
- Separates Strength and Cardio exercise search on `ExercisesListScreen` via an
  `ExerciseTypeToggle`: Strength searches filter by muscle group
  (`strength_exercises.muscle_group`), while Cardio searches filter by default
  mode (`cardio_exercises.default_mode`) and unit type
  (`cardio_exercises.unit_type`) alongside shared name, difficulty, equipment,
  favorite, and creator filters.
- Supports local picture upload, cropping/compression, and sandboxed file
  storage (`LocalFileStorageService` / `EntityPictureFormField`) across
  equipment, exercises, workouts, and workout plans, plus validated YouTube
  video IDs for exercises.
- Maintains exercise/equipment relationships. `ExerciseForm` shows a mandatory
  Muscle Group requirement callout until a group is selected and opens
  `EquipmentSearchModal` for multi-select live equipment search with inline
  creation (`ExerciseCubit.createEquipmentInline`, preserving
  `selectedEquipment`), cached merged-catalog sorting, a constrained-height
  layout that collapses selected chips to a bottom `Done` / `Add selected`
  button, and a bounded catalog-load retry that skips stale snapshots after
  repeated mutations.
- Strength exercise details use a reusable, swipeable Diagram/Data carousel.
  Its clean front/back anatomical SVG dynamically paints primary target muscles
  in dark orange and secondary targets in light orange; the companion page lists
  muscle groups, primary and secondary muscles, and equipment. The carousel
  supports responsive sizing, large text, touch indicators, and an optional
  pixelated rendering mode. Cardio exercise details render a dedicated cardio
  metadata and equipment summary (`CardioExerciseDetailsSection`) together with
  standalone cardio progress and goal actions (`Log Progress` / `CardioGoal`).
- Manages both Strength and Cardio exercise goals on the unified
  `ExerciseGoalsListScreen` (`/exercise-goals`, titled `Strength & Cardio Goals`
  with an `ExerciseTypeToggle` and optional `?type=strength|cardio` query
  parameter), supporting active goal display, paginated goal history, modal
  create/edit (`CreateStrengthGoalModal`/`EditStrengthGoalModal` and
  `CreateCardioGoalModal`/`EditCardioGoalModal` using shared
  `CardioDurationInput`), manual cardio goal completion, and deletion.
- Creates, edits, deletes, and filters standalone strength (`exercise_records`) and cardio (`cardio_exercise_records`) exercise records with automatic `StrengthGoal` / `CardioGoal` completion, plus switchable Quantity / Duration / Rate cardio progress charts and an `ExerciseTypeToggle` on `ExerciseProgressScreen` (`/exercises/progress?type=strength|cardio`).
- Shows estimated-max progress and kg/lb summaries.
- Provides aggregate Exercise Progress ordered by exercise name.

Aggregate progress intentionally reads at most the most recent 1,000 exercise
records.

### Workout and programme editors

- Creation opens an unpublished template. Save inserts the template and its content in
  the same SQLite transaction. Existing templates stage metadata and content together.
  Metadata-only saves reuse existing update APIs without creating a content version.
- Local recovery uses the version-1 SQLite table, `editor_drafts`, created by
  `DatabaseHelper` outside the published template tables. Recovery covers changes applied
  to the overview with Done. Open sheets and unfinished text input inside them are not
  checkpoints. New drafts are keyed by scope (`workout:new:<ts>`, `plan:new:<ts>`,
  `exercise:new:<ts>`, `food:new:<ts>`, `recipe:new:<ts>`,
  `macro_goal:new:<ts>`). Existing drafts compare their original content and
  version before resuming (`<kind>:edit:<id>`). `DraftFormScaffold` uses an
  explicit lifecycle state machine that blocks editing, Save, autosave, and
  dirty-leave writes during initial loading, read failures, and unresolved
  reentry discards, while allowing safe exit without overwriting unread drafts.
  Before submitting, it flushes and drains pending draft writes and preserves or
  rearms pending drafts if validation or save fails (showing `'Saving draft...'`
  until durably written). `ExerciseRepository`, `FoodRepository`,
  `RecipeRepository`, and `MacroTrackingRepository` delete `draftScope`
  atomically inside the same SQLite transaction as entity create/update, and
  their edit screens set `consumesDraftInSave: true` to emit
  `EditorDraftCubit.notifyScopeCommitted` without a redundant post-commit
  `DELETE` (standalone `DraftFormScaffold` callers retain post-save cleanup and
  durable published-tombstone recovery). `DraftFormScaffold` clears persisted
  drafts when returned to pristine and refuses to pop on "Keep draft and leave"
  if persistence fails. `UnpublishedEditors` refreshes automatically via scoped
  `EditorDraftCubit.revision` notifications filtered by kind. Drafts are local
  and excluded from JSON export.
- The overview supports reordering, accessible move actions and duplication. Basic
  strength and constant cardio use sheets (`EditorFormStyle.sheet`). Advanced strength
  opens standard groups and individual exercise rows inside multi-exercise groups in
  guarded bottom sheets (`EditorFormStyle.sheet` with `guardSheetDismiss: true`),
  promoting a standard group sheet to a dirty full-page editor (`EditorFormStyle.page`,
  `initialDirty: true`) when its set type changes to a non-standard type. Multi-exercise
  advanced strength groups and cardio intervals use full-page screens
  (`EditorFormStyle.page`). Strength targets use numeric input with optional per-set
  exceptions. Legacy inline editor modes have been removed.
- Basic plans use week-agnostic fixed 7-day schedules (Day 1–Day 7) and one workout per day (edited in a bottom sheet).
  Advanced mode also supports multiple daily workouts (edited in a full-page screen) and
  moving cycles. The plan overview displays lazy Week Block cards that open a full-page
  Block Schedule screen (`EditorFormStyle.ownedPage`, modularized across
  `PlanBlockOverview`, `PlanBlockFixedSchedule`, `PlanBlockMovingCycle`, and
  `PlanBlockDayItem`); block duration drives contiguous ranges, pure week validation and
  canonical fingerprinting live in `workout_plan_editor_rules.dart`, and Basic/Advanced
  mode is selected in the plan header (`plan-mode:<id>`) and locked to Advanced when
  required by schedule data. Full-page editor forms (`EditorFormStyle.page` and
  `ownedPage`) and sheets opting into `guardSheetDismiss: true` confirm before
  discarding unsaved edits via `PopScope`; guarded sheets also block drag and barrier
  dismissal (`isDismissible: false`, `enableDrag: false`).
- Run `flutter test test/src/views/pixel7_editor_and_nutrition_ux_fixes_test.dart` for
  regression coverage of guarded workout sheets, Standard-to-Super promotion, equipment
  search/selection, and Log Nutrition resize behavior, and
  `flutter test integration_test/editor_journeys.dart -d <device-id>` to exercise
  recovery, ordered strength selection, cardio intervals, workout and plan history.

### Workouts and history

- Creates, edits, favorites, and deletes reusable, versioned strength and cardio
  workouts with basic, advanced, and cardio editors (`BasicEditor`,
  `AdvancedEditor`, and `CardioEditor`) using shared `WorkoutInput` PUT
  semantics (`Nullable<T>` in `copyWith` clears omitted nullable fields across
  `Workout`, `WorkoutSet`, `WorkoutSetExercise`, `WorkoutSetExerciseOption`,
  `WorkoutCardioSet`, and `WorkoutCardioSetExercise`). Editor type is selectable
  between Basic, Advanced, and Cardio on creation; strength workouts can upgrade
  from Basic to Advanced, while Advanced and Cardio editor types are locked on
  edit and cannot switch between strength and cardio.
- Separates Strength and Cardio workout browsing on `WorkoutsScreen` via a
  `WorkoutTypeToggle` (`ExerciseType.strength` filters `basic`/`advanced`,
  `ExerciseType.cardio` filters `cardio` and hides muscle-group filtering).
- Supports strength standard and complex set types (drop, superset, giant,
  pyramid, circuit), alternatives, rep ranges, rest, and difficulty, as well as
  cardio constant and interval sets (`workout_cardio_sets`,
  `workout_cardio_set_exercises`) with time or exercise-unit targets, rounds,
  and set/exercise rest durations, all offline without paywalls or entitlement
  gates.
- Supports time-versioned expected reps and weights (`workout_set_exercise_targets`)
  at the `WorkoutRepository` / `WorkoutTargetStore` data layer: `WorkoutSetExerciseTargetInput` and
  `WorkoutSetExerciseTargetUpsertInput` (including `WorkoutSetExerciseTargetUpsertInput.clear`,
  persisting nullable `target_reps`/`target_weight` effective-dated tombstone rows) wire into
  `createWorkouts`, `batchUpsertWorkoutSets` (inline create, in-place preservation/pruning or
  replacement, and `v -> v + 1` carry-forward of `{latest <= now} ∪ {all > now}` without
  resurrecting cleared scopes), `upsertWorkoutTargets` (atomic single-transaction batched
  changesets processed chronologically per scope without bumping `workout.version`; retroactive
  `effectiveFrom` edits are intentionally allowed on the current version while frozen past
  versions remain immutable), `deleteWorkoutTarget` (explicit revision deletion in History
  enforcing current `workout.version` and `workoutId` ownership), `getWorkout` /
  `getWorkoutSets` (`targetsAsOf` active target hydration on `WorkoutSetExerciseDto.targets` via
  `WorkoutSetExerciseTargetDto`), `getActiveWorkoutTargets`, and paginated
  `getWorkoutSetExerciseTargetHistory` (returning `PaginatedDto` with `total`);
  `WorkoutSetExerciseDto.resolveTarget` resolves active targets, clears, `isSetOverride` status,
  and option reps-only fallback in one pass. `WorkoutCubit`/`WorkoutState` (`targetHistoryQuery`
  with `limit`/`offset`/`total`/`hasMore`, `selectedWorkoutRequestId` request guard,
  selection/version-guarded target refresh, last-page clamping on deletion,
  `getWorkout(targetsAsOf:)`, `refreshWorkoutSets`) plus `ActiveWorkoutCubit`/`ActiveWorkoutState`
  (`targetsAsOf: startedAt`, `currentTarget`) are wired, backup import validates parent-column
  consistency, primary/option exercise assignment, and parent set-number bounds on
  `workout_set_exercise_targets`, and `BasicEditor` / `AdvancedEditor` (`ExerciseTargetsInput` via
  `WorkoutEditScreen`) support adding, editing, and clearing main-exercise default and per-set
  target weights and reps (with metric/imperial 2-decimal precision, soft rep-range hints, and
  preservation of existing option-exercise targets). `WorkoutSetCard` displays active target
  summaries on `WorkoutDetailScreen`, and `WorkoutTargetsScreen` (`/workouts/:id/targets`,
  accessible for both system-built and user-built strength workouts) plus
  `WorkoutTargetHistoryModal` support single-transaction batched upserts/clears, modal-close draft
  reconciliation, explicit revision deletion, and paginated target history. `ActiveWorkoutScreen`
  uses an `EditorWorkspace`-style shell (slim top `ActiveProgressBar` strip backed by
  `workoutRecord.startedAt`, decluttered `ActiveExerciseCard` / `ActiveCardioExerciseCard`,
  AppBar `'Workout actions'` menu for Finish/Cancel, sticky `ActiveBottomActionBar`, and
  `PopScope` leave confirmation) and displays live active target tracking
  (`ActiveTargetTracker` with delta status, one-tap `Match`, and Set 2+ `"Logged so far"`
  history) alongside numeric Weight and Reps inputs (`ActiveSetExerciseLog`) and a collapsible
  Effort bottom-sheet row (`ActiveEffortSheetRow`). `ActiveRestTimer` counts down from
  `maxRestSecs ?? recommendedRestSecs` into negative overtime (`-00:XX`) with a draining
  `AppLinearProgressBar` while persisting positive elapsed `restSecs`, and
  `ActiveCardioTimeExercise` shares the same sharp timer card. Ephemeral mid-step and
  paused rest/cardio timer state checkpoints to `editor_drafts` under `active-workout:<id>`
  for seamless resume across app restarts, and `WorkoutHistoryDetailScreen` /
  `WorkoutRecordSetGroup` waits for the record to issue a single dated `targetsAsOf: startedAt`
  read (guarded on dispose) and displays actual-vs-target hit/below indicators (respecting
  `ExerciseWeightProgress.negative` and option reps-only
  fallback).
- Starts live strength and cardio workout records, persisting strength records
  via `WorkoutRecordInput`, `WorkoutSetRecordInput`, and
  `WorkoutSetExerciseRecordInput` and cardio records via
  `WorkoutCardioSetRecordInput` and `WorkoutCardioSetExerciseRecordInput`
  (`workout_cardio_set_records`, `workout_cardio_set_exercise_records`).
  Strength workouts log decimal weight, reps, and difficulty while carrying
  prior values within a set group; cardio workouts render a circular progress
  timer for time-based exercises, a live elapsed timer with editable target
  units for unit-based exercises, RPE (1–10) logging, and exercise/round rest
  timers. Both strength and cardio workout detail screens expose Start Workout
  and History actions, and both strength and cardio workouts can be scheduled,
  executed, skipped, and manually logged within workout plans (with
  `WorkoutPlanWorkoutSearchModal` toggling between Strength and Cardio).
- Completes, cancels, and resumes active strength and cardio workouts within
  the covered lifecycle; manual completion requires confirmation, while
  finishing the final exercise completes the workout automatically.
- Lists, creates, edits, and deletes completed strength and cardio workout
  history using shared `WorkoutRecordBatchInput` PUT semantics. The empty
  workout-history actions wrap onto separate rows when the available width
  cannot fit both labels.
- Supports switching a strength `WorkoutSetExercise` to one of its configured
  `WorkoutSetExerciseOption` alternatives on the first set of a set group during
  both live tracking (`ActiveWorkoutScreen` / `ActiveWorkoutCubit` /
  `ActiveExerciseCard`) and manual record creation (`CreateWorkoutRecordScreen`
  / `CreateWorkoutRecordEditor`) via `WorkoutSetExerciseOptionModal`. The choice
  applies to all sets of that exercise slot in the group, is preserved across
  live workout resume, and is hidden once resting or on Set 2+.
  `UpdateWorkoutRecordEditor` displays and preserves each slot's recorded
  exercise selection when editing saved records.
  `WorkoutRecordRepository` validates that logged strength exercises belong to
  the template exercise or its configured options, enforces a single consistent
  `exerciseId` per `workoutSetExerciseId` across sets of a record, and
  recomputes `workout_records.muscle_groups` and `muscles` when an existing
  set exercise record's `exerciseId` changes.
- Duplicates both system and user-created strength (basic/advanced, including sets, exercises, alternatives, and active/scheduled targets) and cardio workouts via `WorkoutRepository.duplicateWorkout` and `DuplicateEntityModal` on `WorkoutDetailScreen`. Each duplicate is created as `CreatedBy.user` at `version: 1` with `isFavorite: false` and no execution records, defaulting to `(Duplicated) <name>` (auto-numbered `(Duplicated 2) ...` on collision) when no custom name is given, or rejecting colliding custom names with `invalidInput`.

### Weight and goals

- Creates, edits, deletes, and filters weight records using shared `WeightRecordInput` PUT semantics (`Nullable<T>` in
  `copyWith` clears omitted nullable fields).
- Displays the latest value, a date-range chart, and selectable chart points.
- Converts displayed values between metric and imperial units.
- Creates, edits, completes, and deletes weight goals using shared `WeightGoalInput` PUT semantics, abandoning prior
  in-progress goals when creating or reopening an active goal, and displays goal history.
- Can associate weight records with a goal; deleting a goal keeps its weight
  records and clears their association.

- All four backup formats (`.emftbackup`, `.umftbackup`, `.json`, and `.db` SQLite snapshots) support export and validated atomic restore (`.db` read-only via `BackupDbSnapshotReader` + `_restoreDecodedImport`; see `docs/BACKUP_FORMAT.md`).

### Workout plans and plan history

- The Current Plan navigation tab displays the ongoing execution's progress
  and schedule without creating a record. It loads once on first opening and
  refreshes on return from Browse Plans or Retry. Tab switches retain cached
  state without reloading; shared Cubit updates keep progress current.
- Starting a plan reloads its matching template and progress in the Cubit,
  so switching plans also updates cached screens without a tab-triggered fetch.
- Initial loading and refresh use the existing Skeletonizer plan content,
  with placeholder data before a plan is available and disabled pointer input.
- Browse Plans appears only in the successful empty state. Active, loading,
  and failed lookup states have no plan-library shortcut; Workout Plans is
  available through Home's Workout Plans menu.
- Creates, edits, favorites, and versions unlimited multi-week schedules using shared
  `WorkoutPlanInput`, `WorkoutPlanWeekInput`, and `WorkoutPlanWorkoutInput` PUT
  semantics (`Nullable<T>` in `copyWith` clears omitted nullable fields across
  plan, week, day, and workout models and DTOs).
- Supports both Fixed Weekly (`WorkoutPlanScheduleType.fixed`, up to 7 days per week)
  and Moving Days (`WorkoutPlanScheduleType.moving`, persisted via
  `workout_plans.schedule_type` and versioned `WorkoutPlanWeekScheduleMode.moving`,
  allowing 1–35 cycle days per week block). Moving-days blocks repeat continuously by
  calendar day offset (`((week - startWeek) * 7 + (day - 1)) % cycleLength`) across
  each block's weeks, projecting onto the 7-day (`D1–D7`) strip per calendar week in
  plan details and active/current plan screens. `scheduleType` is selectable on plan
  creation and editable while the plan has no saved weeks, and locked once weeks exist.
- Supports optional days (`workout_plan_days.is_optional`) and optional workouts
  (`workout_plan_workouts.is_optional`). Rest days cannot be optional; marking a day
  optional cascades to and locks all child workouts as optional, while non-optional
  days allow toggling individual workouts optional. Optional days and optional workouts
  are excluded from required day/workout totals, required completion gates, missed-day
  detection, skip actions, and progress percentages, while remaining startable and
  loggable as bonus sessions.
- Allows one active plan execution and abandons the previous active execution
  when another begins or an older execution is reopened, including through
  record PUT updates and scheduled-workout status changes. The activation and
  abandonment commit in the same transaction; failed updates preserve both
  executions and their week/day/workout history.
- Expands ranged week templates into dated week instances.
- Schedule edits rebuild the current plan's workout-day and workout totals from
  its week templates in the same transaction, including plans saved before
  those totals accounted for repeated weeks. A failed totals update rolls back
  the schedule edit and returns a typed service error.
- Displays week schedules using a compact 7-column day strip (D1–D7) with cell states for workout days (workout count chip), rest days (snooze icon), and unscheduled days (hollow dash). On active plans, overlays execution status (today highlight ring, completed checkmark, missed indicator). Tapping any cell displays that day's workouts, execution actions (Start/Resume/Log), and rest/empty state in a focused detail panel below the strip.
- Shows missed days and progress.
- Starts/resumes live scheduled workouts or records them manually using shared
  `WorkoutPlanRecordInput`, `WorkoutPlanDayRecordInput`, and
  `WorkoutPlanWorkoutRecordInput` PUT semantics.
- Provides paginated, newest-first plan history filtered by plan and status.
- Deletes workout plan records with a confirmation modal from `CurrentWorkoutPlanScreen`, `ActiveWorkoutPlanScreen` (via AppBar `Plan actions` overflow menu), and `WorkoutPlanHistoryScreen` (latest record card and history list), cascading child week/day/plan-workout records while preserving the workout plan template and standalone workout records.
- Both `ActiveWorkoutPlanScreen` and `CurrentWorkoutPlanScreen` share a compact above-the-fold layout (`ActivePlanProgressSummary` with `%` badge, `AppLinearProgressBar`, workouts/weeks metrics, and collapsible `Notes`; `ActivePlanScheduleHeader` with 1-line block selector sheet + `Today` jump pill and hidden 1-week strip; 1-row `Start`/`Resume` + `Log` + `Workout actions` overflow per workout). `Skip Week`, `Skip Day` (`Day actions` overflow), and `Skip Workout` (`Workout actions` overflow) require destructive confirmation dialogs and offer an `Undo` snackbar backed by transactional `WorkoutPlanRecordRepository.undoSkipPlanSlots`.
- Duplicates both system and user-created workout plans via `WorkoutPlanRepository.duplicateWorkoutPlan` and `DuplicateEntityModal` on `WorkoutPlanDetailScreen`. Each duplicate clones the source plan's current version of weeks, days, and workout slots (referencing the same existing `workout_id`s) as `CreatedBy.user` at `version: 1` with `isFavorite: false` and no plan execution records, using the same `(Duplicated)` prefix/auto-numbering and custom-name collision rules as workout duplication.

Date and progress calculations are still duplicated across UI and repository
layers. Historical plan summaries do not expose child-workout detail.

### Strength goals

- Creates, updates, completes, and deletes strength goals per exercise via modal
  flows (`CreateStrengthGoalModal`, `EditStrengthGoalModal`).
- Tracks in-progress active goal per exercise separately from historical goals.
- Completing a goal sets status to completed and sets completion timestamp.
- Automatically completes matching in-progress goals inside
  `createExerciseRecord` and `updateExerciseRecord` transactions when
  `recordDate >= startDate`, `reps >= targetReps`, and `weight` meets
  `targetWeight` according to the exercise's `weightProgress` (`<=` for
  `negative`, `>=` for `positive`).
- Stores weights in grams and calculates target progress.
- Starting a new strength goal abandons prior in-progress goals for that exercise.

### Foods and recipes

- Foods & portions: Full CRUD for user-authored foods and portions in a single transaction (via full-screen
  draft-backed `FoodEditScreen` at `/foods/create` and `/foods/:id/edit`), including duplication (`duplicateFood`),
  collapsible filters (`AppCollapsibleFilters`), detail-only favorites (no inline heart buttons on list cards),
  optional `Micronutrients` fields and expandable nutrient details; filters by name, category, and favorite; prevents
  mutation/deletion of machine-authored foods (`CreatedBy.system`).
- Recipes & items: Aggregates recipe items (pointing to foods and portions) via full-screen draft-backed
  `RecipeEditScreen` (`/recipes/create`, `/recipes/:id/edit`) and `RecipeIngredientsInput`, including duplication
  (`duplicateRecipe`), collapsible filters (`AppCollapsibleFilters`), detail-only favorites (no inline heart buttons on
  list cards), persisting scaled per-item `total_micros`
  (`RecipeItem.totalMicros`) alongside calories/macros/fiber and computing serving totals (`Recipe.servingMicros`,
  calories, protein, carbs, fat) via `Micronutrients` calculation helpers (`scale`, `sum`, `sumAll`, `subtract`,
  `divide`) inside the transaction; prevents mutation/deletion of system-authored recipes.
- Micronutrient meal tracking: `MacroTrackingRepository.logFoodItem` and `logRecipe` scale food/recipe micronutrients
  into `MealLogItem.loggedMicros`, and `MealLogDto.totalMicros` / `DailyNutritionLogDto.totalMicros` aggregate
  logged micronutrients across items and meals.

The 13 October 2026 refactor applies food/repository PUT conventions across the
nutrition and strength-goal flows. Create and update share complete inputs under
`lib/src/data/repositories/<feature>/inputs/`; omitted nullable input fields
clear their stored values. DTOs omit persistence timestamps, while execution
dates and originating template versions remain domain data. Entity states
contain their own pagination objects, including query filters, limits, offsets,
and totals. Feature repositories talk to DAOs (`Dao` / `JoinDao`) and share query helpers
in `lib/src/data/repositories/core/repository_helpers.dart`
(`fetchPaginatedWithTotal`, `selectManyInChunks`, `deleteManyInChunks`); there is
no separate generic `Repository<T>` layer. `Dao.rawCount` supports integer
aggregate queries on custom SQLite helpers, and `WorkoutPlanRecordRepository`
progress count/percentage methods return `Result` values rather than throwing.

Recipe replacement rolls back on invalid ingredient references, and the existing
strength-goal table is registered in the create schema. Schema version remains 1
under the pre-beta reset policy.

Food and recipe details and list items, macro-goal content, and tracker
day/week/month sections live in their entity widget folders. Screens compose
these widgets and dispatch Cubit actions. Regression tests cover complete
updates, nullable clearing, rollback, pagination/filter preservation, and
populated entity widgets at 320px with 200% text scaling.

The PR's nutrition and strength-goal screens resolve `DataDisplaySizesList`
from their screen breakpoints and pass it to child widgets. Padding, spacing,
icons, and typography use those size tokens. Editors reuse `AppTextFormField`;
field groups and dashboard actions reflow according to available width and
text scaling. Strength-goal content scrolls as a whole, and the meal-log dialog
uses naturally sized tab content instead of a fixed-height viewport.

`pr_responsive_widgets_test.dart` covers 120 populated screen/widget scenarios
at 320px, 600px, and 1200px with 100% and 200% text. Dialog checks also cover
long food selections, both food/recipe tabs, and reaching the confirm action
above a keyboard inset.

### Macro tracking and daily nutrition

- Macro goals: Creates, updates, activates, and deletes weekly macro targets (`WeekMacroGoal` in `week_macro_goals` and
  child `DayMacroGoal` rows in `day_macro_goals`) supporting both flat week goals (`MacroGoalType.flat`) and custom
  calorie cycling schedules (`MacroGoalType.calorieCycling`) across day-of-week groups; enforces single active goal
  invariant with automatic deactivation of prior goals and resolves date-aware targets (`effectiveGoalForDate`).
- Macro-goal forms default to a flat week mode with a checked "Calculate calories from macros" checkbox when creating a
  new goal, and allow switching to Calorie Cycling mode to configure at least two day-of-week groups with live weekly
  total and daily average calculations (`MacroGoalDayGroupCard`). Calories are calculated from macros
  (`Converters.macrosToCalories`: protein/carbs 4 kcal per gram, fat 9), remain read-only while checked, and allow
  manual editing when unchecked. When editing an existing goal or day group, the checkbox starts checked only if the
  saved calories match the macro formula, preserving manual calorie overrides without rewriting them on open.
- Macro-goal calculation verification on 15 October 2026: 318 host tests passed, one skipped, including default/live
  calculation, create/update submission, manual override, invalid input, and existing responsive coverage. Dependency
  resolution, changed-file formatting, and `git diff --check` passed; analysis has no errors/warnings and one unrelated
  informational lint. The repository-wide format check still flags 340 other files.
- Daily nutrition logs: Get-or-create per numeric local date (`YYYYMMDD`); each food or recipe submission retains its
  own timestamp and immutable nutrition snapshot, including submissions at identical times; recalculates meal and daily
  totals.
- Daily diary: A square-edged lazy timeline (`NutritionTimelineWidget`) defaults to a compact view showing logged hours
  plus the current hour on Today (with an empty state on empty past days and a `"Show all 24h"` / `"Hide empty"`
  toggle that resets on day change), ordering entries by time and offering an add action per hour. Logging navigates to
  the full-screen `LogNutritionScreen` (`/macro-tracker/log`), which prefills the selected date/hour, allows time
  adjustment, requires no meal-category selection, and provides three tabs: searchable/filterable/paginated **Food**
  (`LogFoodSearchTab` with `LogFoodQuantitySheet`), searchable/filterable/paginated **Recipe** (`LogRecipeSearchTab`
  with `LogRecipeQuantitySheet`), and **Quick Add** (`QuickAddFoodForm`, kept alive across tab switches). The screen
  uses a single `NestedScrollView` with `SliverPersistentHeader` tabs (pinned only when viewport height allows) so
  Android `adjustResize` keyboard resizing does not reparent `TabBarView` or drop Quick Add IME focus. Each search
  tab uses isolated page-20 cubit queries with a 250 ms debounce, a Create shortcut on empty states, and a session
  badge opening `LoggedSessionItemsSheet` to review or delete items logged during the visit. Post-log feedback uses a
  route-scoped `ScaffoldMessenger` with `AppSnackBar.showOnMessenger` (`persist: false` and `Finish` action) so
  snackbars auto-dismiss and clear cleanly on Android system back; `AppSnackBar` shows a dismiss close icon by default
  across the app (`showCloseIcon: true`, overridable with `false`), while other action snackbars (such as Undo) remain
  persistent by default. Existing diary entries can be edited from the timeline via
  `EditMealLogItemSheet` (Food, Recipe, and Quick Add or deleted-source fallback): time-only and unchanged-quantity
  saves preserve the immutable nutrition snapshot and matching preview, changed quantities recalculate from the current
  source definition, unchanged `logTime` is omitted so timezone shifts do not block saves, and missing or suspected
  lost portions warn and require explicit unit confirmation before changing the amount. Calories/macros and water
  controls (`WaterIntakeModal` supporting overflow-safe transactional Add and Set Total modes) remain above the
  timeline; Week/Month views and date navigation remain available.
- `FoodRepository.updateFood` executes its food/portion read, equality check, update, and in-place portion sync
  (`_syncPortionsInPlace`) inside a single SQLite transaction, preserving stable portion IDs for unchanged and
  weight-updated portions while preventing concurrent PUTs from merging stale snapshots.
- `MacroTrackerScreen` reloads the daily log (`forceDailyLog: true`) when transitioning from hidden to visible so
  external edits (such as deleting a food portion in Foods, which sets `meal_log_items.portion_id` to `NULL`) are
  reflected before editing an entry. `MacroTrackingCubit` clears `state.error` at the start of `deleteMealLog` and
  `deleteMealLogItem` and resets `isLoading` on in-memory daily log patches when no daily log load is pending.
- Remaining limitations from PR #91: `MacroTrackingRepository.deleteMealLogItem` and `MacroTrackingCubit.deleteMealLogItem`
  still recompute meal totals separately; `MacroTrackingCubit.lastLoggedMeal` remains available for backward
  compatibility, though the UI submission flows now read the saved meal via per-call `onSaved` callbacks.
- Legacy grouped meals: When editing an item from an older multi-item meal, `EditMealLogItemSheet` checks `item.foodId`
  before `meal.recipeId` and only uses recipe recalculation for single-item meals (falling back to manual snapshot
  editing for ambiguous grouped non-food items). `MacroTrackingRepository.updateLoggedRecipeItem` rejects food items
  and grouped-meal recalculations. Changing one grouped item's time splits only that item into a new `MealLog` row
  (`recipeId: null`) inside the transaction, recomputes both meal totals without moving siblings, clears `recipeId` on
  the surviving parent (and likewise on deletion leaving siblings), and triggers an authoritative daily reload in
  `MacroTrackingCubit`. Historical singleton rows that had already lost siblings before this fix may have
  irrecoverable provenance.
- Existing diary entries retain their stored timestamps; older entries previously merged by category share the original
  meal timestamp because individual item times were never stored. No schema change or data reset is required.
- Quick Add: `LogNutritionScreen` includes a third tab for a one-time name and total protein/carbs/fat, with calories
  calculated by default or entered manually. Standalone snapshots are saved atomically to the selected date/time without
  adding foods or recipes to the library. They appear in the hourly timeline, contribute to daily totals, and can be
  deleted like other entries. Drafts survive tab changes; invalid totals are rejected and failed saves leave the form
  available for retry. Uses existing schema version 1.
- Quick Add verification on 15 October 2026: full host suite passed (324 tests, one skipped), including
  persistence/Cubit refresh, library isolation, validation, transaction rollback, deletion, manual calorie totals,
  selected times, draft retention, failed-save retry, successful dismissal, and 320px/200% text with keyboard coverage.
  Dependency resolution, changed-file formatting, and `git diff --check` passed. Analysis reports one unrelated
  informational lint and no errors/warnings. The repository-wide format check flags 339 other files; no device journey
  was run.
- Water intake: Updates daily water consumption with quick adjust controls; `MacroTrackerDayWidget` hides stale
  previous-day values and disables both `-` and `+` water controls until `selectedDailyLog.date` matches
  `selectedDate`.
- Logging modal tabs (Food, Recipe, Quick Add) each occupy one third of the content width, with centered labels that
  wrap at large text scales. The selected underline spans the full tab width with square ends.
- The Day/Week/Month scope selector (`MacroTrackerScopeSelection`) uses a square-cornered strip with an animated
  primary-colored bottom underline synchronized with horizontal `PageView` swipes across Day, Week, and Month views
  (`MacroTackerScopeWidget`), replacing the filled segmented control. Each scope button enforces an accessible minimum
  tap target height (`DataDisplaySizesList.minTapTargetHeight`, at least 48dp while scaling up on larger breakpoints
  and text scales). The `Today` shortcut sits inline when space allows and wraps below on narrow widths or large text
  scales.
- Tracker date navigation (`MacroTrackerDateNavigator`), the date picker, and Week/Month day lists are bounded to the
  preceding 365 days through today (`[today - 365 days, today]`): boundary chevrons and out-of-range days are disabled,
  period steps and picker initial dates are clamped into range, and nutrition records older than 365 days cannot be
  opened from the tracker UI.
- `MacroTrackerScreen` requires an active macro goal before displaying the diary or food-logging FAB: when no active
  goal exists, it skips daily/range log fetches and renders `MacroTrackerPlaceholder` (`No Active Macro Goal` with a
  `Set Macro Goal` action, or a retry state if the initial lookup failed). Accessing the **Macros** tab from
  `MainNavigationScreen` without an active goal automatically opens `MacroGoalEditScreen` (`/macro-goals/create`,
  draft-backed via `DraftFormScaffold`; edit route `/macro-goals/:id/edit` hydrated via `getMacroGoal`) with passed
  `MacroGoalFormDefaults.recommended2000Kcal` (`150g` protein, `215g` carbs, `60g` fat = `2000 kcal`, `2500 ml` water,
  plus a recommended-target helper note and back button). Passing defaults is scoped to this entry point so
  `MacroGoalForm` retains its existing built-in defaults everywhere else; offscreen tab warm-up never opens the
  editor, dismissing it leaves the placeholder available (and re-tapping the Macros tab or `Set Macro Goal` reopens it),
  and saving a goal transitions directly into the tracker and loads today's diary.
- `MacroTrackerScreen` reuses already-loaded active macro goal state when available, serializes
  daily and range log queries behind a goal-specific completion signal (`MacroTrackingState.isLoadingActiveGoal`) so
  targets do not briefly fall back to defaults or overwrite active-goal errors, defers all hidden diary and range
  queries until `isVisible` is `true`—including rechecking `isVisible` after awaiting active-goal readiness in period
  and range loads (with request-ID response guards in `MacroTrackingCubit.getDailyLog` and `getDailyLogsForRange`)—so
  offscreen warm-up, tab switches, or goal recovery cannot race with a visible `/macro-tracker` route, verifies that a
  cached `selectedDailyLog.date` matches `DateUtilities.getNumericDate(_selectedDate)` before reusing it on activation
  or goal recovery, rebases an untouched `Today` selection across midnight on tab activation while preserving explicit
  historical dates (clamped into `[today - 365 days, today]`), reconciles daily log/range state whenever the
  warmed-up tab becomes visible, and exposes a `'Log Food'` tooltip on its icon FAB for screen-reader accessibility.
  Deleting an active user-authored workout plan in `WorkoutPlanDetailScreen` clears and reloads the active-plan record
  cubit (`handleDeletedWorkoutPlan`) and navigates back using the screen State's `this.context` after `mounted` checks
  so Home and warmed-up tabs never display a deleted plan or fail on a disposed builder context.
- Validation on 15 October 2026: full host suite passed (315 tests, one skipped), including new persistence and timeline
  interaction coverage for same-hour/identical-time entries, midnight, historical dates, food/recipe logging, time
  adjustment, deletion, totals, and 320px/200% text. Dependency resolution and `git diff --check` passed. Analysis
  reported only 30 existing informational lints; changed nutrition files have no analysis issues and pass formatting.
  The repository-wide format check still flags 357 other files under the current SDK; those files were left unchanged.
  No device nutrition journey was run.
- Tracker UI, bounds, and tab warm-up verification on 24 November 2026: full host suite passed (733 tests, one
  skipped), including underline scope selector with >=48dp accessible tap target height, horizontal `PageView` swipe
  and interrupted-animation sync, goal-gated daily/range loading, post-await `isVisible` guards on period and range
  continuations, cached `selectedDailyLog.date` validation on activation and goal recovery, failed active-goal
  preservation across offscreen warm-up with Home retry and tab activation recovery, deferred hidden diary queries with
  `MacroTrackingCubit` request-ID response guards, date-synced water controls in `MacroTrackerDayWidget`, midnight
  `Today` rebasing with explicit custom-date preservation, single-fetch active meal-plan synchronization on record load,
  active workout and meal plan cache invalidation on template deletion (`WorkoutPlanRecordCubit.handleDeletedWorkoutPlan`,
  `MealPlanRecordCubit.handleDeletedMealPlan`, State-context pop after `WorkoutPlanDetailScreen` delete, and
  `CurrentWorkoutPlanScreen` activation revalidation), diary/range/meal-plan reconciliation on tab activation, isolated
  tracker `activeMealPlan` loading without replacing shared `selectedMealPlan`, accessible `'Log Food'` FAB tooltip,
  365-day lower/upper navigation and date-picker clamping, and staggered offscreen tab warm-up. `flutter pub get`,
  repository-wide `dart format`, `dart analyze`, and `git diff --check` passed; no device journey was run.
- UI: Swipeable Day, Week, and Month tracker views bounded to the last 365 days through today; meal logging modal with
  portion calculator; responsive layouts supporting 320px narrow screens and 200% font scaling.

## Navigation

`GoRouter` is configured in `lib/src/routing/app_router.dart`. Path strings live in
the `Routes` enum (`lib/src/routing/routes.dart`); screens navigate via that
enum rather than a separate `routeName` API. An `IndexedStack` preserves four
primary destinations:

1. Home;
2. Plan (`CurrentWorkoutPlanScreen`);
3. Macros (`MacroTrackerScreen`, daily nutrition with day/week/month scopes);
4. Profile.

- `MainNavigationScreen` mounts tabs lazily on first visit (the older staggered offscreen warm-up timers were removed in PR #84).

History is accessible through Home quick actions: Workout History and Workout Plan
History under Workout Plans, Exercise Progress under Exercises, and Weight Records
under Weight Goals.
Other notable routes include:

- `/exercises/progress`;
- `/exercises/:id/records`;
- `/exercise-goals` (optional `?type=strength|cardio`);
- `/workout-plans/:id/history`;
- `/foods`;
- `/recipes`;
- `/macro-tracker`;
- `/macro-goals`;
- `/settings/reminders`.

The static progress route is registered before the dynamic exercise-ID route.
Invalid IDs and unknown locations render `NotFoundScreen`.

## Architecture

The main dependency flow is:

```text
SQLite Model -> DAO -> Repository -> Cubit/ViewModel -> Screen/Widget
```

Feature code is split under `lib/src/data` (models, DAOs, repositories) and
`lib/src/ui/<feature>` (`screens/`, `view_models/`, `widgets/`), with shared UI
in `lib/src/ui/core`. Profile and onboarding UI live under `ui/home/`, while
their repositories live under `data/repositories/profile/` and `onboarding/`.
SQLite table models live in
`lib/src/data/models/sqlite`; bundled JSON seed data lives in `assets/seeds/`
with typed parsers in `lib/src/data/models/seeds/`. `DatabaseHelper` lives in
`lib/src/data/services/sqlite`.

Additional source locations:

- `data/repositories/core/`: repository contracts, typed pagination and chunked-query
  helpers, shared DTOs (including media), and the input contract;
- `data/repositories/<feature>/dtos/` and `inputs/`: immutable domain results and
  feature inputs, with shared create/update inputs for PUT-style mutations;
- `data/repositories/workout_plans/utils/`: `WorkoutPlanScheduleUtils` for rest-day
  distribution, scheduled dates, and execution progress;
- `data/repositories/backup/`: `BackupRepository`, `BackupSnapshotStore`,
  `BackupBinaryCodec`, and `BackupJsonCodec` for `.emftbackup`, `.umftbackup`,
  `.json`, and `.db` snapshot export/import;
- `data/services/backup/backup_crypto.dart`: Argon2id passkey verification
  hashing (64 MiB memory, 3 operations) and XChaCha20-Poly1305 IETF AEAD
  encryption/decryption via `package:sodium` (`SodiumSumo`) in worker isolates;
- `data/services/secure_storage/secure_storage_service.dart`: platform secure-storage wrapper;
- `data/services/permissions/permissions_service.dart`: platform notification permission requests;
- `data/utils/`: enums, date/time values, SQL filters, JSON data, and strength calculations;
- `ui/core/utils/`: display converters, formatters, and progress-status presentation;
- `ui/core/design_system/`: tokens, responsive `AppSizes` / `AppBarTokens`, and domain-agnostic `App*` primitives;
- `ui/common/`: shared domain widgets, editors, modal search, media, and visuals;
- `ui/<feature>/view_models/states/` and `ui/core/view_models/states/`: feature and shared state;
- `utils/`: `Result`, `Nullable`, and service errors.

Host tests remain grouped under `test/src/{cubits,models,services,utilities,views,widgets}`;
these legacy test folder names do not mirror the current production-layer names.
`integration_test/` contains mobile journeys, `support/device_test_harness.dart`, and
`BACKUP_STORAGE.md` for native backup-exclusion and relaunch verification.

- Flutter Material widgets provide the UI, including responsive components.
- `go_router` provides a flat route table and parameter validation.
- App-scoped `flutter_bloc` Cubits under `view_models/` provide state.
- Paginated reads tracked by request ID keep those IDs in immutable Cubit
  state and discard superseded responses. Food, recipe, exercise,
  workout, and workout plan mutations reload the loaded prefix using the
  latest list filters so the next page starts at the correct offset.
- `sqflite`, models (`lib/src/data/models/sqlite`), DAOs
  (`lib/src/data/services/sqlite`), feature repositories, and DTOs/inputs provide
  persistence and domain operations.
- `fl_chart` renders weight and exercise charts.
- Android and iOS are the only configured platforms; portrait is forced at
  runtime.

Feature repositories expose `*Repository.create([DatabaseHelper?])` factories
and are no longer singletons. `MyApp` constructs repositories once and injects
them into app-scoped Cubits via required named constructor parameters.
`ProfileCubit` can take an optional named `OnboardingRepository` for
orchestration tests. `WorkoutPlanRepository` and `WorkoutPlanRecordRepository`
remain large orchestration repositories.

`MyApp` accepts an optional router so integration tests can launch isolated app
instances. Production uses `AppRouter.router`. Used fonts are bundled under
`assets/fonts/`, so startup does not depend on font downloads.

### Data conventions

- IDs are integer primary keys.
- Timestamps are integer UTC Unix seconds and become `DateTime` values in DTOs.
  Daily nutrition dates use numeric local `YYYYMMDD` keys instead.
- Weight is stored as integer grams and converted for display.
- Workouts and plans are versioned; history keeps its originating version.
- SQLite foreign keys are enabled in `onConfigure`.
- `ProgressStatus` includes in-progress, completed, skipped, and abandoned.
- Models and DTOs are immutable `Equatable` values. SQLite models expose `Columns`
  enums (or `with Columns` mixins), `tableCreate`, `toMap()`, `fromMap()`,
  `toJson()`, and `fromJson()`. Nullable `copyWith` fields use `Nullable`
  wrappers to distinguish omission from explicit clearing.

### Backup entities

- `BackupConfig` (`backup_configs`) stores provider, daily/weekly/monthly schedule,
  `backups_on`, and `encrypted` preferences. It has no profile foreign key.
- `BackupPasskeys` (`backup_passkeys`) stores an Argon2id PHC verification hash
  in `passkey` and optional `last_used_at`; plaintext passkeys and derived
  encryption keys are never stored. The hash has a unique index.
- The passkey dialog and `backup_passkey.dart` helpers enforce an 8-character
  minimum and 256-byte UTF-8 maximum. Oversized or empty verification inputs fail
  safely, and hash validation errors omit the passkey.
- `Backup` (`backups`) stores provider, path, start/optional finish timestamps,
  encryption flag, and schema version. Nullable `backup_config_id` and
  `backup_passkey_id` references use `ON DELETE SET NULL`, preserving history
  when configuration or passkey rows are deleted. Provider, start time, and both
  references are indexed.
- `BackupProvider` and `BackupSchedule` live in `data/utils/enums.dart`. Google Drive
  (Android), iCloud Drive (iOS), and Local Folder (Android SAF / iOS security-scoped
  bookmarks) are implemented behind `BackupDestination`, with scheduling via Android
  WorkManager / iOS `BGProcessingTask`. `oneDrive` and `myFitnessTale` remain reserved
  enum values with no active provider integration.
- `BackupRepository` (`data/repositories/backup/backup_repository.dart`) exports
  the latest applied `up` migration and all 44 user/app data tables inside one
  SQLite transaction to `.emftbackup` (`exportEncryptedBackup()`), `.umftbackup`
  (`exportCompressedBackup()`), or `.json` (`exportDataToJson()`) in worker
  isolates, and restores staged `.emftbackup`, `.umftbackup`, `.json`, or
  validated read-only `.db` snapshot files (`BackupDbSnapshotReader`)
  atomically (`pickImportBackup()`, `importBackupFromStagedFile()`,
  `importDataFromJson()`).
- `BackupRepository.exportDatabaseSnapshot()` (`data/repositories/backup/backup_repository.dart`)
  verifies applied migration metadata, creates a standalone SQLite snapshot via
  `DatabaseHelper.exportSnapshotTo()` (`VACUUM INTO`, with a WAL checkpoint copy
  fallback) staged at `<appDocs>/exports/my_fitness_tale_snapshot_*.db` with
  `backup_passkeys` scrubbed, and presents it via
  `LocalFileStorageService.presentExportFile(..., mimeType: 'application/vnd.sqlite3')`.
- In Profile settings, `DataExport` (`ui/home/widgets/profile/data_export.dart`)
  wires `"Export data"` to `ExportDataModal` (`.emftbackup` via `BackupPasskeyModal`,
  `.umftbackup`, or `.json`) and `"Database snapshot"` to
  `BackupCubit.exportDatabaseSnapshot()`. `BackupSettingsConfig` persists
  scheduled backup preferences and triggers Android WorkManager / iOS
  `BGProcessingTask` backups (Google Drive OAuth `applicationId`/SHA-1 and
  iCloud container signing/device verification remain pre-release prerequisites;
  restoring a backup clears `backup_configs`, `backups`, and `backup_passkeys`
  and disables scheduled backups).

The [README entity diagram](README.md#local-data-model) summarizes the 46
domain/backup create-schema tables (`migrations`, `editor_drafts`, and
`seed_packs` are standalone utility/tracking tables excluded from the diagram,
for 49 total tables).
It shows domain relationships; for example, `strength_goals.exercise_id` is indexed
but has no declared SQLite foreign-key constraint.

### Onboarding invariants

`OnboardingRepository` checks whether onboarding is already completed, preloads
selected starter data pack JSON bundles before opening the SQLite write
transaction, and then performs these stages in one SQLite transaction:

1. profile;
2. system settings;
3. reminder preferences;
4. selected starter data packs in dependency order (`fitness_library`, `workouts_and_plans`, `foods`, `recipes`);
5. setup completion.

A failed result or injected failure rolls back the attempt. Completed
onboarding is idempotent and returns the existing snapshot. Partial data from
older unpublished builds is treated as inconsistent and requires clearing app
data under the pre-release reset policy.

### Workout-plan execution invariants

Reusable templates live in the `workout_plan*` tables; executions use the
corresponding `*_records` tables. A scheduled workout record must reference a
real workout-history row, not a reusable template. Day, week, and plan
completion propagate only after required child workouts are completed or
skipped. Cancelling a live scheduled workout removes the plan association and
its unfinished workout-history row.

The execution UI offers workout and day skipping only for the current scheduled
day, and week skipping only for the current scheduled week. Each skip action
requires confirmation; cancelling or dismissing the dialog leaves records unchanged.
Past workouts remain available for live or manual recording. Week skip controls
are removed while browsing another week; inactive carousel pages cannot receive
taps or accessibility actions. Week-group details and day status headers wrap
on narrow screens and at 200% text scaling.

## Test harness and recorded results

The device harness selects `integration_test.db` before creating app Cubits or
repositories. Fresh-install scenarios delete only that file; restart scenarios
close and reopen it. Teardown removes fixture data and restores the production
database configuration. The deletion API throws if production `app.db` is
selected.

Five fitness integration files contain seven journeys covering:

- onboarding with starter workouts disabled and enabled;
- all primary navigation, dashboard, and Home quick-action destinations;
- profile, units, theme, and reminder persistence;
- weight records and goals;
- equipment, exercises, and exercise records;
- workout creation/editing, live completion/cancellation/resume, and history;
- plan creation/editing/start/progress/restart and completed history.

A sixth journey file, `backup_storage_journey_test.dart`, covers native backup
key storage separately; its recorded results appear below.

Host tests also cover narrow phone layouts, 200% text scaling, onboarding
rollback/idempotency, route precedence, workout mutation rollback, plan
lifecycle and pagination, reminder disclosure, and database isolation.

Full verification run on 13 October 2026:

After upgrading to Flutter 3.47.7 / Dart 3.13.5, Android builds use AGP 9.1.1
and compile SDK 37 with minor API level 0. A scoped Gradle override supplies
the missing minor level in `permission_handler_android` 14.1.0 so it resolves
the installed `android-37.0` platform. Google Fonts 9 styles are applied to
individual Flutter text styles to preserve the existing Material themes.

```text
dart format --output=none --set-exit-if-changed lib test integration_test
  The new Dart formatter reports pending changes in 377 of 435 files

dart analyze
  No errors or warnings; 30 informational lints remain after the SDK upgrade

flutter test
  276 tests passed, one skipped

flutter build apk --debug
  Debug APK built successfully

flutter run -d emulator-5554 --no-resident
  Installed and launched successfully on the Android emulator

git diff --check
  No whitespace errors
```

Grouped navigation and Current Plan verification on 14 October 2026:

- `flutter pub get` completed successfully.
- Full host suite: 310 tests passed, one skipped, including current-plan
  loading, empty/error/retry, library return, cached-tab revisits, completed
  execution filtering, and narrow layouts at 200% text scaling.
- Grouped-menu tests cover all fourteen destinations, four dismissal methods,
  direct Back navigation with preserved Home scroll position, one/two-column
  layouts, and scrolling on a short screen while keeping Close accessible.
- `dart analyze` completed with no errors or warnings; the existing 30
  informational lints remain.
- Scoped formatting checks pass. The repository-wide check still reports
  pending formatter changes in 361 of 444 files; unrelated files were not
  reformatted.
- Both shell journeys pass on Android emulator `emulator-5554`, including
  checking that opening Current Plan creates no execution records.
- The plan journey also passes through Current Plan after restart, completes
  live and manual scheduled workouts, returns to the empty state after plan
  completion, and restores completed history after another restart.
- All seven Android journeys are verified: six passed in the full integration
  run; the weight lifecycle passed on a targeted rerun after correcting stale
  assertions to match the existing latest-weight display's unit spacing.
- `git diff --check` reports no whitespace errors.

The cached-tab refresh fix also passes all 310 host tests (one skipped),
including switching between plan executions with matching cached template data.
The subsequent Android plan-journey rerun built successfully but stalled during
native app startup before Flutter connected; it was stopped. The Android journey
results above remain evidence from the earlier run.

Repository audit follow-up on 12 November 2026:

- Repositories share pagination and chunked SQLite queries where applicable.
  Nutrition writes preload reference data, and daily log lookups open a
  transaction only when the date is missing. Creating a log and saving water
  intake coordinate on the same date row.
- Workout and meal plan version allocation happens in the write transaction.
  Workout-plan completion uses the recorded version and counts repeated weeks.
  Day edits preserve valid slots when a workout week has gaps.
- Batch workout saves retain the originating version and match the read order
  of sets and exercises. Favoriting a meal plan retains its open schedule.
- Host regressions for these flows live in
  `test/src/services/repository_audit_regression_test.dart`.
- Offline dependency resolution, formatting, analysis, and `git diff --check`
  passed. The host suite passed 414 tests with the existing migration test
  skipped. Device integration tests were not run.

PR #36 review follow-up:

- Shared pagination and chunked SQLite helpers return typed service errors.
  A chunked delete failure rolls back the enclosing workout edit.
- Starting a meal plan reads the selected version and its schedule in the same
  transaction that creates the execution. The active execution reports week
  and day totals from its saved schedule, including when an older version runs.
- Workout plan starts validate the template inside the write transaction.
  Workout edits also check for records and allocate template versions inside
  the write transaction so concurrent edits preserve distinct versions.
- Recipe item, meal-plan schedule, and workout record set inserts return typed
  errors. Rejected child inserts roll back the full create or update.
- Macro-goal deactivation and daily goal inserts return typed errors. Failed
  replacements preserve the previous weekly and daily goals.
- The remaining asynchronous repository database helpers use typed results,
  including diary lookups, workout-set writes, workout-plan record reads and
  counts, and onboarding seed checks. Transactions roll back when a helper
  fails after earlier writes.
- Favorite toggles and favorite updates across `RecipeRepository`,
  `FoodRepository`, `MealPlanRepository`, `ExerciseRepository`,
  `WorkoutRepository`, and `WorkoutPlanRepository` run atomically inside
  SQLite transactions (including transaction-bound item/portion/equipment
  reads via `JoinDao.selectJoined` and `RecipeRepository._loadRecipeItemDtos`).
- `FavoriteRequestSerializer` serializes concurrent favorite requests across
  `RecipeCubit`, `FoodCubit`, `MealPlanCubit`, `ExerciseCubit`, `WorkoutCubit`,
  and `WorkoutPlanCubit` with `isClosed` checks, while `ExerciseDetailScreen`,
  `WorkoutDetailScreen`, and `WorkoutPlanDetailScreen` ignore duplicate favorite
  taps during loading and `WorkoutDetailScreen` surfaces favorite error
  snackbars.
- The host suite passed 438 tests with the existing migration test skipped.
  Device integration tests were not run.

### Backup foundation verification (16 November 2026)

- `flutter pub get`, `dart analyze`, and `git diff --check` passed.
- Host suite: 562 tests passed, one existing migration test skipped. New
  database tests initialize through `DatabaseHelper`, check all three backup
  tables and indexes, and exercise DAO CRUD including clearing nullable dates.
- Android manifest references and all legacy/cloud/device-transfer exclusions
  were checked by parsing the XML; the Android debug build succeeded.
- The native storage journey passed on a physical Pixel 7 running Android 17
  (API 37), exercising cache write/read/clear and database reopening with
  isolated test values and `integration_test.db`. Separate `seed` and `verify`
  process launches also passed with `--no-uninstall`, preserving both the key
  and SQLite row. The initial relaunch attempt without that flag failed because
  Flutter uninstalled the test app between phases, removing its data.
- The full formatting check reports 12 pre-existing files outside this fix;
  the changed Dart files are formatted.
- This run did not exercise an OS backup or restore transport. The separate
  launch and restore phases are documented in
  [integration_test/BACKUP_STORAGE.md](integration_test/BACKUP_STORAGE.md).

### PR 39 native verification (17 November 2026)

- On an iPhone 17 Pro simulator running iOS 26.5, the native Keychain cache
  survived separate seed and verify launches alongside the SQLite fixture.
  The cleanup phase passed. Two onboarding runs displayed the iOS notification
  alert. **Allow** granted OS authorization and turned the switch on.
  **Don’t Allow** denied OS authorization and left the switch off.
- The Android restore test checks the matching SQLite fixture and the absence
  of all four secure-storage preference files before opening the plugin. It
  then checks that a different key can be written, read, and cleared.
- On a Google Play Android 15 emulator (API 35), Google's device-transfer
  test transport backed up the fixture and Android restored it on reinstall.
  The restore journey passed with fresh KeyStore state.
- Android's local backup transport also passed a separate backup and reinstall
  on the same emulator, exercising the cloud-backup rules. The initial local
  backup exceeded quota because of extracted Flutter debug assets. Removing
  those assets from the dedicated test installation let the backup complete.
  Google-hosted cloud restore and the API 30-and-earlier runtime path remain
  unverified.
- Dependency resolution, static analysis, and whitespace checks passed. The
  host suite passed 586 tests with one existing skip. The repository-wide
  formatting check identified ten pre-existing files. Both changed Dart files
  passed formatting.

### Onboarding permission service verification (17 November 2026)

- Notification requests now pass through `PermissionsService`, `OnboardingRepository`,
  and `ProfileCubit`; `OnboardingForm` no longer imports `permission_handler`.
- All 23 focused permission/onboarding tests passed, including eight new tests for
  granted/denied/restricted/permanently denied results, platform failure and retry,
  switch behavior, and disposal during a pending request. Existing onboarding
  rollback/idempotency tests remain passing.
- `flutter pub get`, `dart analyze`, changed-file formatting, and `git diff --check`
  passed. Full host suite: 572 passed, one existing migration test skipped, four failed.
- The four failures also reproduce with the original source in an isolated copy:
  three onboarding UI tests search for the previous mixed-case submit label, and
  one backup settings test searches for previous export button labels.
- The repository-wide formatting check reports 14 pre-existing files needing
  formatting; those files were left unchanged. No device journey was run.

### Reminder permission gating verification (17 November 2026)

- All 19 focused reminder/onboarding permission tests passed. New coverage checks
  denial for each reminder, disabling without a permission request, and disabled
  controls/disposal during a pending request.
- Dependency resolution, static analysis, changed-file formatting, and whitespace
  checks passed. The full host suite passed 577 tests with one existing migration
  test skipped and the same four pre-existing UI label failures documented above.
- The repository-wide formatting check reports 13 other files needing formatting.
  No device journey was run; reminder scheduling remains unimplemented.

### DAO transaction isolate regression (21 November 2026)

- `Dao.startTransaction` keeps the open database connection and callback in
  their owning isolate. Wrapping them in `Isolate.run` caused FFI transactions
  to fail with `Database not found`; sqflite already dispatches SQLite work to
  a background executor.
- `test/src/services/dao_transaction_test.dart` covers committed writes and
  callback state, rollback on an `Err` result with a successful retry, and
  rollback with propagation of callback exceptions. All three tests reproduced
  the isolate regression and pass after the fix.
- Dependency resolution, repository-wide formatting, static analysis, and
  whitespace checks passed. The host suite passed 688 tests with one existing
  test skipped. Device integration journeys were not run.

### Meal-plan removal verification (24 November 2026)

- Removed the meal-plans feature end to end: 8 SQLite meal-plan models and
  tables (create schema reduced from 45 to 37 tables, schema version remains 1
  under the pre-release policy), `MealPlanPhase`, `lib/src/data/repositories/meal_plans/`,
  `lib/src/ui/meal_plans/`, `/meal-plans*` routes, `PlannedMealsWidget`, and
  `MealPlanRepository`/`MealPlanRecordRepository`/`MealPlanCubit`/`MealPlanRecordCubit`
  wiring across `MyApp`, Home, and `MacroTrackerScreen`.
- Replaced Home's second `ActivePlansCarousel` slide with `ActiveMacroGoalWidget`
  and `EmptyMacroGoal` (labels `Workout` and `Macros`), keeping Foods, Recipes,
  Macro Goals, and Daily Nutrition tracking intact. Removed `Meal Plans` from
  Home's Nutrition quick-action menu (13 total destinations).
- `flutter pub get`, repository-wide `dart format --output=none --set-exit-if-changed lib test integration_test`
  (593 files unchanged), `dart analyze` (no issues), `flutter test` (679 passed,
  1 existing skip), and `git diff --check` all passed. Device integration
  journeys were not run.

### JSON data export verification (4–5 December 2026)

- Added `toJson()` / `fromJson()` across all 38 SQLite models and `JsonData`
  helpers (`toMap()` / `fromMap()` / `toJson()`), `JoinDao.selectMany`,
  `LocalFileStorageService.getExportsDirectory` / `saveExportJson` /
  `presentExportFile` / `cleanupExportFiles`, `JsonExportDto`,
  `BackupRepository.exportDataToJson()`, `BackupCubit` / `BackupState`, `MyApp`
  provider wiring, and `DataExport` `"Export data"` integration.
- `BackupRepository.exportDataToJson()` reads the latest applied `up` migration
  and all 34 user/app data tables atomically inside a SQLite transaction, offloads
  JSON conversion and `jsonEncode` to `Isolate.run`, stages the file under
  `<appDocs>/exports/` (excluded from Android Auto Backup `app_flutter/exports`
  and marked `isExcludedFromBackup` on iOS), and presents the platform
  save/share dialog (`ACTION_CREATE_DOCUMENT` on Android via `MainActivity`,
  `UIActivityViewController` on iOS via `AppDelegate`). Mobile/external exports
  clean up the sandbox staging file and stale exports afterward (or on
  cancellation/failure), while non-mobile hosts prune older export files to
  retain only the latest export.
- `flutter pub get`, `dart format --output=none --set-exit-if-changed lib test integration_test`
  (616 files unchanged), `dart analyze` (no issues), `flutter test` (763 passed,
  1 existing skip, including `model_json_test.dart`,
  `local_file_storage_service_test.dart`, `backup_repository_test.dart`,
  `backup_cubit_test.dart`, and `data_backup_settings_config_test.dart`), and
  `git diff --check` all passed. Device integration journeys and native Android/iOS
  compilation/runtime checks for platform channels were not run on this Linux host.

### Dependency & YouTube player v11 verification (5 December 2026)

- Upgraded dependencies including `youtube_player_flutter` `^11.0.0`, raising the
  resolved SDK floor to Flutter `>=3.50.0` / Dart `^3.14.0` (verified on Flutter
  3.50.0 / Dart 3.14.0).
- Migrated `YoutubeVideoPlayer` from `youtube_player_iframe`/`webview_flutter` to
  `youtube_player_flutter` v11 (`onLoadError`, `loadError` stream checks,
  synchronous `cueVideoById`/`loadVideoById`/`close`, controller recreation on
  retry), replaced `FakeWebViewPlatform` with `FakeYoutubePlayerPlatform`, and
  added load-error/retry widget test coverage.
- `flutter pub get`, repository-wide `dart format --output=none --set-exit-if-changed lib test integration_test`
  (609 files unchanged), `dart analyze` (no issues), `flutter test` (735 passed,
  1 existing skip), and `git diff --check` all passed. Device integration
  journeys and native Android/iOS builds were not run.

### SQLite database snapshot export verification (5 December 2026)

- Added `DatabaseHelper.exportSnapshotTo()` (`VACUUM INTO ?` with a
  `PRAGMA wal_checkpoint(TRUNCATE)` + file-copy fallback for pre-3.27 SQLite),
  `LocalFileStorageService.saveExportSnapshot()`, `DbSnapshotExportDto`,
  `BackupRepository.exportDatabaseSnapshot()`, `BackupExportKind` /
  `BackupState` / `BackupCubit.exportDatabaseSnapshot()`, and `DataExport`
  `"Database snapshot"` UI wiring.
- `flutter pub get`, `dart format --output=none --set-exit-if-changed lib test integration_test`,
  `dart analyze` (no issues), `flutter test` (781 passed, 1 existing skip), and
  `git diff --check` all passed.
- Device E2E integration tests (`integration_test/db_snapshot_export_journey_test.dart`)
  passed on both iOS Simulator (`DFDFA3A2-277F-486A-BB74-E8007BA9CBE6`, iOS 26.5)
  and Android Emulator (`emulator-5554`, Android 15 / API 35), verifying
  on-device SQLite snapshot creation, `PRAGMA integrity_check == 'ok'`, schema
  version and persisted rows, native `myfitnesstale/file_export` channel
  validation with `application/vnd.sqlite3`, iOS backup exclusion and share sheet
  presentation, and sandbox cleanup.

### Cardio rebase & backup JSON serialization verification (5 December 2026)

- Rebased `tugascript/add-cardio` onto `origin/master`, added `toJson()` /
  `fromJson()` across the updated `Exercise` model and all 7 new cardio /
  exercise-subtype SQLite models (`StrengthExercise`, `CardioExercise`,
  `CardioGoal`, `WorkoutCardioSet`, `WorkoutCardioSetExercise`,
  `WorkoutCardioSetRecord`, `WorkoutCardioSetExerciseRecord`), and wired all 41
  user/app domain tables into `BackupRepository.exportDataToJson()`.
- `flutter pub get`, `dart format --output=none --set-exit-if-changed lib test integration_test`,
  `dart analyze` (no issues), `flutter test` (912 passed, 1 existing skip), and
  `git diff --check` all passed. Device integration journeys were not re-run in
  this pass.

### Strength workout exercise option switching verification (5 December 2026)

- Added first-set-only strength `WorkoutSetExerciseOption` switching on
  `ActiveWorkoutScreen` (`ActiveWorkoutCubit`, `ActiveWorkoutState`,
  `ActiveExerciseCard`, `ActiveSetExerciseLog`) and `CreateWorkoutRecordScreen`
  (`CreateWorkoutRecordEditor`) via `WorkoutSetExerciseOptionChoice` and
  `WorkoutSetExerciseOptionModal`, plus responsive overflow fixes for 320px at
  200% text scaling on `ActiveExerciseCard`, `ActiveProgressBar`, and
  `CreateWorkoutRecordEditor`.
- Hardened `WorkoutRecordRepository` (`upsertWorkoutSetExerciseRecord`,
  `batchCreateWorkoutRecord`, `batchUpdateWorkoutRecord`) to validate template
  ownership, strength exercise type, configured option membership, and a single
  consistent `exerciseId` per `workoutSetExerciseId` across sets, and to
  recompute `workout_records.muscle_groups` / `muscles` on `exerciseId` updates;
  included `exercise` and `options` in `WorkoutSetExerciseDto.props`.
- `flutter pub get`, `dart format --output=none --set-exit-if-changed lib test integration_test`
  (690 files unchanged), `dart analyze` (no issues), `flutter test` (928 passed,
  1 existing skip, including `workout_record_service_exercise_options_test.dart`,
  `active_workout_state_test.dart`, `active_workout_exercise_options_test.dart`,
  `create_workout_record_options_test.dart`, and
  `update_workout_record_options_test.dart`), and `git diff --check` all
  passed. Device integration journeys were not run in this pass.

### Local JSON data import verification (5 December 2026)

- Added native `myfitnesstale/file_import` channels on Android (`MainActivity`
  `ACTION_OPEN_DOCUMENT` with 50 MiB cap and lifecycle state preservation) and
  iOS (`AppDelegate` `UIDocumentPickerViewController` for `UTType.json`),
  Android backup exclusion rules for `app_flutter/imports`,
  `LocalFileStorageService.getImportsDirectory` / `pickImportJsonFile` /
  `cleanupImportFiles`, `JsonImportDto`,
  `BackupRepository.importDataFromJson()`, `BackupState` /
  `BackupCubit.importDataFromJson()`, `ImportDataModal` (`AppModal`), and
  `OnboardingScreen` `"Import data"` `AppOutlinedButton` wiring above
  `OnboardingForm`.
- `flutter pub get`, `dart format --output=none --set-exit-if-changed lib test integration_test`,
  `dart analyze` (no issues), `flutter test` (921 passed, 1 existing skip), and
  `git diff --check` all passed.
- Device E2E integration tests (`integration_test/json_import_journey_test.dart`)
  passed on both iOS Simulator (`DFDFA3A2-277F-486A-BB74-E8007BA9CBE6`, iOS 26.5)
  and Android Emulator (`emulator-5554`, Android 15 / API 35), verifying
  `OnboardingScreen` button placement, `ImportDataModal` platform-specific
  disabled Drive button (`FROM ICLOUD` / `FROM GOOGLE DRIVE` as of 5 December
  2026; enabled on PR #80 once scheduled cloud backup landed), native
  `myfitnesstale/file_import` channel validation, iOS document picker
  presentation, real-device JSON export -> wipe -> atomic FK-safe import
  round-trip, and `ProfileCubit.loadInitialData()` transition to `HomeScreen`.

#### Scheduled cloud & local folder backup verification (21 December 2026, PR #80)

- Added `integration_test/scheduled_cloud_backup_journey_test.dart` (native
  platform channel lock/schedule/confinement smoke checks in Phase A and
  in-memory scheduled encrypted backup, pruning, and restore journey in Phase B)
  and updated `integration_test/json_import_journey_test.dart` to expect the
  enabled cloud import button.

#### Phase 1 & 2 features, hardening, and E2E verification (23 December 2026)

- Added `integration_test/phase1_phase2_features_journey_test.dart` exercising
  all six Phase 1 & 2 flows end to end against isolated `integration_test.db`:
  1. Home welcome quote (`home-welcome-quote`) present in `kWelcomeQuotes` and
     stable across Profile ↔ Home tab switches;
  2. Standalone cardio exercise records (`E2E Tempo Run`, `5000 m` record creation,
     `LatestCardioExerciseRecord`, `CardioExerciseRecordsChart`, Chart→List
     toggle, `CardioExerciseRecordCard`, automatic `CardioGoal` completion in
     SQLite, and `ExerciseProgressScreen` Cardio tab);
  3. Weight EWMA trendline and weekly rate (`weight-trend-metric`,
     `weight-weekly-rate-metric`, `Trend (EWMA)` legend) with 10 daily entries;
  4. Training Analytics (`2 (1S · 1C)`, summary metrics, weekly volume
     Tonnage↔Sets toggle, muscle volume heatmap, and `4W`/`8W`/`12W` window
     switching);
  5. Local-only crash logs (`LocalCrashLogService` backup exclusion, path and
     token redaction, Profile Diagnostics clear confirmation and snackbar);
  6. Standalone `.db` SQLite snapshot export and validated round-trip atomic
     restore (`BackupRepository.importBackupFromStagedFile`, restoring mutated
     profile name and preserving cardio records while cleaning up staged files).
- Simulator E2E results:
  - Android Emulator (`Medium_Phone_API_35`, `emulator-5554`, API 35):
    `flutter test integration_test/phase1_phase2_features_journey_test.dart -d emulator-5554`
    passed (`00:39 +1: All tests passed!`).
  - iOS Simulator (`iPhone 18 Pro`, `4BCE7A10-9B93-47B5-A6D5-9D8FEF529D06`, iOS 27.2):
    `flutter test integration_test/phase1_phase2_features_journey_test.dart -d 4BCE7A10-9B93-47B5-A6D5-9D8FEF529D06`
    passed (`00:41 +1: All tests passed!`).
- Post-rebase verification baseline (on `origin/master` `ed4ead18`):
  - `flutter pub get --enforce-lockfile`: passed;
  - `dart format --output=none --set-exit-if-changed lib test integration_test`:
    924 files (0 changed);
  - `dart analyze`: no issues found;
  - `flutter test --reporter compact`: 1,684 passed, 1 skipped; one pre-existing
    `pr87_blockers_regression_test.dart` test (`MacroGoalEditScreen atomically rolls back goal creation on draft delete failure and publishes once after restart`)
    hit a transient `!timersPending` flake under parallel load and passed
    standalone (`47/47`);
  - `git diff --check origin/master...HEAD`: clean.
- Added `ValueKey('exercise-log-progress-button')` to both strength and cardio
  `Log Progress` buttons in `ExerciseDetailScreen` (uncovered by the E2E test).
- Performance benchmark regressions/improvements are tracked in [PERF.md](PERF.md)
  §6 (`test/src/performance/phase1_phase2_performance_test.dart`).

## Design system & UI architecture

UI code is organized into three enforced layers documented in [DESIGN_SYSTEM.md](DESIGN_SYSTEM.md):

- **`lib/src/ui/core/design_system/`**: Domain-agnostic design tokens (`AppColorsExtension`, `AppSizes`, `AppBarTokens`, `AppSizesScope`, and `context.appColors` / `context.appSizes` / `context.appBarTokens` / `context.appTheme` extensions) plus normalized `App*` primitives (`AppCard`, `AppCallout`, `AppElevatedButton`, `AppOutlinedButton`, `AppTextButton`, `AppIconButton`, `AppEditIconButton`, `AppDeleteIconButton`, `AppFab`, `AppSegmentedButton`, `AppTextFormField`, `AppDropdown`, `AppSwitch`, `AppSwitchTile`, `AppCheckboxTile`, `AppIconsSwitch`, `AppWheelPickerSheet`/`Field`, `AppDatePickerField`, `AppTimePickerField`, `AppDateRangeFilterBar`, `AppModal`, `AppConfirmationDialog`, `AppBottomSheet`, `AppSnackBar`, `AppBadge`, `AppChip`, `AppMetricTile`, `AppLinearProgressBar`, `AppCarousel`, `AppPaginatedList`/`Grid`, `AppLineChart`, `AppEmptyState`, `AppErrorState`, `AppEntityErrorScreen`, `AppNotFoundScreen`, `AppSkeleton`, `AppScaffold`, `AppSection`, `AppFormSection`, `AppFormSectionHeader`, `AppExpandingSection`, `AppResponsiveFields`) exported via `design_system.dart`.
- **`lib/src/ui/common/`**: Shared fitness-domain widgets and multi-feature shells (`DifficultyBadge`, `SetTypeBadge`, `CardioSetTypeBadge`, `GoalPhaseBadge`, `ProgressStatusBadge`, `OptionalBadge`, `MuscleBadge`, `MuscleGroupBadge`, `MusclesDiagram`, `MusclesSvgLoader`, `MusclesData`, `MusclesWrap`, `MusclesCarousel`, `ExerciseTypeToggle`, `CardioDurationInput`, `FavoriteIconButton`, `FavoriteCheckbox`, `CreatedByIcon`, `CreatedByCheckbox`, `EntityHeaderEditCard`, `LatestRecordCard`, `ActiveGoalCard`, `WorkoutSetSummary`, `RecordHistorySection`, `ChartPointDetailsModal`, `CommonEntitySearchForm`, `SearchFavoriteForm`, `EntitySearchModal`, `EditorWorkspace`, `EditorItem`, `EditorFormStyle`, `EditorRowNotifier`, `EditorRowsController`, `EditorRowsHost`, `UnpublishedEditors`, `EditorChoiceOption`, `showEditorChoiceModal`, `openEditorForm`, `AppPicture`, `AppPictureEditor`, `AppVideoPlayer`, `YoutubeVideoPlayer`) exported via `common.dart`.
- **`lib/src/ui/<feature>/`**: All eight feature folders (`foods`, `recipes`, `weight`, `macros`, `home`, `workout_plans`, `exercises`, `workouts`) compose screens and widgets on top of `core/design_system/` and `common/` without `sizes` prop-drilling.
- **Automated enforcement**: `test/src/architecture/design_system_guard_test.dart` runs in `flutter test` and verifies layer import isolation, zero rounded-corner/circular geometry usage, zero `MediaQuery.of` usage, zero `ThemeData`/`AppSizes`/`AppColorsExtension` widget constructor fields, zero hardcoded `Colors.*` outside `core/`, and zero unapproved raw Material primitives outside `core/design_system/` (requiring explicit `// design-system-allow: <reason>` comments for genuinely custom exceptions).

## Known gaps and release blockers

- No local AI trainer (Phase 3 optional paid subscription).
- No cloud sync, account system, Apple Watch app, or Wear OS app (Phase 3).
- Production release signing keys, Google Drive OAuth (`com.kiwiscript.myfitnesstale` + SHA-1), Apple iCloud container provisioning, final store screenshots, and physical-device release smoke verification remain manual steps documented in [RELEASE.md](RELEASE.md).
- No unified chronological activity timeline.
- No historical child-workout detail in plan history.
- Macro tracker navigation, date picker, and Week/Month day selection are limited to the preceding 365 days through today; nutrition records older than 365 days remain in SQLite but are currently inaccessible through the tracker UI.
- OS termination during an active timer remains an unverified lifecycle case.

## Database policy

Native SQLite migration coverage is in
`integration_test/database_migration_journey_test.dart`: concurrent initialization,
legacy-v1 ledger adoption, close/reopen, failed create/upgrade/rollback recovery,
version and ledger consistency, profile preservation, and foreign-key/integrity
checks using the platform sqflite plugin. The Android runner
`tool/test_android_database_migrations.sh` additionally force-stops the app inside
create, upgrade, and rollback transactions and verifies recovery in a fresh
process. The iOS simulator runner `tool/test_ios_database_migrations.sh` runs the
same native journeys and kills the app with `SIGKILL` inside each transaction,
then verifies recovery in a fresh process while preserving the database sandbox.
Only `integration_test.db` is used. Run instructions and remaining
lifecycle limits are in `integration_test/DATABASE_MIGRATIONS.md`.

Verification on 23 November 2026: all five native journeys and all three
force-stop/recovery pairs passed on a physical Pixel 7 (Android API 37).
Dependency resolution, formatting (619 files unchanged), analysis (no issues),
the host suite (696 passed, one existing skip), shell syntax, and whitespace
checks passed. The interrupted invocations intentionally report incomplete
tests after force-stop; each following recovery invocation passed.

iOS verification on 23 November 2026: all five native journeys and all three
SIGKILL/recovery pairs passed on the dedicated iPhone 17 Pro simulator running
iOS 26.5. Recovery preserved the per-run profile fixture, schema version, ledger,
and SQLite integrity after interrupted creation, upgrade, and rollback. The host
suite passed 696 tests with one existing skip; dependency resolution, formatting
(619 files unchanged), analysis, shell syntax, and whitespace checks passed.
Older Android APIs, physical iOS process termination, background suspension,
locked-device data protection, jetsam, power loss, OS upgrades, and app-binary
downgrade compatibility remain unverified by this suite.

The current create schema is version 1. `DatabaseHelper` ensures the
`migrations` table (`Migration` model) exists first in `onOpen` before running
schema creation, roll-forward upgrades, or `rollbackTo` / `onDowngrade`
rollbacks inside explicit SQLite transactions (`PRAGMA user_version` is updated
inside each transaction). Each execution inserts an `applied` or `rolled_back`
`Migration` row atomically inside the transaction, or inserts a `failed` row
with `failed_at` and `failure` outside the transaction if it rolls back (and
backfills a baseline v1 `applied` row only for pre-existing `user_version == 1`
databases lacking one). Because no public release or external beta compatibility
baseline exists, development databases are disposable and may be recreated after
schema changes.

The backup tables were added to the version 1 create schema without an upgrade
migration. Existing development databases created before this addition require
an explicit developer reset/recreation to obtain them. Initialization does not
automatically reset or upgrade those databases.

The first external beta must establish the non-destructive compatibility
baseline. Every later schema increment must include ordered migrations,
representative upgrade fixtures, preservation checks, and foreign-key
validation.

## Main-thread performance & SQLite optimizations

Implemented on branch `tugascript/main-thread-perf` (PR #84):

- **Debug logging gate, startup concurrency & notification coalescing (`lib/main.dart`, `local_notifications_service.dart`)**: `Logger.root.level` is gated to `Level.ALL` in `kDebugMode` and `Level.OFF` in profile/release builds (with the `debugPrint` listener registered only in `kDebugMode`). Database initialization and portrait orientation locking run concurrently via `Future.wait`, local notification initialization is deferred post-first-frame, and `LocalNotificationsService.initialize()` coalesces permissive base initialization via `_initFuture` without letting a failing `requireLocalTimezone: true` caller poison concurrent permissive callers.
- **SQLite pragmas, hardened chunked `INSERT ... RETURNING id`, and composite/`COLLATE NOCASE` indexes (`database_helper.dart`, `dao.dart`, `join_dao.dart`, `lib/src/data/models/sqlite/`)**: Enabled `PRAGMA foreign_keys = ON` (strict) plus guarded optional pragmas (`busy_timeout = 5000` and `journal_mode = WAL` via `rawQuery`, `synchronous = NORMAL` when WAL is active, `temp_store = MEMORY`, `cache_size = -8000`). Probed `sqlite_version()` once on configure to cache `supportsWindowFunctions` (≥ 3.25) and `supportsInsertReturning` (≥ 3.35), resetting capabilities if `_onOpen` fails. `Dao` keeps the universally safe `maxSqlVariables = 900` limit (avoiding Android `-DSQLITE_MAX_VARIABLE_NUMBER=999` failures), quotes validated SQL identifiers (rejecting empty/NUL names), enforces uniform row keys at runtime with `ArgumentError`, guarantees transaction atomicity on `insertManyReturningIds` whenever `trx == null` (and opens the DB before reading capability flags), and `JoinDao.insertMany` uses `Dao.enqueueMultiRowInsert`. Added composite/covering/`COLLATE NOCASE` indexes verified via `EXPLAIN QUERY PLAN` while retaining non-redundant BINARY and position-leading indexes.
- **Pure SQL duplication fast path with parity & fail-closed guards (`workout_repository.dart`, `workout_plan_repository.dart`)**: For `hydrateDetails: false` on SQLite ≥ 3.25, clones strength workouts (options + active/future targets), cardio workouts, and workout plans inside SQLite using `ROW_NUMBER() OVER (ORDER BY id ASC)` CTEs with `*Columns.id.value`, `Result` returns on all helpers, fail-closed row-count guards against cross-version orphans, exercise subtype existence checks, and full summary recomputation (including `total_reps == 0` backfill) matching `hydrateDetails: true` and the `< 3.25` fallback. Removed dead `_prefetchedWorkout*` / `clearPrefetchedWorkout*()` code from cubits.
- **Unified batched workout record saves & bulk repository inserts (`workout_record_repository.dart`, `exercise_repository.dart`, `food_repository.dart`, `recipe_repository.dart`, `macro_tracking_repository.dart`)**: Unified strength and cardio batch inserts into one generic `_insertBatchSetRecords` helper, parallelized `_prepareBatchRecordData` reads via `Future.wait`, batched unconditional 4-table child deletes + update in `batchUpdateWorkoutRecord`, and switched remaining row-by-row inserts in `createEquipments` (with duplicate-ignore fallback and external-transaction `SAVEPOINT`), `createExercises` (exhaustive `switch` + external-transaction `SAVEPOINT` + `insertManyReturningIds` subtype rollback check), `createFood`/`updateFood`, `_insertRecipeItems`, and `_insertDayMacroGoals` to batched inserts.
- **Backup import (`backup_repository.dart`, `backup_json_codec.dart`)**: Switched `_restoreDecodedImport` to `Dao.enqueueMultiRowInsert(..., ignoreConflicts: false)` and removed the redundant `DateUtilities.getDateFromUnix` allocation per row after range validation.
- **Canonical 19-bit `MusclesSvgLoader` & zero-alloc `Formatters` (`muscles_svg_loader.dart`, `formatters.dart`)**: Replaced `provideSvg` regex rewriting and dead helper methods with an O(1) bitmask-backed `_MusclesColorMapper` derived directly from `muscleToSvgRegionIds` (single source of truth), canonicalizing equivalent muscle enums (e.g. `chest`/`upperChest`/`lowerChest`) to the same `svg.cache` key. Replaced `DateFormat` allocations in `Formatters.formatDate`/`formatDateTime`/`formatTime` with integer padding helpers (using `.abs()` on years to match `intl` on negative years).
- **Design-system `AppSkeleton.sliver`, lazy tabs & keep-alive slivers**: Added `AppSkeleton.sliver` (enforcing `BorderRadius.zero`) and banned raw `Skeletonizer`/`SliverSkeletonizer` (including named constructors such as `.sliver` and `.zone`) in `design_system_guard_test.dart`. Removed `MainNavigationScreen` startup warm-up timers so tabs mount only on first visit, added targeted `buildWhen` predicates on `HomeScreen`'s three nested `BlocBuilder`s, converted unbounded list screens (`EquipmentDetailsScreen` with `Padding` + `Expanded(CustomScrollView)`, `MacroGoalsScreen`, `WorkoutTargetsScreen`, `WorkoutDetailScreen`, `WorkoutHistoryDetailScreen`) to `CustomScrollView` + `SliverList.builder`, kept off-screen edits/focus/accordions alive via `AutomaticKeepAliveClientMixin` on `WorkoutTargetsScreen` and `WorkoutHistoryDetailScreen`, and hardened `WorkoutDetailScreen._jumpToBlock` with cancellation tokens, `didUpdateWidget` invalidation, listener pruning/clamping, adaptive convergence bounds, and selection committed only after reaching the block.

Host microbenchmarks (`sqflite_common_ffi`, 1 warm-up + 5 measured runs, median):

- 40-set strength workout duplicate (`hydrateDetails: false`, modal-dismiss write latency; destination `WorkoutDetailScreen` hydrates via `getWorkout`): **21.54 ms -> 8.56 ms (v1) -> 4.47 ms (v2.1, 4.8x faster than `master` with full parity, orphan & subtype guards)**
- 12-week plan duplicate (`hydrateDetails: false`, modal-dismiss write latency; destination hydrates via `getWorkoutPlan`): **18.99 ms -> 7.35 ms (v1) -> 3.27 ms (v2.1, 5.8x faster than `master` with orphan guards)**
- 40-set workout record batch save: **37.25 ms -> 4.49 ms (v1) -> 4.36 ms (v2.1, 8.5x faster than `master`)**
- Backup import restore (2,102 rows): **62.14 ms -> 29.16 ms (v1) -> 28.95 ms (v2.1, 2.1x faster than `master`, `maxSqlVariables = 900`)**
- `MusclesSvgLoader` cold uncached compile: **9.65 ms -> 8.40 ms (v1) -> 7.79 ms (v2.1, 1.24x faster; zero regex; equivalent regions share `svg.cache` keys)**
- `WorkoutDetailScreen` 30-set initial build: **30 -> 5** `WorkoutSetCard` widgets (6x fewer)
- `MainNavigationScreen` unvisited tabs after 600ms: **0**

## Optimize-launch follow-up (`tugascript/optimize-launch`)

- **Shared history primitives & date policy (`lib/src/data/utils/ewma_trend_calculator.dart`, `strength_trend_calculator.dart`, `lib/src/ui/common/history/`)**: Extracted generic gap-adjusted `EwmaTrendCalculator` (supporting daily `average`, `max`, and `min` aggregation) reused by both `WeightTrendCalculator` and `StrengthTrendCalculator`. Added `HistoryDatePolicy` (`earliestDate = DateTime(2000)`, `defaultRangeDays = 90`, `detailPageSize = 50`, `globalPageSize = 20`, rolling `1W · 1M · 3M · 1Y · All` presets with no 365-day window cap), `RecordHistoryHeader`, and `RecordHistorySliverFooter`.
- **Unified lazy sliver history, uncapped LTTB charts & single load ownership (cardio, strength, weight)**: All three detail/chart histories (`CardioExerciseRecordsHistory`, `ExerciseRecordsHistory`, `WeightRecordsHistory`) render inside `CustomScrollView` + `SliverList.separated`, load full ranges in Chart mode (`limit: null`, zero truncation banner) with automatic LTTB visual downsampling in `AppLineChart` (≤180 plotted spots, dots hidden >60, multi-year `MMM 'yy` X-axis ticks), reuse loaded records switching Chart → List (0 extra queries), and paginate List mode in pages of **50**. Both global progress histories (`CardioProgressHistory`, `ExerciseProgressHistory`) are stateless slivers owned solely by `ExerciseProgressScreen` (post-frame scope-repair flags removed). `HistoryDatePolicy.earliestDate` (`DateTime(2000)`) and the `1W · 1M · 3M · 1Y · All` quick preset chips (`AppDateRangeFilterBar`) are wired across all 7 history screens (cardio, strength, weight, workouts, workout plans) with no 365-day range cap.
- **Upgraded memoized strength chart (`ExerciseRecordsChart`) & cardio repository cleanup (`ExerciseRecordRepository`)**: Converted `ExerciseRecordsChart` into a memoized `StatefulWidget` with **Est. 1RM** / **Weight** / **Volume** switching, daily-best gap-adjusted EWMA trendline overlay (using daily min for `ExerciseWeightProgress.negative`), and Peak / Trend / Weekly Rate (or Peak Set / Avg Set on Volume) tiles. Deduplicated cardio create/update validation and goal-completion DTO assembly into private transactional helpers.
- **Fail-fast backup FK check (`BackupDbSnapshotReader`) & performance docs**: Replaced full `PRAGMA foreign_key_check` materialization with `SELECT 1 FROM pragma_foreign_key_check LIMIT 1` (with `PRAGMA foreign_key_check` fallback), added a 500-orphan FK rejection test and `DB_SNAPSHOT_READ_LARGE` (~25k rows + RSS delta) + `STRENGTH_CHART_REBUILD_365` benchmarks, fixed `CARDIO_HISTORY_LOAD_200` to exact 200 loaded / 201 after create, qualified host measurements in [PERF.md](PERF.md) with a Pre-Beta Low-Memory Device Profiling Checklist, documented the pre-cardio v1 `.db` snapshot boundary in [docs/BACKUP_FORMAT.md](docs/BACKUP_FORMAT.md), and fixed stale snapshot-restore wording in [README.md](README.md).
- **Verification**: Full host baseline green (`flutter pub get --enforce-lockfile`, `dart format` — 934 files unchanged, `dart analyze` — no issues, `flutter test` — 1,706 passed, 1 skipped, 0 failed, `git diff --check`). iOS simulator E2E (`iPhone 18 Pro`, iOS 27.2, `integration_test.db`) passed for `optimize_launch_journey_test.dart`, `phase1_phase2_features_journey_test.dart`, and `exercise_goals_records_ui_consistency_journey_test.dart`.

## Data-layer API hardening & performance follow-up (`tugascript/refactor-data-layer-apis`, PR #93)

- **Pagination & transaction contracts (`page_request.dart`, `paginated_dto.dart`, `repository_helpers.dart`, `dao.dart`, `join_dao.dart`, `editor_draft_dao.dart`, `where_builder.dart`, `result.dart`)**:
  - Sealed `Result<T, E>` (`Ok`/`Err`, throwing `StateError` on wrong accessor); Result-only repository transactions enforced across `lib/src/data/repositories/` by `test/src/architecture/repository_result_guard_test.dart` (comment/string lexer supporting nested block comments and multi-line checks).
  - Moved the Result transaction helper out of `Dao` into `repository_helpers.dart` as `runResultTransaction` so `Dao` stays a pure SQLite layer; deduplicated `runInTransactionOrSavepoint` savepoint rollback/release cleanup.
  - Added immutable `PageRequest` and removed the phantom SQLite model type parameter from `PaginatedDto<T>` (dropping raw `Food`/`Recipe` imports from `FoodCubit`/`RecipeCubit`).
  - Updated `fetchPaginatedWithTotal` to accept `PageRequest?` + `Transaction? trx` + optional `invalidInputType` (passed as `invalidInput` by `getExerciseRecords`, `getCardioExerciseRecords`, and `getWeightRecords`), skipping `COUNT(*)` for `pagination == null`, short first pages, and non-empty partial final pages (`offset > 0 && rows.length < limit`).
  - Added shared `validatePageRequest` and `applyDateRangeFilter` helpers in `repository_helpers.dart` (reused across 5 record repositories).
  - Hardened `Dao` (removed `selectPaginated`, guarded empty `orderBy`, `selectStringColumn` takes `Columns`, `enqueueDeleteManyInChunks` validates chunk size and quotes columns, shared `Dao.executeMultiRowInsert` with `JoinDao.insertMany`), `JoinDao` (`trx` on reads, `INNER JOIN`, qualified `WHERE`, empty `orderBy` guard), `EditorDraftDao` (`trx` support, explicit `delete`, non-null `write`), and `WhereBuilder` (`_unset` sentinel for explicit `null`, `List.unmodifiable(_args)`, direct `_args` copy in `andGroup`/`orGroup`).
- **Observable validation & model edge-case fixes**:
  - `ExerciseRecordRepository.createExerciseRecord` / `updateExerciseRecord`: reject negative `weight` and non-positive `reps` with `SingleErrorTypes.invalidInput`, load and validate the exercise/record inside the single write transaction via `_loadValidatedStrengthExercise`, check `recordId <= 0` and `!didUpdate`, and return static user-safe error messages instead of raw `${e.toString()}`.
  - `MacroTrackingRepository`: enforce `0..100000 ml` bounds on `updateWaterIntake`, unify `adjustWaterIntake`/`updateWaterIntake` via `_upsertWaterIntake` (skipping meal reload for newly inserted daily logs), reuse `_loadPortionNamesById`, extract `_hasNegativeMacros`, thread `preloadedMealLog` into `_recomputeAndLoadMealLog`, drop the redundant split-meal `UPDATE`, and reject `updateQuickFoodItem` on live single-item recipe meals while preserving legacy multi-item grouped meals and deleted-recipe quick-add fallbacks (clearing the dangling `recipe_id`).
  - Model/utility fixes: included `birthdate` in `Profile.props`/`toString`, enforced `is Map<String, Object?>` in 13 SQLite model `fromJson` parsers, handled negative inputs in `MaxStrengthCalculator`, return `null` for `<= 0` rounded results in `Micronutrients._scaleField`/`_divideField`, and fixed `BackupProvider.isCloudProvider`.
  - Intermediate repository helpers (`_insertEquipmentLinks`, `_hydrateFullExerciseDto`, `_loadValidatedStrengthExercise`, `_enqueueClearWorkoutRecordBatch`) return typed `Result<T, ServiceError<E>>` and propagate errors instead of letting DAO exceptions escape.
- **Measured performance optimizations (`sqflite_common_ffi`)**:
  - `WorkoutRecordRepository.getTrainingAnalytics` SQL pre-aggregation (`TrainingAnalyticsCalculator.calculateAggregated`): median `3943 -> 2877 us` (`1.37x`, max `7669 -> 3639 us`; `phase1_phase2` warm `5724 -> 3252 us`, `1.76x`; `1200 -> ~65` rows and `1200 -> 20` `muscles` JSON strings transferred).
  - `ExerciseRecordCubit` cardio in-memory post-mutation sync (symmetric in `WeightRecordCubit`, including selective `shouldClearSharedError` clearing on recovered mutations): create median `3138 -> 2196 us` (`1.43x`, avoiding chart skeleton teardown), delete median `1667 -> 335 us` (`4.98x`).
  - `ExerciseRepository._isCardioExerciseReferenced` single `EXISTS` query (4 -> 1 round-trips; removed 3 unused DAO fields): unref `1678 -> 1272 us` (`1.32x`), 2,000 cardio records `1685 -> 1259 us` (`1.34x`).
  - `ExerciseRepository.createEquipmentItems` batched duplicate/re-seed fallback (40 items): 50% existing `8762 -> 2499 us` (`3.51x`), 100% existing `11238 -> 2025 us` (`5.55x`).
  - `EditorDraftDao.write` single-statement `ON CONFLICT(scope) DO UPDATE` (gated on `supportsUpsert`, SQLite `>= 3.24`, after opening `db`): 200 writes `89209 -> 53253 us` (`1.68x`).
- **Verification**: Full host baseline green before review-fix commit (`flutter pub get`, `dart format` — 957 files unchanged, `dart analyze` — no issues, `flutter test` — 1,790 passed, 1 skipped, 0 failed, `git diff --check`), with contract coverage in `test/src/services/data_layer_contracts_test.dart`, `test/src/architecture/repository_result_guard_test.dart`, and `test/src/utilities/training_analytics_calculator_test.dart`.

## Next work

The core offline mobile fitness features, recurring reminder delivery, and
in-repo release configuration are implemented. Remaining pre-release work is
production signing keys, store provisioning (Google Drive OAuth and Apple iCloud
container), final store assets, and the physical-device smoke matrix in
[RELEASE.md](RELEASE.md), ahead of Phase 3 ecosystem and optional cloud/AI
components in [project.md](project.md).
