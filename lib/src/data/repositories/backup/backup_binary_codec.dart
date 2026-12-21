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
import 'dart:isolate';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:sodium/sodium_sumo.dart';

import '../../services/backup/backup_crypto.dart';
import '../../services/backup/backup_destination.dart';
import 'backup_json_codec.dart';

enum BackupFileFormat { encryptedBackup, unencryptedBackup, plainJson }

final class BackupBinaryEncodedExport {
  final Uint8List bytes;
  final int migrationVersion;
  final int totalRows;
  final Map<String, int> tableCounts;

  const BackupBinaryEncodedExport({
    required this.bytes,
    required this.migrationVersion,
    required this.totalRows,
    required this.tableCounts,
  });
}

final class _BoundedBytesSink implements Sink<List<int>> {
  final int maxBytes;
  final String errorMessage;
  final BytesBuilder _builder = BytesBuilder(copy: false);

  _BoundedBytesSink(
    this.maxBytes, {
    this.errorMessage =
        'Backup payload exceeds maximum allowed decompressed size',
  });

  @override
  void add(List<int> data) {
    if (_builder.length + data.length > maxBytes) {
      throw BackupImportValidationException(errorMessage);
    }
    _builder.add(data);
  }

  @override
  void close() {}

  Uint8List takeBytes() => _builder.takeBytes();
}

/// Codec for `.emftbackup` (encrypted + GZIP) and `.umftbackup` (unencrypted +
/// GZIP) binary backup files, plus strict extension + header + GZIP inspection.
///
/// Binary format v1:
/// - Common prefix (6 bytes):
///   - Magic bytes (`MFTB`): 4 bytes
///   - Format version (`0x01`): 1 byte
///   - Flags: 1 byte (bit 0 = encrypted, bit 1 = gzip compressed)
/// - Encrypted (`.emftbackup`, flags = `0x03`):
///   - Header (46 bytes, authenticated as AAD):
///     `[MFTB (4) | version (1) | flags (1) | salt (16) | nonce (24)]`
///   - Body: `ciphertext (variable) + Poly1305 tag (16 bytes)`
/// - Unencrypted (`.umftbackup`, flags = `0x02`):
///   - Header (6 bytes): `[MFTB (4) | version (1) | flags (1)]`
///   - Body: GZIP-compressed UTF-8 JSON (level 3)
sealed class BackupBinaryCodec {
  static const String encryptedExtension = 'emftbackup';
  static const String unencryptedExtension = 'umftbackup';
  static const String jsonExtension = 'json';

  static const List<int> magicBytes = <int>[0x4D, 0x46, 0x54, 0x42]; // "MFTB"
  static const int currentFormatVersion = 1;

  static const int flagEncrypted = 0x01;
  static const int flagCompressed = 0x02;
  static const int flagsEncryptedCompressed = flagEncrypted | flagCompressed;
  static const int flagsUnencryptedCompressed = flagCompressed;

  static const int commonHeaderLength = 6;
  static const int saltOffset = 6;
  static const int nonceOffset = 22;
  static const int encryptedHeaderLength = 46; // 4 + 1 + 1 + 16 + 24
  static const int minGzipStreamLength = 18;
  static const int minEncryptedFileLength =
      encryptedHeaderLength +
      16 +
      1; // 46B header + 16B Poly1305 tag + >=1B body
  static const int minUnencryptedFileLength =
      commonHeaderLength + minGzipStreamLength;

  static const int gzipMagicByte0 = 0x1F;
  static const int gzipMagicByte1 = 0x8B;
  static const int gzipCompressionLevel = 3;

  static const int maxCompressedFileBytes = maxBackupCompressedFileBytes;
  static const int maxDecompressedPayloadBytes = 100 * 1024 * 1024; // 100 MiB
  static const int _decompressChunkSize = 64 * 1024;

