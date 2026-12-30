# Agent Guidance

My Fitness Tale is a local-first Flutter app for Android and iOS. SQLite on the device is the source of truth;
implemented core flows must work without an account or backend. Keep future network features optional and preserve local
data ownership.

## Architectural Layers and Division of Responsibilities

Follow a strict MVVM flow aligned with the Flutter app architecture guide:
`SQLite Model -> DAO -> Repository -> Cubit/ViewModel -> Screen/Widget`.

- **Model (`lib/src/data/models/sqlite`)**:
    - Defines SQLite table schemas (`tableCreate`, `Columns` enum).
    - Maps database rows to Dart objects (`toMap()`, `fromMap()`).
    - Pure data container implementing `Model` and `Equatable`. Contains no business logic. All classes are final and
      immutable.
    - Uses `Nullable<T?>` wrappers (`lib/src/utils/nullable.dart`) in `copyWith` to differentiate between omitting an
      argument and deliberately setting a field to `null`.
    - Seed data lives in `assets/seeds/` with typed parsers in `lib/src/data/models/seeds/`.
- **DAO (`Dao` / `JoinDao` in `lib/src/data/services/sqlite/`)**:
    - Generic table-level persistence layer communicating with SQLite via `DatabaseHelper`.
    - Handles single-table CRUD queries (`insert`, `update`, `delete`, `selectOne`, `selectMany`,
      `count`).
    - Accepts an optional `Transaction? trx` for atomic execution.
- **Repository (`lib/src/data/repositories/<feature>/`)**:
    - Encapsulates business logic, domain rules, and multi-table coordination.
    - Interacts with one or more `Dao` / `JoinDao` instances and manages transactions for multi-step mutations.
    - Transforms raw database models into domain DTOs under feature `dtos/` (shared media DTOs in
      `repositories/core/dtos/`).
        - DTOs are immutable, stripping metadata and implementing `Equatable` for value equality in the Bloc. Hence,
          classes are final
    - Feature inputs live beside the repository under `inputs/`.
    - Returns functional `Result<T, ServiceError<E>>` objects (`lib/src/utils/result.dart`) instead of
      throwing unhandled exceptions or leaking database details.
    - Preference for CRUD where the UPDATE uses the same input as CREATE making a "PUT" system.
- **Cubit / ViewModel (`lib/src/ui/<feature>/view_models/`)**:
    - Feature and application state management (`flutter_bloc`), colocated with each feature under `view_models/`.
    - Shared state helpers (e.g. `ErrorState`) live in `lib/src/ui/core/view_models/states/`.
    - Invokes repositories, unpackages `Result` objects, and emits immutable states under `view_models/states/`.
    - Uses `Nullable<T?>` wrappers (`lib/src/utils/nullable.dart`) in state `copyWith` to differentiate between
      omitting an argument and deliberately setting a field to `null`.
    - Never interacts directly with `sqflite` or raw database models.
    - Has a pagination state inside each type of entity state.
