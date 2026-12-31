# Changelog

All notable changes to My Fitness Tale will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.1.0] - Unreleased

First public beta release (`0.1.0+1`, `com.kiwiscript.myfitnesstale`).

### Added
- Local-first SQLite fitness tracker (49 frozen v1 tables; 44 exported user/app tables) requiring no account or backend.
- Guided onboarding with selectable, additive starter data packs (`fitness_library`, `workouts_and_plans`, `foods`, `recipes`) and session-random motivational quotes on Home.
- Equipment and strength/cardio exercise libraries with photo/video support, live debounced search with off-main-thread decoding, and 50 custom blueprint SVG visuals.
- Strength and cardio exercise records, automatic goal completion, and switchable progress charts (estimated 1RM / Quantity, Duration, Rate).
- Basic, advanced, and cardio workouts with per-exercise target weights, live tracking, pause/resume, history, and Training Analytics (4W/8W/12W tonnage, sets, cardio duration, weekly muscle heatmap).
- Multi-week workout plans (fixed and moving cycles, optional days/workouts), Home 7-day cadence grid, and plan history.
- Weight tracking with EWMA trendline, weekly rate of change, charts, and weight goals.
- Food and recipe libraries, flat and calorie-cycling macro goals, daily nutrition diary, water intake, and day/week/month summaries.
- Recurring local notification reminders for workouts, macro tracking, and weight check-ins (Android and iOS).
- Local backup and atomic restore across `.emftbackup` (Argon2id + XChaCha20-Poly1305), `.umftbackup` (GZIP), `.json`, and `.db` (SQLite snapshot), plus optional scheduled backups to Google Drive, iCloud Drive, or a local folder.
- In-app About section in Settings with app version, GPLv3 notice, offline Privacy summary modal, and Open-Source Licenses page.
- Local-only sanitized crash logs (`Profile → Settings → Diagnostics`) and structured, debug-gated `DatabaseHelper`, migration up/down, and service observability logging.

### Fixed
- Show a dismiss close icon by default across `AppSnackBar` helpers and `SnackBarThemeData` while preserving drag-down dismissal and explicit opt-out.
- Added mandatory Muscle Group callout and searchable multi-select `EquipmentSearchModal` (with empty-state inline creation) in `ExerciseForm`, guarded bottom sheets with Standard-to-multi-exercise page promotion in `AdvancedEditor`, and a unified `NestedScrollView` layout in `LogNutritionScreen` preventing Android Quick Add IME focus loss.

### Security & Privacy
- Added iOS Privacy Manifest (`ios/Runner/PrivacyInfo.xcprivacy`) declaring Required Reason APIs (`UserDefaults` and file timestamps) and zero tracking/collection.
- Enabled explicit Android R8 minification and resource shrinking with `android/app/proguard-rules.pro` and fail-closed release signing.
- Excluded staged exports, imports, crash logs, and secure storage from OS backups on Android and iOS.