  static bool hasMftbMagic(List<int> bytes) {
    if (bytes.length < magicBytes.length) return false;
    for (var i = 0; i < magicBytes.length; i++) {
      if (bytes[i] != magicBytes[i]) return false;
    }
    return true;
  }

  static bool hasGzipMagic(List<int> bytes, {int offset = 0}) {
    if (bytes.length < offset + 2) return false;
    return bytes[offset] == gzipMagicByte0 &&
        bytes[offset + 1] == gzipMagicByte1;
  }

  /// Validates that both [originalFileName]'s extension AND the file's leading
  /// bytes / GZIP header match a supported backup format.
  static Future<BackupFileFormat> inspectFileFormat({
    required String filePath,
    required String originalFileName,
    int maxFileBytes = maxCompressedFileBytes,
  }) async {
    final ext = p.extension(originalFileName).toLowerCase();
    final file = File(filePath);
    if (!await file.exists()) {
      throw const BackupImportValidationException(
        'Selected backup file does not exist',
      );
    }
    final fileLength = await file.length();
    if (fileLength <= 0) {
      throw const BackupImportValidationException(
        'Selected backup file is empty',
      );
    }
    if (fileLength > maxFileBytes) {
      throw const BackupImportValidationException(
        'Backup file exceeds maximum supported size',
      );
    }

    final raf = await file.open();
    final Uint8List prefix;
    try {
      final readLen = fileLength < encryptedHeaderLength
          ? fileLength
          : encryptedHeaderLength;
      prefix = await raf.read(readLen);
    } finally {
      await raf.close();
    }

    return validateFormatAndHeader(
      extensionWithDot: ext,
      prefixBytes: prefix,
      totalLength: fileLength,
    );
  }

  static BackupFileFormat validateFormatAndHeader({
    required String extensionWithDot,
    required Uint8List prefixBytes,
    required int totalLength,
  }) {
    final normalizedExt = extensionWithDot.toLowerCase();
    switch (normalizedExt) {
      case '.$encryptedExtension':
        if (totalLength < minEncryptedFileLength ||
            prefixBytes.length < encryptedHeaderLength) {
          throw const BackupImportValidationException(
            'Corrupted encrypted backup file: file is too small',
          );
        }
        if (!hasMftbMagic(prefixBytes)) {
          throw const BackupImportValidationException(
            'Invalid encrypted backup header: missing MFTB signature',
          );
        }
        final version = prefixBytes[4];
        if (BackupCryptoParams.forVersion(version) == null) {
          throw BackupImportValidationException(
            'Unsupported backup format version (v$version)',
          );
        }
        final flags = prefixBytes[5];
        if (flags != flagsEncryptedCompressed) {
          throw const BackupImportValidationException(
            'Invalid backup flags for .emftbackup file',
          );
        }
        return BackupFileFormat.encryptedBackup;

      case '.$unencryptedExtension':
        if (totalLength < minUnencryptedFileLength ||
            prefixBytes.length < commonHeaderLength + 2) {
          throw const BackupImportValidationException(
            'Corrupted backup file: file is too small',
          );
        }
        if (!hasMftbMagic(prefixBytes)) {
          throw const BackupImportValidationException(
            'Invalid backup header: missing MFTB signature',
          );
        }
        final version = prefixBytes[4];
        if (version != currentFormatVersion) {
          throw BackupImportValidationException(
            'Unsupported backup format version (v$version)',
          );
        }
        final flags = prefixBytes[5];
        if (flags != flagsUnencryptedCompressed) {
          throw const BackupImportValidationException(
            'Invalid backup flags for .umftbackup file',
          );
        }
        if (!hasGzipMagic(prefixBytes, offset: commonHeaderLength)) {
          throw const BackupImportValidationException(
            'Invalid .umftbackup file: payload is not a valid GZIP archive',
          );
        }
        return BackupFileFormat.unencryptedBackup;

      case '.$jsonExtension':
        if (hasMftbMagic(prefixBytes) || hasGzipMagic(prefixBytes)) {
          throw const BackupImportValidationException(
            'File header does not match .json extension',
          );
        }
        return BackupFileFormat.plainJson;

      default:
        throw const BackupImportValidationException(
          'Unsupported backup file extension. Expected .emftbackup, .umftbackup, or .json',
        );
    }
  }

