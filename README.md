# My Fitness Tale

My Fitness Tale is a local-first fitness tracker for Android and iOS. The app keeps fitness data in
an on-device SQLite database which acts as the main source of truth.

> **Project status:** beta-ready development build (`0.1.0+1`,
> `com.kiwiscript.myfitnesstale`). Phase 1 mobile features and Phase 2 backup,
> analytics, diagnostics, branding, CI, and release-config hardening are
> implemented in the Flutter mobile app. Final production signing keys, Google
> Drive OAuth SHA-1 registration, Apple iCloud container provisioning, store
> assets, and physical-device release smoke checks remain manual pre-release
> steps (see [RELEASE.md](RELEASE.md)).

## What works today

- Guided onboarding with selectable starter data packs and session-random motivational quotes on Home;
- Profile, theme, unit, and recurring local reminder notifications (Android/iOS via `LocalNotificationsService`);
- Equipment and strength/cardio exercise management;
- Strength **and cardio** exercise records, automatic goal completion, and switchable progress charts (estimated 1RM for strength; Quantity / Duration / Rate for cardio);
- Reusable basic, advanced, and cardio workouts;
- Live strength and cardio workout tracking, workout history, and **Training Analytics** (4W/8W/12W tonnage, sets, cardio duration, and weekly muscle-group heatmap);
- Weight records, **EWMA trendline + weekly rate of change**, charts, and weight goals;
- Strength and cardio goals, plus anatomical muscle targeting views;
- Multi-week workout plans (supporting strength and cardio workouts), active-plan progress, and plan history;
- Food and recipe libraries;
- Flat and calorie-cycling macro goals;
- Daily nutrition tracking with food, recipe, and quick-add entries, water intake,
  and day/week/month summaries;
- Local data export & atomic restore across **all four formats** (`.emftbackup` encrypted, `.umftbackup` GZIP-compressed, plain `.json`, and SQLite `.db` snapshots), scheduled cloud/local folder backups (Google Drive, iCloud Drive, Local Folder), and local sanitized crash-log export/clear (zero telemetry).

All offline features are completely free and unlocked.

For the detailed implementation snapshot and known limitations, see
[PROJECT_STATE.md](PROJECT_STATE.md).

## Project direction

The long-term goal is a private, local-first fitness tracker that brings the main parts of training
into one single mobile APP:

1. Exercise and progress tracking;
2. Workouts and workout plans;
3. Weight and weight-goal tracking;
4. Meals and macros;
5. Local-first AI personal trainer.

The goal is for it to be divided into four parts:

1. the Flutter mobile app;
2. an Apple Watch and Wear OS companion focused on workouts;
3. an IDP REST service built in the [DevLogs repo](https://github.com/tugascript/devlogs);
4. a main gRPC service for encrypted backup/sync, subscription verification, and AI model updates.

Only the mobile app exists in this repository today. Its meal and macro flows work offline; the AI
trainer, watch apps, accounts, and cloud services remain roadmap items. Gamification and social
networking existing on the original BuffQuest are outside the first major release. The ordered
roadmap is in [project.md](project.md).

## Getting started

### Requirements

- a Flutter SDK `>=3.50.0` compatible with Dart `^3.14.0` (verified with Flutter 3.50.0);
- Android Studio or Xcode for the target platform;
- Android SDK Platform 37.0 for Android builds;
- an Android emulator/device or iOS simulator/device.

Install dependencies and run the app from the repository root:

```sh
flutter pub get
flutter run
```

No cloud account or backend is needed for the implemented mobile flows.

## Development checks

Run the standard checks before submitting a change:

```sh
flutter pub get
dart format --output=none --set-exit-if-changed lib test integration_test
dart analyze
flutter test
git diff --check
```

Device journeys live in `integration_test/` and can be run against a selected target:

```sh
flutter devices
flutter test integration_test -d <device-id>
```

The test harness uses a dedicated `integration_test.db` and refuses to delete data while the
production `app.db` is selected.
For native SQLite migration checks and Android/iOS process-termination recovery,
see [Database migration verification](integration_test/DATABASE_MIGRATIONS.md).

## How the app is organized

It follows the [Guide to app architecture](https://docs.flutter.dev/app-architecture/guide) from the Flutter docs, using
a strict MVVM flow:

```text
SQLite Model -> DAO -> Repository -> Cubit/ViewModel -> Screen/Widget
```

- **Models** (`lib/src/data/models/sqlite`) define SQLite tables with `Columns` enums, map rows
  through `toMap()`/`fromMap()`, and serialize for backup export via `toJson()`/`fromJson()`. They
  are immutable `Equatable` data containers; nullable `copyWith` fields use `Nullable` to distinguish
  keeping a value from clearing it. Seed/onboarding constants live in `lib/src/data/models/constants`.
- **DAOs** (`lib/src/data/services/sqlite`) handle single-table CRUD against SQLite.
- **Repositories** (`lib/src/data/repositories/<feature>`) own domain rules, multi-table transactions, DTOs, and
  `Result`/`ServiceError` returns. Shared repository contracts, pagination/chunked-query helpers,
  media DTOs, and input contracts live in `repositories/core/`.
- **Cubits** live under `lib/src/ui/<feature>/view_models` and expose feature state to the UI.
- **Screens and widgets** under `lib/src/ui/<feature>` render routed screens (`*_screen.dart`) and feature UI, built on
  the domain-agnostic design system in `lib/src/ui/core/design_system` and shared fitness-domain widgets in
  `lib/src/ui/common` (see [DESIGN_SYSTEM.md](DESIGN_SYSTEM.md)).
- **Services** include SQLite persistence, sandboxed file/export storage (`data/services/storage`),
  backup crypto, scheduler, background entrypoint, and provider destinations (`data/services/backup`),
  network connectivity checks (`data/services/network`), notification permissions (`data/services/permissions`),
  and platform key storage (`data/services/secure_storage`). Local exports, restores, and
  scheduled cloud/local folder backups run through `BackupRepository` and `BackupCubit`.
- **GoRouter** (`lib/src/routing`) connects the four main areas: Home, Plans, Tracker, and Profile.

```text
.
├── android/                     # Android host project
├── assets/                      # Bundled fonts, icons, muscle SVGs
├── integration_test/            # Android/iOS journey tests
├── ios/                         # iOS host project
├── lib/
│   ├── main.dart                # Application entry point
│   ├── my_app.dart              # Root app, providers, and router
│   └── src/
│       ├── data/
│       │   ├── models/
│       │   │   ├── constants/   # Seed/onboarding constants
│       │   │   └── sqlite/      # SQLite table models
│       │   ├── repositories/    # Feature repositories, DTOs, inputs
│       │   ├── services/
│       │   │   ├── sqlite/      # Dao, JoinDao, DatabaseHelper
│       │   │   ├── backup/      # BackupCrypto, destinations, scheduler, background entrypoint
│       │   │   ├── network/     # Connectivity checks for scheduled cloud backups
│       │   │   ├── permissions/ # Platform permission requests
│       │   │   ├── secure_storage/ # Platform key storage wrapper
│       │   │   └── storage/     # Local file & export staging/presentation
│       │   └── utils/          # Enums, dates, SQL filters, strength helpers
│       ├── routing/             # GoRouter configuration
│       ├── ui/
│       │   ├── core/            # design_system/ (tokens & App* primitives), themes, utils, shared view_models
│       │   ├── common/          # Shared fitness-domain widgets & multi-feature shells
│       │   └── <feature>/       # screens/, view_models/, widgets/
│       └── utils/               # Result, Nullable, and service errors
├── test/                        # Unit and widget tests
├── PROJECT_STATE.md             # What is implemented now
└── project.md                   # What should be built next
```

Feature folders under `ui/` and `data/repositories/` are grouped around equipment, exercises, profile/onboarding,
weight, workouts, workout plans, foods, recipes, and macros. Repository folders also
include `backup/`, `onboarding/`, `profile/`, and `core/`; profile, onboarding, and backup UI live under `ui/home/`.
Feature UI state lives in `view_models/states/`, shared state in `ui/core/view_models/states/`, and
presentation converters/formatters in `ui/core/utils/`. Workout-plan scheduling helpers live in
`data/repositories/workout_plans/utils/`. Host tests retain their existing `test/src/cubits/`,
`models/`, `services/`, `utilities/`, `views/`, and `widgets/` organization.

### Local data model

`DatabaseHelper` in `lib/src/data/services/sqlite` creates the SQLite schema and enables
foreign-key enforcement. The frozen version 1 database registers **49 tables** (`migrations` created before
transactional schema setup, plus 48 tables in the create schema; **44** exported user/app tables), including strength
and cardio exercise subtype tables (`strength_exercises`, `cardio_exercises`), standalone `cardio_exercise_records`, `workout_set_exercise_targets`, cardio workout/record
and goal tables (`workout_cardio_sets`, `workout_cardio_set_exercises`, `workout_cardio_set_records`,
`workout_cardio_set_exercise_records`, `cardio_goals`), a local-only `editor_drafts` recovery table
(storing unfinished workout/plan drafts and local plan-editor mode preferences, excluded from data exports), and three backup foundation tables:

- `backup_configs`: provider, schedule, enabled flag, encryption preference, `wifi_only`, `destination_uri`, `destination_label`, and last error metadata (`last_error`, `last_error_code`, `last_error_at`);
- `backup_passkeys`: Argon2id PHC passkey verification hashes (`sodium` `SodiumSumo`) and optional last-used timestamps (never plaintext passwords or derived encryption keys);
- `backups`: provider/path, start/finish timestamps, encryption flag, schema version, and optional
  configuration/passkey references. Both references use `ON DELETE SET NULL` to retain history.

`BackupRepository` and `BackupCubit` wire Profile's `DataExport` actions and Onboarding's
`"Import data"` flow: `"Export data"` opens `ExportDataModal` to export all 42 user/app domain
tables plus `latest_migration_data` in one transaction to `.emftbackup` (GZIP level 3 + Argon2id
64 MiB / ops 3 + XChaCha20-Poly1305 IETF AEAD with 46-byte AAD in a worker isolate), `.umftbackup`
(GZIP level 3), or plain `.json`, while `"Database snapshot"` creates a standalone SQLite `.db`
copy via `VACUUM INTO` (with a WAL checkpoint fallback). Exports stage files under
`<appDocs>/exports/` (excluded from Android and iOS OS backups) and present the native save/share
dialog. Manual encrypted exports never persist passkeys; scheduled encrypted backups store the
passkey strictly on-device in hardware-backed `SecureStorageService` (excluded from OS backup/sync)
for background jobs. `BackupSettingsConfig` supports scheduled Daily/Weekly/Monthly backups to
Google Drive (Android), iCloud Drive (iOS), or a Local Folder (both platforms), with final Google
Drive OAuth client (`applicationId`/SHA-1), iCloud container signing, and physical-device checks
still pending before release. Restoring a backup resets scheduled backup settings and clears local
backup history/passkeys. SQLite `.db` snapshots are also validated read-only and restored atomically via `BackupDbSnapshotReader` (see [docs/BACKUP_FORMAT.md](docs/BACKUP_FORMAT.md)). Existing pre-release development databases created before
schema additions require explicit reset/recreation; there is no version upgrade migration or
automatic reset.

Weights use integer grams and timestamps use integer UTC Unix seconds. Nutrition diary dates are
local `YYYYMMDD` integers. Workout and plan records retain their originating template versions;
logged nutrition retains immutable snapshots.

The diagram below intentionally shows domain relationships across the 45 domain/backup create-schema tables
rather than every column (`migrations` and `editor_drafts` are standalone utility tables without foreign keys); the model files under
`lib/src/data/models/sqlite` are the authoritative schema definition. The strength-goal exercise
link is a domain association without a declared SQLite foreign key. `BackupProvider.oneDrive`
and `BackupProvider.myFitnessTale` remain reserved enum values with no active provider integration.

<details>
<summary>Show the entity-relationship diagram</summary>

```mermaid
erDiagram
    backup_configs |o--o{ backups: configures
    backup_passkeys |o--o{ backups: encrypts
    profiles ||--o| systems: has
    profiles ||--o| reminders_configs: has
    weight_goals |o--o{ weight_records: groups
    exercises ||--o| strength_exercises: details
    exercises ||--o| cardio_exercises: details
    exercises ||--o{ exercise_equipment: uses
    equipment ||--o{ exercise_equipment: supports
    exercises ||--o{ exercise_records: records
    exercises ||--o{ cardio_exercise_records: records
    exercises ||--o{ strength_goals: targets
    exercises ||--o{ cardio_goals: targets
    workouts ||--o{ workout_sets: contains
    workout_sets ||--o{ workout_set_exercises: contains
    exercises ||--o{ workout_set_exercises: assigns
    workout_set_exercises ||--o{ workout_set_exercise_options: offers
    exercises ||--o{ workout_set_exercise_options: references
    workout_set_exercises ||--o{ workout_set_exercise_targets: targets
    exercises ||--o{ workout_set_exercise_targets: targets
    workouts ||--o{ workout_cardio_sets: contains
    workout_cardio_sets ||--o{ workout_cardio_set_exercises: contains
    exercises ||--o{ workout_cardio_set_exercises: assigns
    workouts ||--o{ workout_records: produces
    workout_records ||--o{ workout_set_records: contains
    workout_sets ||--o{ workout_set_records: instantiates
    workout_set_records ||--o{ workout_set_exercise_records: contains
    workout_set_exercises ||--o{ workout_set_exercise_records: instantiates
    exercises ||--o{ workout_set_exercise_records: logs
    workout_records ||--o{ workout_cardio_set_records: contains
    workout_cardio_sets ||--o{ workout_cardio_set_records: instantiates
    workout_cardio_set_records ||--o{ workout_cardio_set_exercise_records: contains
    workout_cardio_set_exercises ||--o{ workout_cardio_set_exercise_records: instantiates
    exercises ||--o{ workout_cardio_set_exercise_records: logs
    workout_plans ||--o{ workout_plan_weeks: contains
    workout_plan_weeks ||--o{ workout_plan_days: contains
    workout_plan_days ||--o{ workout_plan_workouts: schedules
    workouts ||--o{ workout_plan_workouts: references
    workout_plans ||--o{ workout_plan_records: produces
    workout_plan_records ||--o{ workout_plan_week_records: contains
    workout_plan_weeks ||--o{ workout_plan_week_records: instantiates
    workout_plan_week_records ||--o{ workout_plan_day_records: contains
    workout_plan_days ||--o{ workout_plan_day_records: instantiates
    workout_plan_day_records ||--o{ workout_plan_workout_records: contains
    workout_plan_workouts ||--o{ workout_plan_workout_records: instantiates
    workout_records ||--o{ workout_plan_workout_records: completes
    foods ||--o{ food_portions: offers
    recipes ||--o{ recipe_items: contains
    foods ||--o{ recipe_items: supplies
    food_portions ||--o{ recipe_items: measures
    week_macro_goals ||--|{ day_macro_goals: contains
    daily_nutrition_logs ||--o{ meal_logs: contains
    meal_logs ||--|{ meal_log_items: snapshots
    foods |o--o{ meal_log_items: sources
    food_portions |o--o{ meal_log_items: measures
```

</details>

## Documentation map

- [README.md](README.md): product overview, setup, and architecture orientation;
- [DESIGN_SYSTEM.md](DESIGN_SYSTEM.md): UI tokens, 3-layer architecture, component catalog, and contributor/agent UI rules;
- [PROJECT_STATE.md](PROJECT_STATE.md): code-grounded capabilities, invariants, test evidence, and limitations;
- [project.md](project.md): priorities, sequencing, and release criteria;
- [docs/BACKUP_FORMAT.md](docs/BACKUP_FORMAT.md): backup formats (`.emftbackup`, `.umftbackup`, `.json`, `.db`) and compatibility policy;
- [PRIVACY.md](PRIVACY.md): local-first privacy and zero-telemetry data-retention statement;
- [RELEASE.md](RELEASE.md): signing, OAuth/iCloud, store checklist, and physical-device smoke matrix.

When behavior changes, update the project state. When priorities or scope change, update the delivery plan. Keep this
README focused on helping a new contributor understand and run the project.

## License

My Fitness Tale is licensed under the [GNU General Public License v3.0](LICENSE).
