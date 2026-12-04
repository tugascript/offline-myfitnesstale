package com.example.myfitnesstale

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
  private var pendingExportResult: MethodChannel.Result? = null
  private var pendingExportFile: File? = null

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

        if (pendingExportResult != null) {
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

    val result = pendingExportResult
    val sourceFile = pendingExportFile
    pendingExportResult = null
    pendingExportFile = null

    if (result == null) {
      return
    }

    val destinationUri = data?.data
    if (resultCode != Activity.RESULT_OK || destinationUri == null || sourceFile == null) {
      result.success(false)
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
        runOnUiThread { result.success(true) }
      } catch (e: Exception) {
        runOnUiThread {
          result.error(
            "SAVE_EXPORT_FAILED",
            e.message ?: "Failed to save export file.",
            null,
          )
        }
      }
    }.start()
  }

  companion object {
    private const val FILE_EXPORT_CHANNEL = "myfitnesstale/file_export"
    private const val CREATE_DOCUMENT_REQUEST_CODE = 4201
  }
}
