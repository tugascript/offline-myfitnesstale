# Backup Format & Compatibility Policy

My Fitness Tale supports **four** local backup and snapshot formats, all handled end-to-end by `BackupRepository` and `BackupCubit` with strict pre-write validation and atomic SQLite transactions.

## Supported Formats

| Extension | Encryption | Compression | Export | Import / Restore | Max File Size |
|---|---|---|---|---|---|
| `.emftbackup` | XChaCha20-Poly1305 IETF AEAD (Argon2id 64 MiB, 3 ops) | GZIP level 3 | Yes | Yes | 50 MiB compressed (100 MiB decoded) |
| `.umftbackup` | None | GZIP level 3 | Yes | Yes | 50 MiB compressed (100 MiB decoded) |
| `.json` | None | None (UTF-8 JSON) | Yes | Yes | 50 MiB |
| `.db` | None (SQLite snapshot via `VACUUM INTO`) | None | Yes | Yes | 100 MiB |

### Binary Container (`.emftbackup` and `.umftbackup`)

- Magic header: `MFTB` (4 bytes)
- Format version: `1` (1 byte)
- Flags: `0x03` (encrypted + compressed for `.emftbackup`), `0x02` (compressed only for `.umftbackup`)
- For `.emftbackup`:
  - Random 16-byte salt (Argon2id, 64 MiB memory, 3 ops, 32-byte derived key via `sodium` `SodiumSumo`)
  - Random 24-byte nonce
  - Full 46-byte header authenticated as AAD
  - `SecureKey.dispose()` called after encoding/decoding in a worker isolate
- Manual encrypted exports **never** persist passkeys. Scheduled encrypted backups store the passkey strictly on-device in hardware-backed `SecureStorageService` (excluded from OS cloud backups/transfers).

### JSON Payload Schema (`.emftbackup`, `.umftbackup`, `.json`)

Top-level object:
- `latest_migration_data`: `{ id, version, name }` for the latest applied `up` migration.
- `tables_data`: all **44** user/app domain tables (including `cardio_exercise_records` and `seed_packs`). Utility and local-only tables (`migrations`, `editor_drafts`, `backup_configs`, `backup_passkeys`, `backups`) are intentionally excluded.

### SQLite Snapshot (`.db`)

- **Export:** Created via `VACUUM INTO` (with a `PRAGMA wal_checkpoint(TRUNCATE)` copy fallback that enforces `PRAGMA journal_mode = DELETE` on the copy) with `backup_passkeys` scrubbed and `PRAGMA secure_delete = ON`.
- **Import (`BackupDbSnapshotReader`):** Never replaces `app.db` directly. Staged `.db` files are verified **read-only** (`singleInstance: false`) before touching the live database:
  1. Size between 100 bytes and 100 MiB, valid `SQLite format 3\0` header, and non-WAL journal header (bytes 18–19 != `2`).
  2. `PRAGMA integrity_check == 'ok'`.
  3. Empty `SELECT 1 FROM pragma_foreign_key_check LIMIT 1` (fail-fast at first violation, with `PRAGMA foreign_key_check` fallback on older SQLite builds).
  4. `PRAGMA user_version` matches the app's migration version (`1`).
  5. All 44 domain tables, their required columns (`PRAGMA table_info`), and `migrations` exist.
  6. Latest applied `up` migration (`ORDER BY version DESC, id DESC`) matches the app's schema version.
  7. All 44 tables are read in a single batched explicit-column query and validated **directly** via `BackupJsonCodec.decodeRawSnapshotInIsolate` (no JSON round-trip) enforcing strict `0`/`1` booleans, finite numerics, temporal bounds, and domain ranges, then restored atomically via `_restoreDecodedImport(...)`.

## Compatibility & Restore Invariants

- **Strict schema-version match:** In v1, imports require `migrationVersion == 1`. Malformed, truncated, WAL-mode, tampered, or incompatible files are rejected **before** opening any write transaction on `app.db`. Cross-table exercise-subtype and target-reference integrity checks run inside the atomic restore transaction and roll back completely on any violation.
- **Pre-cardio v1 `.db` snapshot boundary:** Pre-release development `.db` snapshots exported before `cardio_exercise_records` existed fail the strict 44-table check despite sharing schema version `1` (whereas `.json`, `.umftbackup`, and `.emftbackup` treat missing tables as empty). Prior app versions did not expose `.db` import.
- **Atomic restore:** All 44 tables are cleared and reinserted inside a single SQLite transaction in FK-safe order, followed by `PRAGMA foreign_key_check` and exercise-subtype/reference integrity checks (`BackupSnapshotStore`). Any error rolls back the entire transaction.
- **Post-restore safety:** Restoring any backup clears `backup_configs`, `backups`, and `backup_passkeys`, deletes any stored scheduled passkey, disables scheduled backups, and reconciles local reminder schedules.
- **Entity photos (`PictureData`):** Backup exports include `PictureData` JSON metadata (`storage`, `uri`) across the 5 picture-bearing domain tables (`equipment`, `exercises`, `exercise_records`, `workouts`, `workout_plans`). Local image binaries under `<appDocs>/pictures/` are **not** bundled inside `.emftbackup`, `.umftbackup`, `.json`, or `.db` backup archives. After restoring to a new device or fresh install, rows referencing missing local files remain valid and render `AppPicture`'s graceful fallback without crashing.
- **Post-beta migration guarantee:** Schema v1 is frozen at **49 tables** (`migrations` + 48 create-schema tables). Starting with the first external beta, any future schema increment will include ordered migrations, upgrade fixtures, and backward-compatible import tests.
