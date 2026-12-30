# My Fitness Tale

My Fitness Tale is a private, local-first fitness tracker for Android and iOS. Your workouts, progress, weight, and nutrition live in an on-device SQLite database—no account, no backend, and zero telemetry. All core offline features are free and unlocked.

> **Status:** `0.1.0+1` public beta (`com.kiwiscript.myfitnesstale`). Final signing keys, store provisioning, and physical-device checks are tracked in [RELEASE.md](RELEASE.md).

## App features

- **Onboarding & Home:** Guided setup with selectable starter data packs (manageable later in Settings), Home 7-day plan cadence grid, and session-random motivational quotes.
- **Profile & Reminders:** Light/dark/system themes, metric/imperial units, and recurring local notification reminders (Android & iOS).
- **Equipment & Exercises:** Strength and cardio libraries with photos/videos, live debounced search, favorites, and custom blueprint SVG fallbacks.
- **Progress & Goals:** Strength and cardio exercise records, automatic goal completion, and switchable progress charts (estimated 1RM / Quantity, Duration, Rate).
- **Workouts & Analytics:** Basic, advanced, and cardio workouts with per-exercise target weights, live tracking, pause/resume, history, and Training Analytics (4W/8W/12W tonnage, sets, cardio duration, muscle heatmap).
- **Workout Plans:** Multi-week strength and cardio plans with fixed or moving cycles, optional days/workouts, active-plan progress, and plan history.
- **Weight Tracking:** Weight records, EWMA trendline, weekly rate of change, charts, and weight goals.
- **Foods, Recipes & Macros:** Food and recipe libraries, flat and calorie-cycling macro goals, daily nutrition diary, water intake, and day/week/month summaries.
- **Backups & Privacy:** Local export and atomic restore in `.emftbackup` (encrypted), `.umftbackup` (compressed), `.json`, and `.db` (SQLite snapshot) formats; optional scheduled backups to Google Drive, iCloud Drive, or a local folder; sanitized local crash-log export/clear; and in-app Privacy & Open-Source Licenses.

## Project direction

1. **Phase 1 — Core Offline Mobile App (Free · Completed):** Equipment, strength and cardio exercises, workouts, multi-week plans, weight tracking, foods, recipes, macro goals, daily nutrition, recurring local reminders, and starter data packs.
2. **Phase 2 — Data Ownership, Analytics & Beta Hardening (Free · Current `0.1.0+1` Beta):** Four-format backup and atomic restore, optional scheduled backups (Google Drive, iCloud Drive, Local Folder), Training Analytics, live debounced search, local sanitized crash logs, and release/store readiness.
3. **Phase 3 — Ecosystem & Optional Cloud Services (Free + Optional Paid · Planned):**
   - **Free:** Apple Watch and Wear OS workout companion apps.
   - **Optional Paid Subscription (app):** Local-first AI personal trainer.
   - **Optional Paid Subscription (server-backed):** Account/identity service ([DevLogs IDP](https://github.com/tugascript/devlogs)), managed end-to-end encrypted cross-device cloud sync, and managed AI model updates. All core offline tracking features remain free.

Gamification and social networking are outside the first release. See [project.md](project.md) for the ordered roadmap.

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

### Development

Run the standard checks before opening a PR:

```sh
flutter pub get
dart format --output=none --set-exit-if-changed lib test integration_test
dart analyze
flutter test
git diff --check
```

Run device journeys on an emulator, simulator, or physical device:

```sh
flutter devices
flutter test integration_test -d <device-id>
```

For native SQLite migration verification, see [integration_test/DATABASE_MIGRATIONS.md](integration_test/DATABASE_MIGRATIONS.md).

### App organization

The app follows a strict MVVM pipeline:

```text
SQLite Model -> DAO -> Repository -> Cubit/ViewModel -> Screen/Widget
```

```text
.
├── android/                  # Android host project
├── assets/                   # Fonts, icons, blueprint SVGs, JSON seed packs
├── docs/                     # Backup format specification
├── integration_test/         # Android/iOS journey tests
├── ios/                      # iOS host project
├── lib/
│   ├── main.dart             # Application entry point
│   ├── my_app.dart           # Root app, providers, and router
│   └── src/
│       ├── data/
│       │   ├── models/       # sqlite/ tables and seeds/ parsers
│       │   ├── repositories/ # Feature repositories, DTOs, and inputs
│       │   ├── services/     # sqlite/, backup/, diagnostics/, notifications/, network/, permissions/, secure_storage/, storage/
│       │   └── utils/        # Enums, dates, SQL filters, helpers
│       ├── routing/          # GoRouter configuration
│       ├── ui/
│       │   ├── core/         # design_system/ (tokens & App* primitives), themes, utils, shared view_models
│       │   ├── common/       # Shared fitness-domain widgets & visuals
│       │   └── <feature>/    # screens/, view_models/, widgets/
│       └── utils/            # Result, Nullable, Debouncer, errors, log formatting
├── test/                     # Unit, widget, and architecture guard tests
└── tool/                     # Asset & native migration scripts
```

Detailed layering conventions, design-system rules, and coding standards live in [AGENTS.md](AGENTS.md) and [DESIGN_SYSTEM.md](DESIGN_SYSTEM.md).

### Local data model

The frozen version 1 SQLite schema registers **49 tables** (`migrations` plus 48 create-schema tables; **44** exported user/app tables). Weights are stored as integer grams, timestamps as UTC Unix seconds, and nutrition diary dates as local `YYYYMMDD` integers. `migrations`, `editor_drafts`, and `seed_packs` are standalone utility tables without foreign keys.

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

### Documentation

- [PROJECT_STATE.md](PROJECT_STATE.md) — current capabilities, invariants, test evidence, and known gaps
- [project.md](project.md) — ordered roadmap and delivery criteria
- [AGENTS.md](AGENTS.md) — architecture, coding standards, and AI/contributor rules
- [DESIGN_SYSTEM.md](DESIGN_SYSTEM.md) — visual tokens, 3-layer UI rules, and component catalog
- [UX_GUIDELINES.md](UX_GUIDELINES.md) — mobile UX, live search, and loading/error state standards
- [docs/BACKUP_FORMAT.md](docs/BACKUP_FORMAT.md) — backup formats and compatibility policy
- [PRIVACY.md](PRIVACY.md) — local-first privacy and data-retention policy
- [RELEASE.md](RELEASE.md) — signing, store compliance, and physical-device release checklist
- [SECURITY.md](SECURITY.md) — vulnerability reporting policy
- [CHANGELOG.md](CHANGELOG.md) — release notes
- [CONTRIBUTING.md](CONTRIBUTING.md) — contribution guidelines
- [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md) — bundled asset and library notices
- [APPLE_APP_STORE_EXCEPTION.md](APPLE_APP_STORE_EXCEPTION.md) — GPLv3 Section 7 additional permission for App Store distribution
- [PERF.md](PERF.md) — performance notes

### License

My Fitness Tale is licensed under the [GNU General Public License v3.0](LICENSE) with the App Store distribution additional permission in [APPLE_APP_STORE_EXCEPTION.md](APPLE_APP_STORE_EXCEPTION.md).
