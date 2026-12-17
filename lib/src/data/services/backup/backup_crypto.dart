// Copyright (C) 2026 Afonso Barracha
//
// This file is part of My Fitness Tale.
//
// My Fitness Tale is free software: you can redistribute it and/or modify
// it under the terms of the GNU General Public License as published by
// the Free Software Foundation, either version 3 of the License, or
// (at your option) any later version.
//
// My Fitness Tale is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
// GNU General Public License for more details.
//
// You should have received a copy of the GNU General Public License
// along with My Fitness Tale.  If not, see <https://www.gnu.org/licenses/>.

import 'dart:isolate';
import 'dart:typed_data';

import 'package:sodium/sodium_sumo.dart';

import '../../utils/backup_passkey.dart';

/// Immutable cryptographic parameters for a given backup format version.
///
/// Never mutate parameters for an existing version; add a new version instead
/// so historical backups remain decryptable across upgrades.
final class BackupCryptoParams {
  final int formatVersion;
  final int memLimitBytes;
  final int opsLimit;
  final int saltBytes;
  final int nonceBytes;
  final int keyBytes;
  final int authTagBytes;

  const BackupCryptoParams({
    required this.formatVersion,
    required this.memLimitBytes,
    required this.opsLimit,
    required this.saltBytes,
    required this.nonceBytes,
    required this.keyBytes,
    required this.authTagBytes,
  });

  /// Immutable parameters for binary backup format v1:
  /// - Argon2id: 64 MiB memory, 3 operations, 16-byte salt, 32-byte key
  /// - XChaCha20-Poly1305 IETF AEAD: 24-byte nonce, 16-byte authentication tag
  static const BackupCryptoParams v1 = BackupCryptoParams(
    formatVersion: 1,
    memLimitBytes: 64 * 1024 * 1024,
    opsLimit: 3,
    saltBytes: 16,
    nonceBytes: 24,
    keyBytes: 32,
    authTagBytes: 16,
  );

  static BackupCryptoParams? forVersion(int version) => switch (version) {
    1 => v1,
    _ => null,
  };
}

/// Thrown when AEAD authentication or decryption fails (e.g. wrong password or
/// tampered header/ciphertext).
final class BackupDecryptionException implements Exception {
  final String message;

  const BackupDecryptionException(this.message);

  @override
  String toString() => 'BackupDecryptionException: $message';
}

/// Cryptography service for backup passkeys and encrypted backup payloads using
/// `package:sodium` (`SodiumSumo` API).
///
/// Security invariants:
/// - Never persists plaintext passwords or derived encryption keys.
/// - Runs Argon2id and AEAD operations in worker isolates.
/// - Always disposes `SecureKey` instances via `SecureKey.dispose()`.
final class BackupCrypto {
  final BackupCryptoParams params;

  const BackupCrypto({this.params = BackupCryptoParams.v1});

  factory BackupCrypto.create({
    BackupCryptoParams params = BackupCryptoParams.v1,
  }) {
    return BackupCrypto(params: params);
  }

  /// Returns non-null only when custom (e.g. test) parameters were injected,
  /// ensuring production imports always dispatch by the backup header version.
  BackupCryptoParams? get paramsOverride =>
      identical(params, BackupCryptoParams.v1) ? null : params;

  /// Generates a one-way Argon2id PHC verification hash for storing in SQLite
  /// (`backup_passkeys.passkey`). Never stores plaintext or encryption keys.
  Future<String> hashPasskey(String passkey) async {
    if (passkey.isEmpty) {
      throw ArgumentError('Backup passkey cannot be empty.');
    }
    if (isBackupPasskeyTooLong(passkey)) {
      throw ArgumentError(
        'Backup passkeys must be at most $backupPasskeyMaxBytes UTF-8 bytes.',
      );
    }

    final opsLimit = params.opsLimit;
    final memLimit = params.memLimitBytes;
    return Isolate.run(() async {
      final sodium = await SodiumSumoInit.init();
      return sodium.crypto.pwhash.str(
        password: passkey,
        opsLimit: opsLimit,
        memLimit: memLimit,
      );
    });
  }