- **Screen & Widget (`lib/src/ui/<feature>/`)**:
    - UI follows a 3-layer split (see [DESIGN_SYSTEM.md](DESIGN_SYSTEM.md) and [UX_GUIDELINES.md](UX_GUIDELINES.md) — **mandatory reading before creating or editing UI**):
        - **Design System (`lib/src/ui/core/design_system/`)**: 100% domain-agnostic tokens (`context.appColors`, `context.appSizes`, `context.appBarTokens`, `context.appTheme`) and `App*` UI primitives exported via `lib/src/ui/core/design_system/design_system.dart`.
        - **Common Domain UI (`lib/src/ui/common/`)**: Shared fitness-domain widgets and multi-feature shells (`MusclesCarousel`, domain badges, `LatestRecordCard`, `ActiveGoalCard`, `RecordHistorySection`, `EntitySearchModal`, media viewers) exported via `lib/src/ui/common/common.dart`.
        - **Feature UI (`lib/src/ui/<feature>/`)**: `screens/` (`*_screen.dart` / `*Screen`), `widgets/`, and `view_models/`.
    - Consumes Cubit states via `BlocBuilder` / `BlocConsumer` / `context.watch`.
    - Dispatches user intents to Cubit methods.
    - Never calls repositories or DAOs directly.
    - One public widget class per file (filename matches the class). Allowed in the same file: its State class, and
      small private (_) helpers that are only used there. Do not put multiple public or reusable widgets in one file —
      extract those.
    - Always build feature screens and widgets on `core/design_system/` and `common/` primitives rather than raw Material widgets (`Card`, `ElevatedButton`, `OutlinedButton`, `TextButton`, `IconButton`, `FloatingActionButton`, `TextFormField`, `DropdownButton*`, `SwitchListTile`, `CheckboxListTile`, `Dialog`, `AlertDialog`, `showDialog`, `showModalBottomSheet`, `SnackBar`, `SegmentedButton`, `LinearProgressIndicator`, `Chip`, `FilterChip`, or bare `CircularProgressIndicator`). Use `// design-system-allow: <reason>` only for genuinely custom widgets; `test/src/architecture/design_system_guard_test.dart` enforces these boundaries automatically in `flutter test`.
    - Resolve responsive spacing/typography/icon scales and semantic colors inside `build()` via `context.appSizes` and `context.appColors` (plus `Theme.of(context)` / `context.appTheme`). Do not prop-drill `sizes` or pass `ThemeData` as a constructor parameter, and do not hardcode padding, spacing, icon sizes, or font sizes.
- **Application Root & Wiring (`lib/my_app.dart`)**:
    - Registers app-scoped Cubits using `MultiBlocProvider` and wires the router.

## Navigation and UI Constraints

- **Routing**: `GoRouter` configured in `lib/src/routing/app_router.dart`. Register static routes before dynamic
  parameterized routes (e.g. `/exercises/progress` before `/exercises/:id/records`).
- **Orientation**: Portrait mode is enforced at runtime.
- **Responsiveness**: Ensure screens handle narrow widths and 200% text scaling without layout or pixel overflow errors.
- **Corners**: Keep surface UI square. Prefer theme shapes (`BeveledRectangleBorder`, `BorderRadius.zero`). Do not add
  rounded corners on cards, badges, chips, buttons, dialogs, or similar surfaces. Omit `borderRadius` or set
  `BorderRadius.zero`; do not use `BorderRadius.circular(...)` for those widgets.
- **Loading States**: Use `AppSkeleton` (`Skeletonizer`) wrapping the target screen or content layout (or `AppSkeleton.listPlaceholder()` / `detailPlaceholder()`) instead of bare centered `CircularProgressIndicator` placeholders.

## Data and Persistence Conventions

- **Weights**: Always stored as **integer grams** (`int`) in SQLite. Conversion between metric and imperial is strictly
  for UI display.
- **Timestamps**: Always stored as **integer Unix seconds** (`int`, UTC) via `DateUtilities.getNowUtcUnix()`.
- **Foreign Keys**: Enforced in SQLite (`PRAGMA foreign_keys = ON`). Ensure constraints and cascaded deletions are
  valid.
- **Transactions & Atomicity**: Operations spanning multiple tables or domain changes must run in a SQLite transaction.
  Onboarding is a single transaction that writes setup completion last; preserve its rollback and idempotent retry
  behavior.
- **Versioning**: Workouts and workout plans are versioned; historical records reference the originating template
  version.
- **Database Policy**: Schema version 1 is frozen at **49 tables** (`migrations` + 48 create-schema tables; 44 exported user/app tables, including `cardio_exercise_records`). App version is `0.1.0+1` with bundle/application ID `com.kiwiscript.myfitnesstale`. Future schema increments after the first external beta require ordered migrations and upgrade validation (see `PROJECT_STATE.md` and `docs/BACKUP_FORMAT.md`).
- **Diagnostics**: Uncaught Dart/Flutter errors are written locally to sanitized rotating files under OS-backup-excluded `<appDocs>/crash_logs/` via `LocalCrashLogService` (zero third-party telemetry/crash SDKs).

## Guardrails on Incomplete Features

