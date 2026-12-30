# Security Policy

## Supported Versions

| Version | Supported |
| ------- | --------- |
| `0.1.x` (Beta) | Yes |

## Reporting a Vulnerability

Please **do not** open a public GitHub issue for security vulnerabilities.

- **Primary (active now):** Open a private report via [GitHub Security Advisories](https://github.com/tugascript/offline-myfitnesstale/security/advisories/new).
- **Email (pending domain setup):** `security@myfitnesstale.com` — once the website and domain email are live, this mailbox will also accept encrypted/private reports. Please use GitHub Security Advisories in the meantime.

Include a clear description, reproduction steps, affected platform/OS and app version (`0.1.0+1`), and any proof-of-concept details.

## Scope

Security-sensitive areas in the offline mobile app include:

- Encrypted backup cryptography (`BackupCrypto`: Argon2id + XChaCha20-Poly1305 IETF AEAD) and `.emftbackup` format validation.
- On-device SQLite data integrity, backup restore validation, and `SecureStorageService` key handling.
- Android/iOS OS backup exclusions for staged exports, imports, and crash logs.
- Crash-log sanitization in `LocalCrashLogService` (ensuring secrets, tokens, URIs, and paths are redacted).
