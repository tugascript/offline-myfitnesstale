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

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:myfitnesstale/src/data/models/sqlite/migration_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/profile_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/system_model.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_binary_codec.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_json_codec.dart';
import 'package:myfitnesstale/src/data/services/backup/backup_crypto.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:path/path.dart' as p;

BackupExportSnapshot _buildSampleSnapshot() {
  const now = 1764840000;
  return BackupExportSnapshot(
    latestMigration: const Migration(
      id: 1,
      version: 1,
      name: 'initial_schema',
      status: MigrationStatus.applied,
      direction: MigrationDirection.up,
      createdAt: now,
      updatedAt: now,
    ),
    tables: const [
      BackupExportTableRows.models(Profile.table, [
        Profile(
          id: 1,
          name: 'Crypto Tester',
          height: 180,
          gender: Gender.other,
          birthdate: 19950515,
          createdAt: now,
          updatedAt: now,
        ),
      ]),
      BackupExportTableRows.models(System.table, [
        System(
          id: 1,
          theme: ThemeType.dark,
          units: Units.metric,
          initialSetup: SetUpStatus.completed,
          notificationsOn: false,
          profileId: 1,
          createdAt: now,
          updatedAt: now,
        ),
      ]),
    ],
  );
}

void main() {
  // Fast Argon2id parameters for high-frequency negative/edge-case tests while
  // keeping full production v1 (64 MiB, ops=3) round-trip tests below.
  const fastTestParams = BackupCryptoParams(
    formatVersion: 1,
    memLimitBytes: 8 * 1024,
    opsLimit: 1,
    saltBytes: 16,
    nonceBytes: 24,
    keyBytes: 32,
    authTagBytes: 16,
  );

  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('backup_crypto_test_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('BackupCrypto passkey hashing (Argon2id)', () {
    test('v1 params match specification (64 MiB, ops=3, 16B salt, 32B key, 24B nonce, 16B tag)', () {
      expect(BackupCryptoParams.v1.formatVersion, 1);
      expect(BackupCryptoParams.v1.memLimitBytes, 64 * 1024 * 1024);
      expect(BackupCryptoParams.v1.opsLimit, 3);
      expect(BackupCryptoParams.v1.saltBytes, 16);
      expect(BackupCryptoParams.v1.nonceBytes, 24);
      expect(BackupCryptoParams.v1.keyBytes, 32);
      expect(BackupCryptoParams.v1.authTagBytes, 16);
      expect(BackupCryptoParams.forVersion(1), same(BackupCryptoParams.v1));
      expect(BackupCryptoParams.forVersion(2), isNull);
      expect(BackupCrypto.create().paramsOverride, isNull);
      expect(
        BackupCrypto.create(params: fastTestParams).paramsOverride,
        same(fastTestParams),
      );
    });

    test('hashPasskey and verifyPasskey round-trip with production v1 Argon2id params', () async {
      final crypto = BackupCrypto.create();
      const passkey = 'correct-horse-battery-staple';
      final hash = await crypto.hashPasskey(passkey);

      expect(hash, isNot(equals(passkey)));
      expect(hash, startsWith(r'$argon2id$'));
      expect(await crypto.verifyPasskey(passkey, hash), isTrue);
      expect(await crypto.verifyPasskey('wrong-passkey', hash), isFalse);
    });

    test('hashPasskey rejects empty and oversized passkeys', () async {
      final crypto = BackupCrypto.create(params: fastTestParams);
      final oversized = 'a' * 257;

      await expectLater(
        () => crypto.hashPasskey(''),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        () => crypto.hashPasskey(oversized),
        throwsA(isA<ArgumentError>()),
      );
      expect(await crypto.verifyPasskey('', r'$argon2id$invalid'), isFalse);
      expect(
        await crypto.verifyPasskey(oversized, r'$argon2id$invalid'),
        isFalse,
      );
      expect(
        await crypto.verifyPasskey('valid-passkey', 'not-a-hash'),
        isFalse,
      );
    });
  });

  group('BackupBinaryCodec (.emftbackup & .umftbackup)', () {
    test('production v1 encrypted .emftbackup round-trip with unique random salt/nonce', () async {
      final snapshot = _buildSampleSnapshot();
      const password = 'my-strong-backup-password';

      final export1 = await BackupBinaryCodec.encodeEncryptedExportInIsolate(
        snapshot,
        password,
      );
      final export2 = await BackupBinaryCodec.encodeEncryptedExportInIsolate(
        snapshot,
        password,
      );

      // Verify binary header layout.
      expect(export1.bytes.sublist(0, 4), BackupBinaryCodec.magicBytes);
      expect(export1.bytes[4], BackupBinaryCodec.currentFormatVersion);
      expect(export1.bytes[5], BackupBinaryCodec.flagsEncryptedCompressed);
      expect(
        export1.bytes.length,
        greaterThanOrEqualTo(BackupBinaryCodec.minEncryptedFileLength),
      );

      // Distinct random salt, nonce, and ciphertext on every export.
      final salt1 = export1.bytes.sublist(6, 22);
      final salt2 = export2.bytes.sublist(6, 22);
      final nonce1 = export1.bytes.sublist(22, 46);
      final nonce2 = export2.bytes.sublist(22, 46);
      expect(salt1, isNot(equals(salt2)));
      expect(nonce1, isNot(equals(nonce2)));
      expect(
        export1.bytes.sublist(46),
        isNot(equals(export2.bytes.sublist(46))),
      );

      final filePath = p.join(tempDir.path, 'backup.emftbackup');
      await File(filePath).writeAsBytes(export1.bytes, flush: true);

      final format = await BackupBinaryCodec.inspectFileFormat(
        filePath: filePath,
        originalFileName: 'backup.emftbackup',
      );
      expect(format, BackupFileFormat.encryptedBackup);

      final decoded =
          await BackupBinaryCodec.decodeEncryptedImportFileInIsolate(
            filePath: filePath,
            originalFileName: 'backup.emftbackup',
            password: password,
            expectedMigrationVersion: 1,
          );
      expect(decoded.migrationVersion, 1);
      expect(decoded.tableCounts[Profile.table], 1);
      expect(decoded.tableCounts[System.table], 1);
    });

    test(
      'unencrypted .umftbackup round-trip validates MFTB + flags + GZIP magic',
      () async {
        final snapshot = _buildSampleSnapshot();
        final encoded =
            await BackupBinaryCodec.encodeUnencryptedExportInIsolate(snapshot);

        expect(encoded.bytes.sublist(0, 4), BackupBinaryCodec.magicBytes);
        expect(encoded.bytes[4], BackupBinaryCodec.currentFormatVersion);
        expect(encoded.bytes[5], BackupBinaryCodec.flagsUnencryptedCompressed);
        expect(encoded.bytes[6], BackupBinaryCodec.gzipMagicByte0);
        expect(encoded.bytes[7], BackupBinaryCodec.gzipMagicByte1);

        final filePath = p.join(tempDir.path, 'backup.umftbackup');
        await File(filePath).writeAsBytes(encoded.bytes, flush: true);

        final format = await BackupBinaryCodec.inspectFileFormat(
          filePath: filePath,
          originalFileName: 'backup.umftbackup',
        );
        expect(format, BackupFileFormat.unencryptedBackup);

        final decoded =
            await BackupBinaryCodec.decodeUnencryptedImportFileInIsolate(
              filePath: filePath,
              originalFileName: 'backup.umftbackup',
              expectedMigrationVersion: 1,
            );
        expect(decoded.migrationVersion, 1);
        expect(decoded.tableCounts[Profile.table], 1);
        expect(decoded.tableCounts[System.table], 1);
      },
    );

    test('rejects incorrect password on .emftbackup', () async {
      final snapshot = _buildSampleSnapshot();
      final encoded = await BackupBinaryCodec.encodeEncryptedExportInIsolate(
        snapshot,
        'right-password',
        cryptoParamsOverride: fastTestParams,
      );
      final filePath = p.join(tempDir.path, 'backup.emftbackup');
      await File(filePath).writeAsBytes(encoded.bytes, flush: true);

      await expectLater(
        () => BackupBinaryCodec.decodeEncryptedImportFileInIsolate(
          filePath: filePath,
          originalFileName: 'backup.emftbackup',
          password: 'wrong-password',
          expectedMigrationVersion: 1,
          cryptoParamsOverride: fastTestParams,
        ),
        throwsA(
          isA<BackupDecryptionException>().having(
            (e) => e.message,
            'message',
            contains('Incorrect backup password'),
          ),
        ),
      );
    });

    test('rejects tampered header (AAD mismatch) and tampered ciphertext/tag', () async {
      final snapshot = _buildSampleSnapshot();
      final encoded = await BackupBinaryCodec.encodeEncryptedExportInIsolate(
        snapshot,
        'my-password',
        cryptoParamsOverride: fastTestParams,
      );

      // Flip a bit in the nonce (inside the 46-byte AAD-authenticated header).
      final tamperedHeader = Uint8List.fromList(encoded.bytes);
      tamperedHeader[22] ^= 0x01;
      final tamperedHeaderPath = p.join(tempDir.path, 'bad_hdr.emftbackup');
      await File(tamperedHeaderPath).writeAsBytes(tamperedHeader, flush: true);

      await expectLater(
        () => BackupBinaryCodec.decodeEncryptedImportFileInIsolate(
          filePath: tamperedHeaderPath,
          originalFileName: 'bad_hdr.emftbackup',
          password: 'my-password',
          expectedMigrationVersion: 1,
          cryptoParamsOverride: fastTestParams,
        ),
        throwsA(isA<BackupDecryptionException>()),
      );

      // Flip a bit in the ciphertext/tag.
      final tamperedBody = Uint8List.fromList(encoded.bytes);
      tamperedBody[tamperedBody.length - 1] ^= 0x80;
      final tamperedBodyPath = p.join(tempDir.path, 'bad_body.emftbackup');
      await File(tamperedBodyPath).writeAsBytes(tamperedBody, flush: true);

      await expectLater(
        () => BackupBinaryCodec.decodeEncryptedImportFileInIsolate(
          filePath: tamperedBodyPath,
          originalFileName: 'bad_body.emftbackup',
          password: 'my-password',
          expectedMigrationVersion: 1,
          cryptoParamsOverride: fastTestParams,
        ),
        throwsA(isA<BackupDecryptionException>()),
      );
    });

    test('enforces strict extension AND header/GZIP agreement', () async {
      final snapshot = _buildSampleSnapshot();
      final enc = await BackupBinaryCodec.encodeEncryptedExportInIsolate(
        snapshot,
        'my-password',
        cryptoParamsOverride: fastTestParams,
      );
      final unenc = await BackupBinaryCodec.encodeUnencryptedExportInIsolate(
        snapshot,
      );

      // Encrypted bytes with .umftbackup extension -> rejected.
      final wrongExt1 = p.join(tempDir.path, 'mismatch1.umftbackup');
      await File(wrongExt1).writeAsBytes(enc.bytes, flush: true);
      await expectLater(
        () => BackupBinaryCodec.inspectFileFormat(
          filePath: wrongExt1,
          originalFileName: 'mismatch1.umftbackup',
        ),
        throwsA(isA<BackupImportValidationException>()),
      );

      // Unencrypted bytes with .emftbackup extension -> rejected.
      final wrongExt2 = p.join(tempDir.path, 'mismatch2.emftbackup');
      await File(wrongExt2).writeAsBytes(unenc.bytes, flush: true);
      await expectLater(
        () => BackupBinaryCodec.inspectFileFormat(
          filePath: wrongExt2,
          originalFileName: 'mismatch2.emftbackup',
        ),
        throwsA(isA<BackupImportValidationException>()),
      );

      // Binary MFTB bytes with .json extension -> rejected.
      final wrongExt3 = p.join(tempDir.path, 'mismatch3.json');
      await File(wrongExt3).writeAsBytes(unenc.bytes, flush: true);
      await expectLater(
        () => BackupBinaryCodec.inspectFileFormat(
          filePath: wrongExt3,
          originalFileName: 'mismatch3.json',
        ),
        throwsA(isA<BackupImportValidationException>()),
      );

      // Raw GZIP bytes with .json extension -> rejected.
      final rawGzip = Uint8List.fromList(
        GZipCodec(level: 6).encode(utf8.encode('{"plain":"json"}')),
      );
      final wrongExt4 = p.join(tempDir.path, 'mismatch4.json');
      await File(wrongExt4).writeAsBytes(rawGzip, flush: true);
      await expectLater(
        () => BackupBinaryCodec.inspectFileFormat(
          filePath: wrongExt4,
          originalFileName: 'mismatch4.json',
        ),
        throwsA(
          isA<BackupImportValidationException>().having(
            (e) => e.message,
            'message',
            contains('.json extension'),
          ),
        ),
      );

      // .umftbackup with valid MFTB+v1+0x02 header but non-GZIP payload -> rejected.
      final fakeGzip = Uint8List.fromList([
        ...BackupBinaryCodec.magicBytes,
        1,
        BackupBinaryCodec.flagsUnencryptedCompressed,
        ...utf8.encode('{"not":"gzipped_at_all_padding_bytes"}'),
      ]);
      final fakeGzipPath = p.join(tempDir.path, 'fake_gzip.umftbackup');
      await File(fakeGzipPath).writeAsBytes(fakeGzip, flush: true);
      await expectLater(
        () => BackupBinaryCodec.inspectFileFormat(
          filePath: fakeGzipPath,
          originalFileName: 'fake_gzip.umftbackup',
        ),
        throwsA(
          isA<BackupImportValidationException>().having(
            (e) => e.message,
            'message',
            contains('GZIP'),
          ),
        ),
      );

      // Unsupported extension -> rejected.
      final badExtPath = p.join(tempDir.path, 'backup.txt');
      await File(badExtPath).writeAsBytes(enc.bytes, flush: true);
      await expectLater(
        () => BackupBinaryCodec.inspectFileFormat(
          filePath: badExtPath,
          originalFileName: 'backup.txt',
        ),
        throwsA(isA<BackupImportValidationException>()),
      );
    });

    test(
      'rejects unsupported versions, invalid flags, and truncated files',
      () async {
        // Unsupported version v2
        final badVersion = Uint8List(80)
          ..setRange(0, 4, BackupBinaryCodec.magicBytes)
          ..[4] = 2
          ..[5] = BackupBinaryCodec.flagsEncryptedCompressed;
        final badVersionPath = p.join(tempDir.path, 'v2.emftbackup');
        await File(badVersionPath).writeAsBytes(badVersion, flush: true);
        await expectLater(
          () => BackupBinaryCodec.inspectFileFormat(
            filePath: badVersionPath,
            originalFileName: 'v2.emftbackup',
          ),
          throwsA(
            isA<BackupImportValidationException>().having(
              (e) => e.message,
              'message',
              contains('Unsupported backup format version'),
            ),
          ),
        );

        // Reserved flags bit set
        final badFlags = Uint8List(80)
          ..setRange(0, 4, BackupBinaryCodec.magicBytes)
          ..[4] = 1
          ..[5] = 0x83;
        final badFlagsPath = p.join(tempDir.path, 'flags.emftbackup');
        await File(badFlagsPath).writeAsBytes(badFlags, flush: true);
        await expectLater(
          () => BackupBinaryCodec.inspectFileFormat(
            filePath: badFlagsPath,
            originalFileName: 'flags.emftbackup',
          ),
          throwsA(isA<BackupImportValidationException>()),
        );

        // Truncated file
        final truncated = Uint8List.fromList([
          ...BackupBinaryCodec.magicBytes,
          1,
          BackupBinaryCodec.flagsEncryptedCompressed,
        ]);
        final truncatedPath = p.join(tempDir.path, 'short.emftbackup');
        await File(truncatedPath).writeAsBytes(truncated, flush: true);
        await expectLater(
          () => BackupBinaryCodec.inspectFileFormat(
            filePath: truncatedPath,
            originalFileName: 'short.emftbackup',
          ),
          throwsA(isA<BackupImportValidationException>()),
        );
      },
    );

    test('enforces maximum compressed file size and decompressed GZIP zip-bomb limit', () async {
      // Highly compressible 200 KiB payload -> small GZIP stream, exceeds 32 KiB limit.
      final hugeRepeated = Uint8List(200 * 1024);
      final compressedBomb = Uint8List.fromList(
        GZipCodec(level: 6).encode(hugeRepeated),
      );
      expect(compressedBomb.length, lessThan(4096));

      expect(
        () => BackupBinaryCodec.decompressGzipWithLimitSync(
          compressedBomb,
          maxOutputBytes: 32 * 1024,
        ),
        throwsA(
          isA<BackupImportValidationException>().having(
            (e) => e.message,
            'message',
            contains('maximum allowed decompressed size'),
          ),
        ),
      );

      // Oversized compressed file check
      final filePath = p.join(tempDir.path, 'too_big.umftbackup');
      final unenc = await BackupBinaryCodec.encodeUnencryptedExportInIsolate(
        _buildSampleSnapshot(),
      );
      await File(filePath).writeAsBytes(unenc.bytes, flush: true);
      await expectLater(
        () => BackupBinaryCodec.inspectFileFormat(
          filePath: filePath,
          originalFileName: 'too_big.umftbackup',
          maxFileBytes: 10,
        ),
        throwsA(
          isA<BackupImportValidationException>().having(
            (e) => e.message,
            'message',
            contains('maximum supported size'),
          ),
        ),
      );

      // Export must also reject payloads that exceed the restore uncompressed limit.
      await expectLater(
        () => BackupBinaryCodec.encodeEncryptedExportInIsolate(
          _buildSampleSnapshot(),
          'my-password',
          cryptoParamsOverride: fastTestParams,
          maxUncompressedBytes: 32,
        ),
        throwsA(
          isA<BackupImportValidationException>().having(
            (e) => e.message,
            'message',
            contains('maximum supported uncompressed size'),
          ),
        ),
      );
      await expectLater(
        () => BackupBinaryCodec.encodeUnencryptedExportInIsolate(
          _buildSampleSnapshot(),
          maxUncompressedBytes: 32,
        ),
        throwsA(
          isA<BackupImportValidationException>().having(
            (e) => e.message,
            'message',
            contains('maximum supported uncompressed size'),
          ),
        ),
      );

      // Export must also reject compressed outputs exceeding maxFileBytes.
      await expectLater(
        () => BackupBinaryCodec.encodeEncryptedExportInIsolate(
          _buildSampleSnapshot(),
          'my-password',
          cryptoParamsOverride: fastTestParams,
          maxFileBytes: 80,
        ),
        throwsA(
          isA<BackupImportValidationException>().having(
            (e) => e.message,
            'message',
            contains('maximum supported file size'),
          ),
        ),
      );
      await expectLater(
        () => BackupBinaryCodec.encodeUnencryptedExportInIsolate(
          _buildSampleSnapshot(),
          maxFileBytes: 32,
        ),
        throwsA(
          isA<BackupImportValidationException>().having(
            (e) => e.message,
            'message',
            contains('maximum supported file size'),
          ),
        ),
      );
    });

    test(
      'rejects .umftbackup with missing or corrupted 8-byte GZIP trailer',
      () async {
        final encoded =
            await BackupBinaryCodec.encodeUnencryptedExportInIsolate(
              _buildSampleSnapshot(),
            );
        final truncatedGzip = Uint8List.sublistView(
          encoded.bytes,
          BackupBinaryCodec.commonHeaderLength,
          encoded.bytes.length - 8,
        );
        expect(
          () => BackupBinaryCodec.decompressGzipWithLimitSync(truncatedGzip),
          throwsA(
            isA<BackupImportValidationException>().having(
              (e) => e.message,
              'message',
              contains('GZIP'),
            ),
          ),
        );

        final truncatedFile = Uint8List.sublistView(
          encoded.bytes,
          0,
          encoded.bytes.length - 8,
        );
        final truncatedPath = p.join(tempDir.path, 'truncated.umftbackup');
        await File(truncatedPath).writeAsBytes(truncatedFile, flush: true);
        await expectLater(
          () => BackupBinaryCodec.decodeUnencryptedImportFileInIsolate(
            filePath: truncatedPath,
            originalFileName: 'truncated.umftbackup',
            expectedMigrationVersion: 1,
          ),
          throwsA(isA<BackupImportValidationException>()),
        );

        final corruptedTrailer = Uint8List.fromList(encoded.bytes);
        corruptedTrailer[corruptedTrailer.length - 1] ^= 0x01;
        final badTrailerPath = p.join(tempDir.path, 'bad_trailer.umftbackup');
        await File(badTrailerPath).writeAsBytes(corruptedTrailer, flush: true);
        await expectLater(
          () => BackupBinaryCodec.decodeUnencryptedImportFileInIsolate(
            filePath: badTrailerPath,
            originalFileName: 'bad_trailer.umftbackup',
            expectedMigrationVersion: 1,
          ),
          throwsA(isA<BackupImportValidationException>()),
        );
      },
    );
  });
}