  static ({
    int migrationVersion,
    int totalRows,
    Map<String, int> tableCounts,
    Uint8List compressed,
  })
  _encodeCompressedSnapshot(
    BackupExportSnapshot snapshot, {
    int maxUncompressedBytes = maxDecompressedPayloadBytes,
  }) {
    final encoded = BackupJsonCodec.encodeExportSnapshotToUtf8(snapshot);
    if (encoded.utf8Bytes.length > maxUncompressedBytes) {
      throw const BackupImportValidationException(
        'Backup payload exceeds maximum supported uncompressed size',
      );
    }
    final gzipped = GZipCodec(level: gzipCompressionLevel)
        .encode(encoded.utf8Bytes);
    final compressed = gzipped is Uint8List
        ? gzipped
        : Uint8List.fromList(gzipped);
    return (
      migrationVersion: encoded.migrationVersion,
      totalRows: encoded.totalRows,
      tableCounts: encoded.tableCounts,
      compressed: compressed,
    );
  }

  static Uint8List _buildEncryptedHeader(
    BackupCryptoParams params,
    Uint8List salt,
    Uint8List nonce,
  ) => Uint8List(encryptedHeaderLength)
    ..setRange(0, 4, magicBytes)
    ..[4] = params.formatVersion
    ..[5] = flagsEncryptedCompressed
    ..setRange(saltOffset, nonceOffset, salt)
    ..setRange(nonceOffset, encryptedHeaderLength, nonce);

  static BackupDecodedImport _decompressAndDecodeJson({
    required Uint8List compressed,
    required int expectedMigrationVersion,
    required int maxDecompressedBytes,
    required String invalidGzipMessage,
    required String invalidUtf8Message,
  }) {
    if (!hasGzipMagic(compressed)) {
      throw BackupImportValidationException(invalidGzipMessage);
    }
    final decompressed = decompressGzipWithLimitSync(
      compressed,
      maxOutputBytes: maxDecompressedBytes,
    );
    return BackupJsonCodec.decodeImportUtf8Bytes(
      decompressed,
      expectedMigrationVersion,
      invalidEncodingMessage: invalidUtf8Message,
    );
  }

  static ({
    int migrationVersion,
    int totalRows,
    Map<String, int> tableCounts,
    Uint8List compressed,
  })
  _encodeRawCompressedSnapshot(
    BackupRawSnapshot snapshot, {
    int maxUncompressedBytes = maxDecompressedPayloadBytes,
    int? maxCompressedBytes,
  }) {
    final boundedSink = maxCompressedBytes != null
        ? _BoundedBytesSink(
            maxCompressedBytes,
            errorMessage:
                'Compressed backup exceeds maximum supported file size',
          )
        : null;
    final builder = boundedSink == null ? BytesBuilder(copy: false) : null;
    final gzipSink = ZLibEncoder(gzip: true, level: gzipCompressionLevel)
        .startChunkedConversion(
          boundedSink ?? ByteConversionSink.withCallback(builder!.add),
        );
    final ({int migrationVersion, int totalRows, Map<String, int> tableCounts})
    meta;
    try {
      meta = BackupJsonCodec.writeRawSnapshotToSink(
        snapshot,
        gzipSink,
        maxUtf8Bytes: maxUncompressedBytes,
      );
    } on FormatException catch (e) {
      throw BackupImportValidationException(e.message);
    }
    gzipSink.close();
    return (
      migrationVersion: meta.migrationVersion,
      totalRows: meta.totalRows,
      tableCounts: meta.tableCounts,
      compressed: boundedSink?.takeBytes() ?? builder!.takeBytes(),
    );
  }

