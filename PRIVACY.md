# Privacy & Data Retention Policy

- **Last updated:** 23 December 2026
- **App identifier:** `com.kiwiscript.myfitnesstale`

My Fitness Tale is a **local-first, zero-telemetry** fitness tracker. Your fitness data belongs solely to you and stays on your device unless you explicitly export it or enable an optional backup destination.

## What Data Is Stored

All user data is stored locally in an on-device SQLite database (`app.db`):

- Profile settings (name, birthdate, height, gender, units, theme, reminder schedules);
- Equipment, strength & cardio exercises, goals, and logged records;
- Workouts, workout plans, execution history, and training analytics derived locally from your records;
- Body weight records and goals;
- Foods, recipes, macro goals, daily nutrition diary entries, and water intake;
- Local backup configuration and Argon2id passkey verification hashes (plaintext passkeys are never written to SQLite).

## What We Do NOT Collect

- **No account required.**
- **No analytics SDKs.**
- **No advertising trackers.**
- **No third-party crash-reporting SDKs.**
- **No cloud servers operated by My Fitness Tale** (phase 1/2 mobile app).

## Optional Network & Backup Features

- **Scheduled backups (optional, user-controlled):** You may choose to back up directly to your own **Google Drive** (Android), **iCloud Drive** (iOS), or a **Local Folder**. Backup files created with encryption use XChaCha20-Poly1305 AEAD and Argon2id key derivation before leaving the device.
- **YouTube exercise videos:** Playing an embedded video on an exercise detail screen streams content directly from YouTube via `youtube_player_flutter`.
- **OS backup exclusions:** Staged exports (`app_flutter/exports` on Android, `Documents/exports` on iOS), imports (`app_flutter/imports` / `Documents/imports`), local crash logs (`app_flutter/crash_logs` / `Documents/crash_logs`), and hardware-backed secure storage preferences are excluded from Android Auto Backup / device transfer and marked `NSURLIsExcludedFromBackupKey` on iOS.

## Crash Diagnostics

Uncaught Dart/Flutter errors (including background scheduled-backup errors) are captured **locally only** under `<appDocs>/crash_logs/`:

- Files are sanitized to strip absolute device paths, `content://` URIs, auth headers/tokens/passwords, email addresses, long SQL literals, and long double-quoted strings.
- Bounded to **10 rotating files** (max 256 KiB UTF-8 each).
- Never uploaded automatically. You can **Export logs** or **Clear logs** anytime under **Profile → Settings → Diagnostics**.

## Data Deletion & Portability

- Export a full copy of your data anytime in `.emftbackup`, `.umftbackup`, `.json`, or `.db` format from **Profile → Settings → Data Export**.
- Uninstalling the app or clearing app storage permanently deletes the local SQLite database and local crash logs.
