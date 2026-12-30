# My Fitness Tale: Delivery Plan

Entity model and file structure last aligned with the code and
[README.md](README.md) on 31 December 2026. For the
code-grounded implementation snapshot, see [PROJECT_STATE.md](PROJECT_STATE.md).

## Product objective

Build a reliable, private, local-first fitness companion. The first deliverable
is the Android and iOS mobile app; watch and cloud components come later.

The intended mobile product covers exercise progress, workouts and plans,
weight goals, meals and macros, and eventually a local-first AI trainer.
Gamification and social networking are outside the first major release.

## Delivery sequence

### Phase 1: complete and consolidate the mobile fitness features (Completed)

All core strength and cardio exercise, workout, goal, plan, weight, food, recipe,
and macro-tracking flows — including **standalone cardio exercise records and
Quantity/Duration/Rate progress charts** (`cardio_exercise_records` with automatic
`CardioGoal` completion), **recurring local reminder notifications**
(`LocalNotificationsService`), **Home session-random motivational quotes**,
**brand icons & light/dark native splash screens**, final bundle ID
`com.kiwiscript.myfitnesstale`, and version `0.1.0+1` with pinned `pubspec.yaml`
dependencies — are implemented offline. Schema v1 is frozen at **49 tables**
(`migrations` + 48 create-schema tables; 44 exported user/app tables).

### Phase 2: beta-safety, backup, and release hardening

With the full mobile feature set and SQLite data model now implemented, establish data
preservation and release readiness:

#### P2 — Complete local backup and restore

The version 1 database registers **49 tables** (`migrations` plus 48
domain/backup/draft/seed tables in the create schema), including `backup_configs`,
`backup_passkeys`, and `backups` (with `ON DELETE SET NULL` references to
preserve history).
`data/services/backup/` provides `BackupCrypto` (passkey hashing/verification and key
derivation), destination adapters (`GoogleDriveBackupDestination`, `ICloudBackupDestination`,
`LocalFolderBackupDestination`), `BackupSchedulerService`, and `backup_background_entrypoint.dart`.
`data/services/secure_storage/secure_storage_service.dart` wraps platform key storage, and
`data/services/storage/local_file_storage_service.dart` handles sandboxed export staging,
OS backup exclusion, and native save/share.

Local **encrypted `.emftbackup`**, **compressed `.umftbackup`**, **plain `.json`**, and
**SQLite `.db` snapshot export**, plus **scheduled cloud/local folder backups** and
**Onboarding local/cloud restore**, are implemented end to end through `BackupRepository`
and `BackupCubit`:

- all SQLite models and `JsonData` helpers implement `toJson()` / `fromJson()`;
- exports read `latest_migration_data` and all 44 exported user/app tables atomically inside
  one SQLite transaction and encode in a worker isolate (GZIP level 3 for `.emftbackup` and
  `.umftbackup`);
- `exportDatabaseSnapshot()` produces a standalone `.db` snapshot via
  `VACUUM INTO` (with a WAL checkpoint copy fallback).

Remaining P2 backup/restore work (manual portal/device steps only — see [RELEASE.md](RELEASE.md)):

- physical-device verification of Google Drive OAuth (`com.kiwiscript.myfitnesstale`
  + release SHA-1 in Google Cloud Console) and Apple iCloud Documents /
  `BGProcessingTask` capability with final signing IDs.

SQLite `.db` snapshot **import and atomic restore** (`BackupDbSnapshotReader` +
`_restoreDecodedImport`) and the format-compatibility policy
([docs/BACKUP_FORMAT.md](docs/BACKUP_FORMAT.md)) are implemented.

Cloud sync remains optional Phase 3 work.

Acceptance criteria for backup and restore before release:

- a round trip preserves representative data and relationships across all feature
  domains (profile/settings, equipment, strength/cardio exercises and goals,
  workouts, records, weights, plans, plan history, and meals/macros);
- malformed and incompatible files do not modify the live database;
- rollback, foreign-key, and format-version behavior is tested;
- the compatibility policy is documented.

#### P2 — Release configuration & hardening

- [x] replace placeholder Android/iOS identifiers with `com.kiwiscript.myfitnesstale`, set display name `My Fitness Tale`, pin `pubspec.yaml` dependencies, and target `0.1.0+1` for the first public beta (without gamification, AI trainer, or watch companion apps);
- [x] add Android `key.properties` / CI env-var release signing config (`android/key.properties.example`, fail-closed unless `-PallowDebugReleaseSigning=true`);
- [x] add explicit Android R8/ProGuard release minification and resource shrinking (`android/app/proguard-rules.pro`);
- [x] add iOS Privacy Manifest (`ios/Runner/PrivacyInfo.xcprivacy`) wired into Xcode resources;
- [x] add local zero-telemetry sanitized crash-log capture (`LocalCrashLogService` + Profile export/clear) and `DatabaseHelper`/migration/observability logging;
- [x] add in-app **About** section in Settings (version, GPLv3 notice, offline Privacy summary modal, and Open-Source Licenses page);
- [x] add accessibility `Semantics` summaries on charts/muscle diagrams + semantics guideline tests;
- [x] add UX hardening: live debounced search with off-main-thread decoding, 50 blueprint SVGs & Home 7-day cadence grid, SQLite active-transaction Zone guards, and `UX_GUIDELINES.md`;
- [x] document privacy/data-retention ([PRIVACY.md](PRIVACY.md)), backup format ([docs/BACKUP_FORMAT.md](docs/BACKUP_FORMAT.md)), release process ([RELEASE.md](RELEASE.md)), security policy ([SECURITY.md](SECURITY.md)), changelog ([CHANGELOG.md](CHANGELOG.md)), and GitHub issue templates;
- [x] add GitHub Actions CI (`.github/workflows/ci.yml`) for formatting, analysis, host tests, and Android debug APK build;
- [ ] complete production signing keys, store assets, and the 10-item physical-device smoke matrix on real Android and iOS devices (see [RELEASE.md](RELEASE.md)).