  /// Streams [snapshot] as UTF-8 JSON -> GZIP L3 -> `.umftbackup` directly to
  /// [outputFilePath] inside a worker isolate with minimal memory overhead.
  static Future<
    ({int migrationVersion, int totalRows, Map<String, int> tableCounts})
  >
  encodeRawUnencryptedToFileInIsolate(
    BackupRawSnapshot snapshot,
    String outputFilePath, {
    int maxFileBytes = maxCompressedFileBytes,
    int maxUncompressedBytes = maxDecompressedPayloadBytes,
  }) {
    return Isolate.run(() {
      final file = File(outputFilePath);
      final raf = file.openSync(mode: FileMode.write);
      var success = false;
      try {
        raf.writeFromSync(<int>[
          ...magicBytes,
          currentFormatVersion,
          flagsUnencryptedCompressed,
        ]);
        final maxPayloadBytes = maxFileBytes - commonHeaderLength;
        final fileSink = _BoundedRafByteSink(raf, maxBytes: maxPayloadBytes);
        final gzipSink = ZLibEncoder(
          gzip: true,
          level: gzipCompressionLevel,
        ).startChunkedConversion(fileSink);
        final ({
          int migrationVersion,
          int totalRows,
          Map<String, int> tableCounts,
        })
        meta;
        try {
          meta = BackupJsonCodec.writeRawSnapshotToSink(
            snapshot,
            gzipSink,
            maxUtf8Bytes: maxUncompressedBytes,
          );
        } on FormatException catch (e) {
          throw BackupImportValidationException(e.message);
        }
        gzipSink.close();
        success = true;
        return meta;
      } finally {
        raf.closeSync();
        if (!success && file.existsSync()) {
          file.deleteSync();
        }
      }
    });
  }

  static Future<({Uint8List header, Uint8List cipherTextWithTag})>
  _encryptCompressedPayload({
    required Uint8List compressed,
    required String password,
    required BackupCryptoParams params,
    required int maxFileBytes,
  }) async {
    final maxPayloadBytes =
        maxFileBytes - encryptedHeaderLength - params.authTagBytes;
    if (compressed.length > maxPayloadBytes) {
      throw const BackupImportValidationException(
        'Compressed backup exceeds maximum supported file size',
      );
    }

    final sodium = await SodiumSumoInit.init();
    final salt = sodium.randombytes.buf(params.saltBytes);
    final nonce = sodium.randombytes.buf(params.nonceBytes);
    final header = _buildEncryptedHeader(params, salt, nonce);

    final cipherTextWithTag = BackupCrypto.encryptAeadSync(
      sodium: sodium,
      plaintext: compressed,
      password: password,
      salt: salt,
      nonce: nonce,
      additionalData: header,
      params: params,
    );
    return (header: header, cipherTextWithTag: cipherTextWithTag);
  }

