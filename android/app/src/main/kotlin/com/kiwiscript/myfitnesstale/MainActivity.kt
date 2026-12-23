package com.kiwiscript.myfitnesstale

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.os.Bundle
import android.provider.DocumentsContract
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.Locale

class MainActivity : FlutterActivity() {
  private var pendingExportResult: MethodChannel.Result? = null
  private var pendingExportFile: File? = null
  private var pendingImportResult: MethodChannel.Result? = null
  private var pendingImportFile: File? = null
  private var backupPlatformChannels: BackupPlatformChannels? = null

  override fun onCreate(savedInstanceState: Bundle?) {
    super.onCreate(savedInstanceState)
    val savedPath = savedInstanceState?.getString(KEY_PENDING_EXPORT_FILE)
    if (!savedPath.isNullOrEmpty()) {
      val file = File(savedPath)
      if (file.exists() && file.isFile) {
        pendingExportFile = file
      }
    }
    if (savedInstanceState?.getBoolean(KEY_HAS_PRESERVED_RESULT) == true) {
      pendingExportResult = preservedExportResult
      preservedExportResult = null
    }
    val savedImportPath = savedInstanceState?.getString(KEY_PENDING_IMPORT_FILE)
    if (!savedImportPath.isNullOrEmpty()) {
      pendingImportFile = File(savedImportPath)
    }
    if (savedInstanceState?.getBoolean(KEY_HAS_PRESERVED_IMPORT_RESULT) == true) {
      pendingImportResult = preservedImportResult
      preservedImportResult = null
    }
  }

  override fun onSaveInstanceState(outState: Bundle) {
    super.onSaveInstanceState(outState)
    pendingExportFile?.absolutePath?.let { path ->
      outState.putString(KEY_PENDING_EXPORT_FILE, path)
    }
    if (!isFinishing && !shouldDestroyEngineWithHost() && pendingExportResult != null) {
      preservedExportResult = pendingExportResult
      pendingExportResult = null
      outState.putBoolean(KEY_HAS_PRESERVED_RESULT, true)
    }
    pendingImportFile?.absolutePath?.let { path ->
      outState.putString(KEY_PENDING_IMPORT_FILE, path)
    }
    if (!isFinishing && !shouldDestroyEngineWithHost() && pendingImportResult != null) {
      preservedImportResult = pendingImportResult
      pendingImportResult = null
      outState.putBoolean(KEY_HAS_PRESERVED_IMPORT_RESULT, true)
    }
  }

