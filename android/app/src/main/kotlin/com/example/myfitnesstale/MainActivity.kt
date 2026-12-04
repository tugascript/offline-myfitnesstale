package com.example.myfitnesstale

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.os.Bundle
import android.provider.DocumentsContract
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
  private var pendingExportResult: MethodChannel.Result? = null
  private var pendingExportFile: File? = null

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
  }

  override fun onDestroy() {
    val result = pendingExportResult
    pendingExportResult = null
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
    } else if (shouldDestroyEngineWithHost()) {
      preservedExportResult = null
      pendingExportFile = null
    } else {
      if (result != null) {
        preservedExportResult = result
      }
      pendingExportFile = null
    }
    super.onDestroy()
  }

  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)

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
  }

  @Suppress("DEPRECATION")
  override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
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
            input.copyTo(output)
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

  companion object {
    private const val FILE_EXPORT_CHANNEL = "myfitnesstale/file_export"
    private const val CREATE_DOCUMENT_REQUEST_CODE = 4201
    private const val KEY_PENDING_EXPORT_FILE = "pending_export_file"
    private const val KEY_HAS_PRESERVED_RESULT = "has_preserved_export_result"
    private var preservedExportResult: MethodChannel.Result? = null
  }
}