  /// Streams [snapshot] to GZIP L3, derives an Argon2id key, and encrypts
  /// directly to [outputFilePath] inside a single worker isolate.
  static Future<
    ({int migrationVersion, int totalRows, Map<String, int> tableCounts})
  >
  encodeRawEncryptedToFileInIsolate(
    BackupRawSnapshot snapshot,
    String password,
    String outputFilePath, {
    BackupCryptoParams? cryptoParamsOverride,
    int maxFileBytes = maxCompressedFileBytes,
    int maxUncompressedBytes = maxDecompressedPayloadBytes,
  }) {
    final params = cryptoParamsOverride ?? BackupCryptoParams.v1;

    return Isolate.run(() async {
      final maxPayloadBytes =
          maxFileBytes - encryptedHeaderLength - params.authTagBytes;
      if (maxPayloadBytes < 0) {
        throw const BackupImportValidationException(
          'Compressed backup exceeds maximum supported file size',
        );
      }
      final compressedMeta = _encodeRawCompressedSnapshot(
        snapshot,
        maxUncompressedBytes: maxUncompressedBytes,
        maxCompressedBytes: maxPayloadBytes,
      );
      final (:header, :cipherTextWithTag) = await _encryptCompressedPayload(
        compressed: compressedMeta.compressed,
        password: password,
        params: params,
        maxFileBytes: maxFileBytes,
      );
      final file = File(outputFilePath);
      final raf = file.openSync(mode: FileMode.write);
      var success = false;
      try {
        raf.writeFromSync(header);
        raf.writeFromSync(cipherTextWithTag);
        success = true;
      } finally {
        raf.closeSync();
        if (!success && file.existsSync()) {
          file.deleteSync();
        }
      }

      return (
        migrationVersion: compressedMeta.migrationVersion,
        totalRows: compressedMeta.totalRows,
        tableCounts: compressedMeta.tableCounts,
      );
    });
  }

  /// Serializes [snapshot], GZIP-compresses (level 3), derives a fresh key
  /// from [password] + random 16-byte salt (Argon2id), and encrypts with
  /// XChaCha20-Poly1305 AEAD (random 24-byte nonce, 46-byte header as AAD)
  /// inside a worker isolate.
  static Future<BackupBinaryEncodedExport> encodeEncryptedExportInIsolate(
    BackupExportSnapshot snapshot,
    String password, {
    BackupCryptoParams? cryptoParamsOverride,
    int maxFileBytes = maxCompressedFileBytes,
    int maxUncompressedBytes = maxDecompressedPayloadBytes,
  }) {
    return Isolate.run(() async {
      final (
        :migrationVersion,
        :totalRows,
        :tableCounts,
        :compressed,
      ) = _encodeCompressedSnapshot(
        snapshot,
        maxUncompressedBytes: maxUncompressedBytes,
      );
      final params = cryptoParamsOverride ?? BackupCryptoParams.v1;
      final (:header, :cipherTextWithTag) = await _encryptCompressedPayload(
        compressed: compressed,
        password: password,
        params: params,
        maxFileBytes: maxFileBytes,
      );

      final output = Uint8List(header.length + cipherTextWithTag.length)
        ..setRange(0, header.length, header)
        ..setRange(
          header.length,
          header.length + cipherTextWithTag.length,
          cipherTextWithTag,
        );

      return BackupBinaryEncodedExport(
        bytes: output,
        migrationVersion: migrationVersion,
        totalRows: totalRows,
        tableCounts: tableCounts,
      );
    });
  }

  /// Serializes [snapshot], GZIP-compresses (level 3), and prepends the 6-byte
  /// `MFTB` v1 unencrypted header (`flags = 0x02`) inside a worker isolate.
  static Future<BackupBinaryEncodedExport> encodeUnencryptedExportInIsolate(
    BackupExportSnapshot snapshot, {
    int maxFileBytes = maxCompressedFileBytes,
    int maxUncompressedBytes = maxDecompressedPayloadBytes,
  }) {
    return Isolate.run(() {
      final (
        :migrationVersion,
        :totalRows,
        :tableCounts,
        :compressed,
      ) = _encodeCompressedSnapshot(
        snapshot,
        maxUncompressedBytes: maxUncompressedBytes,
      );
      if (compressed.length > maxFileBytes - commonHeaderLength) {
        throw const BackupImportValidationException(
          'Compressed backup exceeds maximum supported file size',
        );
      }

      final output = Uint8List(commonHeaderLength + compressed.length)
        ..setRange(0, 4, magicBytes)
        ..[4] = currentFormatVersion
        ..[5] = flagsUnencryptedCompressed
        ..setRange(
          commonHeaderLength,
          commonHeaderLength + compressed.length,
          compressed,
        );

      return BackupBinaryEncodedExport(
        bytes: output,
        migrationVersion: migrationVersion,
        totalRows: totalRows,
        tableCounts: tableCounts,
      );
    });
  }