  /// Verifies [passkey] against an Argon2id PHC [hash] in a worker isolate.
  Future<bool> verifyPasskey(String passkey, String hash) async {
    if (passkey.isEmpty || hash.isEmpty || isBackupPasskeyTooLong(passkey)) {
      return false;
    }

    return Isolate.run(() async {
      final sodium = await SodiumSumoInit.init();
      try {
        return sodium.crypto.pwhash.strVerify(
          passwordHash: hash,
          password: passkey,
        );
      } on ArgumentError {
        return false;
      } on SodiumException {
        return false;
      }
    });
  }

  /// Verifies [passkey] against any of [hashes] inside a single worker isolate.
  Future<int?> verifyAnyPasskey(String passkey, List<String> hashes) async {
    if (passkey.isEmpty || hashes.isEmpty || isBackupPasskeyTooLong(passkey)) {
      return null;
    }

    return Isolate.run(() async {
      final sodium = await SodiumSumoInit.init();
      for (var i = 0; i < hashes.length; i++) {
        final hash = hashes[i];
        if (hash.isEmpty) continue;
        try {
          if (sodium.crypto.pwhash.strVerify(
            passwordHash: hash,
            password: passkey,
          )) {
            return i;
          }
        } on ArgumentError {
          // Try next hash.
        } on SodiumException {
          // Try next hash.
        }
      }
      return null;
    });
  }

  static SecureKey _deriveKeySync({
    required SodiumSumo sodium,
    required String password,
    required Uint8List salt,
    required BackupCryptoParams params,
  }) {
    return sodium.crypto.pwhash.callStr(
      outLen: params.keyBytes,
      password: password,
      salt: salt,
      opsLimit: params.opsLimit,
      memLimit: params.memLimitBytes,
      alg: CryptoPwhashAlgorithm.argon2id13,
    );
  }

  /// Encrypts [plaintext] using Argon2id key derivation and XChaCha20-Poly1305
  /// IETF AEAD with [additionalData] (AAD). Must be called inside a worker
  /// isolate; disposes the derived `SecureKey` before returning.
  static Uint8List encryptAeadSync({
    required SodiumSumo sodium,
    required Uint8List plaintext,
    required String password,
    required Uint8List salt,
    required Uint8List nonce,
    required Uint8List additionalData,
    BackupCryptoParams params = BackupCryptoParams.v1,
  }) {
    final key = _deriveKeySync(
      sodium: sodium,
      password: password,
      salt: salt,
      params: params,
    );
    try {
      return sodium.crypto.aeadXChaCha20Poly1305IETF.encrypt(
        message: plaintext,
        nonce: nonce,
        key: key,
        additionalData: additionalData,
      );
    } finally {
      key.dispose();
    }
  }

  /// Authenticates [additionalData] (AAD) and decrypts [cipherText] (including
  /// the trailing 16-byte Poly1305 tag) using Argon2id key derivation and
  /// XChaCha20-Poly1305 IETF AEAD. Must be called inside a worker isolate;
  /// disposes the derived `SecureKey` before returning.
  static Uint8List decryptAeadSync({
    required SodiumSumo sodium,
    required Uint8List cipherText,
    required String password,
    required Uint8List salt,
    required Uint8List nonce,
    required Uint8List additionalData,
    BackupCryptoParams params = BackupCryptoParams.v1,
  }) {
    final key = _deriveKeySync(
      sodium: sodium,
      password: password,
      salt: salt,
      params: params,
    );
    try {
      return sodium.crypto.aeadXChaCha20Poly1305IETF.decrypt(
        cipherText: cipherText,
        nonce: nonce,
        key: key,
        additionalData: additionalData,
      );
    } on SodiumException {
      throw const BackupDecryptionException(
        'Incorrect backup password or corrupted backup file',
      );
    } finally {
      key.dispose();
    }
  }
}