#### Additional Phase 2 features

1. **Completed:** Actionable analytics — smoothed **Weight Trendline (EWMA) + weekly rate of change** on `WeightRecordsScreen`, and dedicated **Training Analytics** (`/workouts/analytics`) with 4W/8W/12W tonnage/sets charts and weekly muscle-group heatmap.

### Phase 3: extend the product ecosystem

These are separate products or optional paid add-ons, not requirements for the
first mobile release:

1. an Apple Watch and Wear OS workout companion (free);
2. a privacy-preserving **local-first AI personal trainer** (optional paid app subscription);
3. an identity and developer-log service;
4. optional encrypted backup and cross-device sync (optional paid subscription);
5. subscription verification and AI model distribution services.

Cloud fitness-data sync should remain optional so core offline tracking stays
local-first and free.

## Decisions already made

### Local-first is the default

Implemented mobile flows must work without a backend or account. All offline
features are completely free and unlocked. Future network features should be
optional and must not silently weaken local ownership.

### Pre-release database policy

The current development schema is version 1 and the app has not been released.
SQLite table models live under `lib/src/data/models/sqlite`, with bundled JSON
seed data in `assets/seeds/` and typed parsers in `lib/src/data/models/seeds/`.
`DatabaseHelper` in
`lib/src/data/services/sqlite/` registers the tables and enables foreign keys.
Backup, exercise-subtype, and cardio tables were added without a version bump or
upgrade migration; older development databases need explicit reset/recreation.
Initialization does not automatically reset them. Development databases may be
cleared after schema changes. The first external beta establishes the
compatibility baseline; after that, every schema change must include an ordered
migration, upgrade fixtures, data-preservation checks, and foreign-key
validation.

### Keep the layer boundaries and file structure

Use `SQLite Model -> DAO -> Repository -> Cubit/ViewModel -> Screen/Widget`.
Feature repositories live in `lib/src/data/repositories/<feature>/`, with `dtos/`
and `inputs/`; common contracts and query helpers live in `repositories/core/`.
Feature Cubits and immutable states live in `lib/src/ui/<feature>/view_models/`
and `view_models/states/`. Profile, onboarding, and backup UI live in `ui/home/`.

Keep date/enumeration/SQL helpers in `data/utils/`, presentation helpers in
`ui/core/utils/`, and `Result`, `Nullable`, and service errors in `lib/src/utils/`.
Reuse shared widgets and the size classes under `ui/core/`. Extend the existing
workout-plan scheduling helper under `repositories/workout_plans/utils/` where
appropriate. `BackupRepository` and `BackupCubit` own local exports, restores,
and scheduled cloud/local folder backup orchestration.

### Onboarding must remain atomic

Profile, settings, reminders, seed data, optional workouts, and the standard
plan are created in one SQLite transaction. Completion is written last, failed
attempts roll back, and retrying must not create duplicates.

### Device-test data must stay isolated

Integration journeys use `integration_test.db`. Test setup may delete only that
database and must restore production configuration during teardown.

## Verification baseline

Run before and after each delivery slice:

```sh
flutter pub get
dart format --output=none --set-exit-if-changed lib test integration_test
dart analyze
flutter test
git diff --check
```

The historical cross-platform fitness-journey baseline is from 21 August 2026:

```text
dart analyze
  No issues found

flutter test
  97 tests passed

flutter test integration_test -d emulator-5554
  7 journeys passed in 3m56s (Android 15 / API 35)

flutter test integration_test -d CB4D3190-72FB-4D34-A136-1352A1EB507B
  7 journeys passed in 3m41s (iPhone 16 Pro / iOS 18.5)
```

These are historical results, not a claim that the current working tree has
been reverified across every device journey. Later dated records in
[PROJECT_STATE.md](PROJECT_STATE.md) cover native database migration recovery,
local JSON and SQLite snapshot exports (including Android/iOS E2E snapshot
journeys), YouTube player v11 migration, and cardio training host coverage.

## Physical-device and release smoke matrix

Before release, verify:

1. onboarding with starter workouts both disabled and enabled;
2. all bottom-navigation, dashboard, and Home quick-action destinations;
3. profile, theme, units, and reminder preferences after restart;
4. weight records, chart points, and weight-goal CRUD;
5. equipment, strength/cardio exercises, filters, favorites, exercise records, and strength/cardio goals;
6. strength and cardio workout creation/editing, live completion/cancellation/resume, and history;
7. workout-plan creation/editing (with strength and cardio workouts), scheduling, progress, restart, and history;
8. foods, recipes, macro goals, diary logging, water, and day/week/month nutrition views;
9. narrow layouts, large text, screen readers, and interrupted app lifecycles;
10. backup/export followed by a verified restore on a clean installation.

## Definition of done

A change is complete when its behavior, empty states, and failure states are
handled; tests cover the new invariant; platform-specific behavior is checked
where relevant; documentation is updated when capability, risk, or priority
changes; and the standard verification commands pass.