  /// Reads, validates, authenticates, decrypts, GZIP-decompresses (with output
  /// size limit), and validates JSON for an `.emftbackup` file inside a worker
  /// isolate. Throws [BackupDecryptionException] when authentication or
  /// decryption fails (e.g. wrong password or tampered header/ciphertext).
  static Future<BackupDecodedImport> decodeEncryptedImportFileInIsolate({
    required String filePath,
    required String originalFileName,
    required String password,
    required int expectedMigrationVersion,
    BackupCryptoParams? cryptoParamsOverride,
    int maxFileBytes = maxCompressedFileBytes,
    int maxDecompressedBytes = maxDecompressedPayloadBytes,
  }) {
    return Isolate.run(() async {
      final bytes = _readAndValidateBinaryFileSync(
        filePath: filePath,
        originalFileName: originalFileName,
        maxFileBytes: maxFileBytes,
        expectedFormat: BackupFileFormat.encryptedBackup,
        mismatchMessage: 'Expected an encrypted .emftbackup file',
      );

      final version = bytes[4];
      final params =
          cryptoParamsOverride ?? BackupCryptoParams.forVersion(version);
      if (params == null) {
        throw BackupImportValidationException(
          'Unsupported backup format version (v$version)',
        );
      }

      final header = Uint8List.sublistView(bytes, 0, encryptedHeaderLength);
      final salt = Uint8List.sublistView(bytes, saltOffset, nonceOffset);
      final nonce = Uint8List.sublistView(
        bytes,
        nonceOffset,
        encryptedHeaderLength,
      );
      final cipherText = Uint8List.sublistView(bytes, encryptedHeaderLength);

      final sodium = await SodiumSumoInit.init();
      final compressed = BackupCrypto.decryptAeadSync(
        sodium: sodium,
        cipherText: cipherText,
        password: password,
        salt: salt,
        nonce: nonce,
        additionalData: header,
        params: params,
      );

      return _decompressAndDecodeJson(
        compressed: compressed,
        expectedMigrationVersion: expectedMigrationVersion,
        maxDecompressedBytes: maxDecompressedBytes,
        invalidGzipMessage:
            'Decrypted backup payload is not a valid GZIP archive',
        invalidUtf8Message:
            'Decrypted backup does not contain valid UTF-8 JSON',
      );
    });
  }

  /// Reads, validates, GZIP-decompresses (with output size limit), and
  /// validates JSON for a `.umftbackup` file inside a worker isolate.
  static Future<BackupDecodedImport> decodeUnencryptedImportFileInIsolate({
    required String filePath,
    required String originalFileName,
    required int expectedMigrationVersion,
    int maxFileBytes = maxCompressedFileBytes,
    int maxDecompressedBytes = maxDecompressedPayloadBytes,
  }) {
    return Isolate.run(() {
      final bytes = _readAndValidateBinaryFileSync(
        filePath: filePath,
        originalFileName: originalFileName,
        maxFileBytes: maxFileBytes,
        expectedFormat: BackupFileFormat.unencryptedBackup,
        mismatchMessage: 'Expected an unencrypted .umftbackup file',
      );

      return _decompressAndDecodeJson(
        compressed: Uint8List.sublistView(bytes, commonHeaderLength),
        expectedMigrationVersion: expectedMigrationVersion,
        maxDecompressedBytes: maxDecompressedBytes,
        invalidGzipMessage:
            'Invalid .umftbackup file: payload is not a valid GZIP archive',
        invalidUtf8Message:
            'Decompressed backup does not contain valid UTF-8 JSON',
      );
    });
  }