- **Reminders**: Recurring daily/weekly OS notifications (workouts, macro tracking, weight records) are delivered on Android and iOS via `LocalNotificationsService` (`flutter_local_notifications` + `timezone` + `flutter_timezone`), reconciled on startup and after backup restores. Always request permission before enabling a reminder switch and roll back SQLite if OS scheduling fails.
- **Meals & Macros**: Food, recipe, macro-goal, and daily nutrition tracking flows are
  implemented for offline use. Keep cloud and AI capabilities deferred to Phase 2/3, and describe any remaining roadmap
  work as incomplete.
- **Cloud, Sync & Paid Plans**: All offline features (including advanced workouts and unlimited workout plans) are
  completely
  free and unlocked. Cloud sync and server-backed paid plans are strictly deferred to Phase 2/3. Core flows must remain
  fully offline.
- Do not present roadmap items as working features.

## Coding Practice

- Follow the [Flutter Style Guide](https://dart.dev/guides/language/effective-dart/style).
- Use sound null safety; avoid `!` unless the invariant is clear.
- Repository functions, even intermediate, return `Result<T, ServiceError<E>>`, never throw exceptions. Catch failures
  at
  the repository boundary and map them to appropriate errors; do not let exceptions escape. Always prefer the Columns
  mixin in `lib/src/data/models/sqlite` to write SQL; only use raw SQL when necessary.
- Keep Cubit type names (`*Cubit`) even though they live under `view_models/`; do not invent hybrid names such as
  `CubitViewModel`.
- Keep screens focused on composition and Cubit wiring. Reuse `core/design_system/` and `common/` widgets first, and extract cohesive feature-only UI components into `lib/src/ui/<feature>/widgets/`.
- Reuse existing helpers, components, widgets, repositories, and patterns consistently with surrounding code. Otherwise,
  write the simplest implementation that meets the requirements; avoid speculative abstractions.

## Commit Messages

Use [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/):

```text
<type>[optional scope]: <description>

[optional body]

[optional footer(s)]
```

Common types: `feat`, `fix`, `build`, `chore`, `ci`, `docs`, `refactor`, `perf`, `test`.

Examples:

```text
feat(exercise_record): add cardio CRUD support
fix(workouts): guard duplicate cardio submissions
docs: clarify offline backup limitations
```

When AI agents contribute, prefer adding a `Co-authored-by` line, but the commit owner should always be a human.

```text
<type>[optional scope]: <description>

Co-authored-by: <Agent Name> <<Agent Email>>
```

Example if you are Cursor:

```text
refactor(ui): resolve ThemeData from context instead of widget params

Co-authored-by: Cursor <cursoragent@cursor.com>
```

## Pull Request Descriptions

Use [`.github/pull_request_template.md`](.github/pull_request_template.md). Open a PR with the minimum amount of text
possible while keeping the full context (current behavior, new behavior, issue link when relevant).

Only mark the checklist and PR type boxes that apply. Leave the rest unchecked; do not delete them.

Uncomment the agent signature at the bottom of the template and replace `<provider>` and `<provider-url>` (e.g. Cursor,
https://cursor.com).

## Testing and Verification Baseline

Run these standard checks before concluding any coding task:

```sh
flutter pub get
dart format --output=none --set-exit-if-changed lib test integration_test
dart analyze
flutter test
git diff --check
```

- **Test Database Isolation**: The integration test harness uses `integration_test.db`. Never modify setup or teardown
  to delete or touch production `app.db`.
- Run device journeys with `flutter test integration_test -d <device-id>`.

## Project References and Documentation

- `DESIGN_SYSTEM.md` — Design system tokens, 3-layer UI rules, component catalog, and "Need X → Use Y" matrix for humans and AI agents.
- `UX_GUIDELINES.md` — Mobile UX best practices, live search & debouncing standards, loading/stale/empty/error states, and agent pre-ship checklist.
- `README.md` — Product overview, architecture orientation, setup, and directory layout (see
  [How the app is organized](./README.md#how-the-app-is-organized)).
- `PROJECT_STATE.md` — Code-grounded capabilities, invariants, known gaps, and test evidence. Update this file whenever
  behavior, schema, or limitations change.
- `project.md` — Roadmap, delivery priorities, and release criteria.