  override fun onDestroy() {
    if (isFinishing || shouldDestroyEngineWithHost()) {
      backupPlatformChannels?.cancelPendingResults()
      backupPlatformChannels?.dispose()
      backupPlatformChannels = null
    }
    val result = pendingExportResult
    pendingExportResult = null
    val importResult = pendingImportResult
    pendingImportResult = null
    if (isFinishing) {
      val finalResult = result ?: preservedExportResult
      preservedExportResult = null
      pendingExportFile?.delete()
      pendingExportFile = null
      finalResult?.error(
        "EXPORT_INTERRUPTED",
        "Export activity was destroyed before save completed.",
        null,
      )
      val finalImportResult = importResult ?: preservedImportResult
      preservedImportResult = null
      pendingImportFile?.delete()
      pendingImportFile = null
      finalImportResult?.error(
        "IMPORT_INTERRUPTED",
        "Import activity was destroyed before selection completed.",
        null,
      )
    } else if (shouldDestroyEngineWithHost()) {
      preservedExportResult = null
      pendingExportFile = null
      preservedImportResult = null
      pendingImportFile = null
    } else {
      if (result != null) {
        preservedExportResult = result
      }
      pendingExportFile = null
      if (importResult != null) {
        preservedImportResult = importResult
      }
      pendingImportFile = null
    }
    super.onDestroy()
  }

  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)

    val backupChannels = BackupPlatformChannels(applicationContext) { this }
    backupChannels.register(flutterEngine.dartExecutor.binaryMessenger)
    backupPlatformChannels = backupChannels

    MethodChannel(flutterEngine.dartExecutor.binaryMessenger, FILE_EXPORT_CHANNEL)
      .setMethodCallHandler { call, result ->
        if (call.method != "saveExportFile") {
          result.notImplemented()
          return@setMethodCallHandler
        }

        val path = call.argument<String>("path")?.trim()
        val fileName = call.argument<String>("fileName")?.trim()
        val mimeType =
          call.argument<String>("mimeType")?.trim()?.takeIf { it.isNotEmpty() }
            ?: "application/json"

        if (path.isNullOrEmpty() || fileName.isNullOrEmpty()) {
          result.error(
            "INVALID_ARGS",
            "Export file path and file name are required.",
            null,
          )
          return@setMethodCallHandler
        }

        val sourceFile = File(path)
        if (!sourceFile.exists() || !sourceFile.isFile) {
          result.error("FILE_NOT_FOUND", "Export file does not exist.", null)
          return@setMethodCallHandler
        }

        if (pendingExportResult != null || preservedExportResult != null) {
          result.error(
            "EXPORT_IN_PROGRESS",
            "An export save dialog is already active.",
            null,
          )
          return@setMethodCallHandler
        }

        pendingExportResult = result
        pendingExportFile = sourceFile

        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
          addCategory(Intent.CATEGORY_OPENABLE)
          type = mimeType
          putExtra(Intent.EXTRA_TITLE, fileName)
        }

        try {
          @Suppress("DEPRECATION")
          startActivityForResult(intent, CREATE_DOCUMENT_REQUEST_CODE)
        } catch (_: ActivityNotFoundException) {
          pendingExportResult = null
          preservedExportResult = null
          pendingExportFile = null
          result.error(
            "NO_DOCUMENT_PROVIDER",
            "No system file picker is available on this device.",
            null,
          )
        }
      }

    MethodChannel(flutterEngine.dartExecutor.binaryMessenger, FILE_IMPORT_CHANNEL)
      .setMethodCallHandler { call, result ->
        if (call.method != "pickImportFile") {
          result.notImplemented()
          return@setMethodCallHandler
        }

        val destinationPath = call.argument<String>("destinationPath")?.trim()
        if (destinationPath.isNullOrEmpty()) {
          result.error(
            "INVALID_ARGS",
            "Import destination path is required.",
            null,
          )
          return@setMethodCallHandler
        }

        val destinationFile = File(destinationPath)
        val parentDir = destinationFile.parentFile
        if (parentDir == null || !parentDir.exists() || !parentDir.isDirectory) {
          result.error(
            "INVALID_ARGS",
            "Import destination directory does not exist.",
            null,
          )
          return@setMethodCallHandler
        }

        if (pendingImportResult != null || preservedImportResult != null) {
          result.error(
            "IMPORT_IN_PROGRESS",
            "An import file picker is already active.",
            null,
          )
          return@setMethodCallHandler
        }

        pendingImportResult = result
        pendingImportFile = destinationFile

        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
          addCategory(Intent.CATEGORY_OPENABLE)
          type = "*/*"
        }

        try {
          @Suppress("DEPRECATION")
          startActivityForResult(intent, OPEN_DOCUMENT_REQUEST_CODE)
        } catch (_: ActivityNotFoundException) {
          pendingImportResult = null
          preservedImportResult = null
          pendingImportFile = null
          result.error(
            "NO_DOCUMENT_PROVIDER",
            "No system file picker is available on this device.",
            null,
          )
        }
      }
  }

  @Suppress("DEPRECATION")
  override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
    if (backupPlatformChannels?.handleActivityResult(requestCode, resultCode, data) == true) {
      return
    }
    if (requestCode == OPEN_DOCUMENT_REQUEST_CODE) {
      handleImportActivityResult(resultCode, data)
      return
    }
    if (requestCode != CREATE_DOCUMENT_REQUEST_CODE) {
      super.onActivityResult(requestCode, resultCode, data)
      return
    }

    val result = pendingExportResult ?: preservedExportResult
    val sourceFile = pendingExportFile
    pendingExportResult = null
    preservedExportResult = null
    pendingExportFile = null

    if (result == null && sourceFile == null) {
      return
    }

    val destinationUri = data?.data
    if (resultCode != Activity.RESULT_OK || destinationUri == null) {
      if (result == null) {
        sourceFile?.delete()
      } else {
        result.success(false)
      }
      return
    }

    if (sourceFile == null || !sourceFile.exists() || !sourceFile.isFile) {
      result?.error("FILE_NOT_FOUND", "Export file does not exist.", null)
      return
    }

    Thread {
      try {
        val outputStream = contentResolver.openOutputStream(destinationUri)
          ?: throw IllegalStateException("Could not open selected destination.")
        outputStream.use { output ->
          sourceFile.inputStream().use { input ->
            if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.Q) {
              android.os.FileUtils.copy(input, output)
            } else {
              input.copyTo(output, 256 * 1024)
            }
          }
          output.flush()
        }
        if (result == null) {
          sourceFile.delete()
        } else {
          runOnUiThread { result.success(true) }
        }
      } catch (e: Exception) {
        val deleted = runCatching {
          DocumentsContract.deleteDocument(contentResolver, destinationUri)
        }.getOrDefault(false)
        if (!deleted) {
          runCatching { contentResolver.delete(destinationUri, null, null) }
        }
        if (result == null) {
          sourceFile.delete()
        } else {
          runOnUiThread {
            result.error(
              "SAVE_EXPORT_FAILED",
              e.message ?: "Failed to save export file.",
              null,
            )
          }
        }
      }
    }.start()
  }

  private fun handleImportActivityResult(resultCode: Int, data: Intent?) {
    val result = pendingImportResult ?: preservedImportResult
    val destinationFile = pendingImportFile
    pendingImportResult = null
    preservedImportResult = null
    pendingImportFile = null

    if (result == null) {
      destinationFile?.delete()
      return
    }

    val sourceUri = data?.data
    if (resultCode != Activity.RESULT_OK || sourceUri == null) {
      destinationFile?.delete()
      result.success(false)
      return
    }

    if (destinationFile == null) {
      result.error("INVALID_ARGS", "Import destination path is missing.", null)
      return
    }

    Thread {
      try {
        var displayName: String? = null
        var reportedSize: Long? = null
        try {
          contentResolver.query(
            sourceUri,
            arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE),
            null,
            null,
            null,
          )?.use { cursor ->
            if (cursor.moveToFirst()) {
              val nameIdx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
              if (nameIdx >= 0) {
                displayName = cursor.getString(nameIdx)
              }
              val sizeIdx = cursor.getColumnIndex(OpenableColumns.SIZE)
              if (sizeIdx >= 0 && !cursor.isNull(sizeIdx)) {
                reportedSize = cursor.getLong(sizeIdx)
              }
            }
          }
        } catch (_: Exception) {
          // Fall back to URI path segment if provider rejects projection.
        }
        val resolvedName =
          displayName?.trim()?.takeIf { it.isNotEmpty() }
            ?: sourceUri.lastPathSegment?.substringAfterLast('/')?.takeIf { it.isNotEmpty() }
            ?: destinationFile.name
        val maxBytesForFormat =
          if (resolvedName.lowercase(Locale.ROOT).endsWith(".db")) {
            MAX_SQLITE_IMPORT_BYTES
          } else {
            MAX_IMPORT_BYTES
          }
        if (reportedSize != null && reportedSize!! > maxBytesForFormat) {
          throw ImportSizeLimitException()
        }

        val inputStream = contentResolver.openInputStream(sourceUri)
          ?: throw IllegalStateException("Could not open selected import file.")
        inputStream.use { input ->
          destinationFile.outputStream().use { output ->
            val buffer = ByteArray(256 * 1024)
            var totalRead = 0L
            while (true) {
              val read = input.read(buffer)
              if (read == -1) break
              totalRead += read
              if (totalRead > maxBytesForFormat) {
                throw ImportSizeLimitException()
              }
              output.write(buffer, 0, read)
            }
            output.flush()
          }
        }
        runOnUiThread { result.success(resolvedName) }
      } catch (e: Exception) {
        destinationFile.delete()
        val errorCode =
          if (e is ImportSizeLimitException) "IMPORT_FILE_TOO_LARGE" else "PICK_IMPORT_FAILED"
        runOnUiThread {
          result.error(
            errorCode,
            e.message ?: "Failed to read selected import file.",
            null,
          )
        }
      }
    }.start()
  }

  private class ImportSizeLimitException :
    IllegalStateException("Import file exceeds maximum supported size.")

  companion object {
    private const val FILE_EXPORT_CHANNEL = "myfitnesstale/file_export"
    private const val FILE_IMPORT_CHANNEL = "myfitnesstale/file_import"
    private const val CREATE_DOCUMENT_REQUEST_CODE = 4201
    private const val OPEN_DOCUMENT_REQUEST_CODE = 4202
    private const val MAX_IMPORT_BYTES = 50L * 1024L * 1024L
    private const val MAX_SQLITE_IMPORT_BYTES = 100L * 1024L * 1024L
    private const val KEY_PENDING_EXPORT_FILE = "pending_export_file"
    private const val KEY_HAS_PRESERVED_RESULT = "has_preserved_export_result"
    private const val KEY_PENDING_IMPORT_FILE = "pending_import_file"
    private const val KEY_HAS_PRESERVED_IMPORT_RESULT = "has_preserved_import_result"
    private var preservedExportResult: MethodChannel.Result? = null
    private var preservedImportResult: MethodChannel.Result? = null
  }
}