  static void _verifyGzipTrailer(
    Uint8List compressedBytes,
    Uint8List decompressedBytes,
  ) {
    if (compressedBytes.length < minGzipStreamLength) {
      throw const BackupImportValidationException(
        'Corrupted or truncated GZIP backup payload',
      );
    }
    final trailer = ByteData.sublistView(
      compressedBytes,
      compressedBytes.length - 8,
    );
    final expectedIsize = trailer.getUint32(4, Endian.little);
    final actualIsize = decompressedBytes.length & 0xFFFFFFFF;
    if (expectedIsize != actualIsize) {
      throw const BackupImportValidationException(
        'Corrupted or truncated GZIP backup payload',
      );
    }
  }

  /// Decompresses GZIP [compressedBytes] incrementally, aborting immediately if
  /// the decompressed output exceeds [maxOutputBytes] (zip-bomb defense), and
  /// verifies the 8-byte RFC 1952 CRC32 + ISIZE trailer so truncated streams
  /// are rejected before restore.
  static Uint8List decompressGzipWithLimitSync(
    Uint8List compressedBytes, {
    int maxOutputBytes = maxDecompressedPayloadBytes,
  }) {
    if (compressedBytes.length < minGzipStreamLength ||
        !hasGzipMagic(compressedBytes)) {
      throw const BackupImportValidationException(
        'Backup payload is not a valid GZIP archive',
      );
    }
    final sink = _BoundedBytesSink(maxOutputBytes);
    final conversionSink = GZipCodec().decoder.startChunkedConversion(sink);
    try {
      for (
        var offset = 0;
        offset < compressedBytes.length;
        offset += _decompressChunkSize
      ) {
        final end = offset + _decompressChunkSize > compressedBytes.length
            ? compressedBytes.length
            : offset + _decompressChunkSize;
        conversionSink.add(Uint8List.sublistView(compressedBytes, offset, end));
      }
      conversionSink.close();
      final decompressed = sink.takeBytes();
      _verifyGzipTrailer(compressedBytes, decompressed);
      return decompressed;
    } on BackupImportValidationException {
      rethrow;
    } catch (_) {
      throw const BackupImportValidationException(
        'Corrupted GZIP backup payload',
      );
    }
  }

  static Uint8List _readAndValidateBinaryFileSync({
    required String filePath,
    required String originalFileName,
    required int maxFileBytes,
    required BackupFileFormat expectedFormat,
    required String mismatchMessage,
  }) {
    final bytes = _readFileWithLimitSync(filePath, maxFileBytes);
    final format = validateFormatAndHeader(
      extensionWithDot: p.extension(originalFileName),
      prefixBytes: Uint8List.sublistView(
        bytes,
        0,
        bytes.length < encryptedHeaderLength
            ? bytes.length
            : encryptedHeaderLength,
      ),
      totalLength: bytes.length,
    );
    if (format != expectedFormat) {
      throw BackupImportValidationException(mismatchMessage);
    }
    return bytes;
  }

  static Uint8List _readFileWithLimitSync(String filePath, int maxFileBytes) {
    final file = File(filePath);
    if (!file.existsSync()) {
      throw const BackupImportValidationException(
        'Selected backup file does not exist',
      );
    }
    final length = file.lengthSync();
    if (length <= 0) {
      throw const BackupImportValidationException(
        'Selected backup file is empty',
      );
    }
    if (length > maxFileBytes) {
      throw const BackupImportValidationException(
        'Backup file exceeds maximum supported size',
      );
    }
    return file.readAsBytesSync();
  }
}

final class _BoundedRafByteSink implements Sink<List<int>> {
  final RandomAccessFile _raf;
  final int _maxBytes;
  int _written = 0;

  _BoundedRafByteSink(this._raf, {required this._maxBytes});

  @override
  void add(List<int> data) {
    _written += data.length;
    if (_written > _maxBytes) {
      throw const BackupImportValidationException(
        'Compressed backup exceeds maximum supported file size',
      );
    }
    _raf.writeFromSync(data);
  }

  @override
  void close() {}
}
