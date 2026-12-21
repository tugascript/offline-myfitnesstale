package com.example.myfitnesstale

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.database.Cursor
import android.net.Uri
import android.os.Build
import android.os.FileUtils
import android.provider.DocumentsContract
import androidx.documentfile.provider.DocumentFile
import androidx.work.BackoffPolicy
import androidx.work.Constraints
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.NetworkType
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import com.google.android.gms.auth.GoogleAuthUtil
import com.google.android.gms.auth.api.identity.AuthorizationRequest
import com.google.android.gms.auth.api.identity.Identity
import com.google.android.gms.common.api.Scope
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.util.PathUtils
import java.io.File
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicReference
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

object BackupExecutionLock {
  private val holder = AtomicReference<Any?>(null)

  fun tryAcquire(owner: Any): Boolean = holder.compareAndSet(null, owner)

  fun release(owner: Any) {
    holder.compareAndSet(owner, null)
  }
}

class BackupPlatformChannels(
  private val appContext: Context,
  private val activityProvider: (() -> Activity?)? = null,
) {
  private class ChannelError(val code: String, override val message: String) : Exception(message)

  private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
  private val schedulerDispatcher = Dispatchers.IO.limitedParallelism(1)

  private var pendingDriveAuthResult: MethodChannel.Result? = null
  private var pendingFolderPickResult: MethodChannel.Result? = null
  private var lastAccessToken: String? = null

  fun register(messenger: BinaryMessenger) {
    bind(messenger, EXECUTION_LOCK_CHANNEL) { call, result ->
      when (call.method) {
        "tryAcquire" -> result.success(BackupExecutionLock.tryAcquire(this))
        "release" -> {
          BackupExecutionLock.release(this)
          result.success(null)
        }
        else -> result.notImplemented()
      }
    }
    bind(messenger, GOOGLE_DRIVE_AUTH_CHANNEL) { call, result ->
      when (call.method) {
        "authorize" -> authorizeGoogleDrive(call, result)
        "clearToken" -> clearGoogleDriveToken(call, result)
        else -> result.notImplemented()
      }
    }
    bind(messenger, LOCAL_FOLDER_CHANNEL) { call, result ->
      when (call.method) {
        "pickFolder" -> pickLocalFolder(result)
        "isFolderAccessible" -> isLocalFolderAccessible(call, result)
        "writeFile" -> writeLocalFolderFile(call, result)
        "listFiles" -> listLocalFolderFiles(call, result)
        "deleteFiles" -> deleteLocalFolderFiles(call, result)
        "releaseFolder" -> releaseLocalFolder(call, result)
        else -> result.notImplemented()
      }
    }
    bind(messenger, BACKUP_SCHEDULER_CHANNEL, ::handleSchedulerCall)
  }

  private fun bind(
    messenger: BinaryMessenger,
    name: String,
    handler: (MethodCall, MethodChannel.Result) -> Unit,
  ) = MethodChannel(messenger, name).setMethodCallHandler(handler)

  fun dispose() {
    scope.cancel()
    BackupExecutionLock.release(this)
  }

  private fun activeActivity(): Activity? =
    activityProvider?.invoke()?.takeUnless { it.isFinishing || it.isDestroyed }

  private fun runIo(
    result: MethodChannel.Result,
    fallbackCode: String,
    fallbackMessage: String,
    block: () -> Any?,
  ) {
    scope.launch {
      try {
        val value = block()
        withContext(Dispatchers.Main) { result.success(value) }
      } catch (e: CancellationException) {
        throw e
      } catch (e: ChannelError) {
        withContext(Dispatchers.Main) { result.error(e.code, e.message, null) }
      } catch (e: Exception) {
        withContext(Dispatchers.Main) {
          result.error(fallbackCode, e.localizedMessage ?: fallbackMessage, null)
        }
      }
    }
  }

  fun handleActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
    return when (requestCode) {
      GOOGLE_DRIVE_AUTH_REQUEST_CODE -> {
        handleGoogleDriveAuthResult(resultCode, data)
        true
      }
      PICK_FOLDER_REQUEST_CODE -> {
        handleFolderPickResult(resultCode, data)
        true
      }
      else -> false
    }
  }

  private fun completeToken(result: MethodChannel.Result, token: String?, cancelled: Boolean) {
    if (!token.isNullOrEmpty()) {
      lastAccessToken = token
      result.success(mapOf("accessToken" to token, "authRequired" to false))
    } else {
      result.success(
        if (cancelled) mapOf("cancelled" to true, "authRequired" to true)
        else mapOf("authRequired" to true),
      )
    }
  }

  private fun handleGoogleDriveAuthResult(resultCode: Int, data: Intent?) {
    val result = pendingDriveAuthResult ?: return
    pendingDriveAuthResult = null
    if (resultCode != Activity.RESULT_OK || data == null) {
      result.success(mapOf("cancelled" to true, "authRequired" to true))
      return
    }
    try {
      val authResult = Identity.getAuthorizationClient(appContext)
        .getAuthorizationResultFromIntent(data)
      completeToken(result, authResult.accessToken, cancelled = false)
    } catch (e: Exception) {
      result.error(
        "GOOGLE_DRIVE_AUTH_FAILED",
        e.localizedMessage ?: "Failed to authorize Google Drive access.",
        null,
      )
    }
  }

  private fun handleFolderPickResult(resultCode: Int, data: Intent?) {
    val result = pendingFolderPickResult ?: return
    pendingFolderPickResult = null
    val treeUri = data?.data
    if (resultCode != Activity.RESULT_OK || treeUri == null) {
      result.success(null)
      return
    }
    runIo(result, "PICK_FOLDER_FAILED", "Failed to persist selected folder permissions.") {
      val flags = Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
      appContext.contentResolver.takePersistableUriPermission(treeUri, flags)
      val label = DocumentFile.fromTreeUri(appContext, treeUri)?.name
        ?.takeIf { it.isNotBlank() } ?: "Selected folder"
      mapOf("uri" to treeUri.toString(), "displayName" to label)
    }
  }

  fun cancelPendingResults() {
    pendingDriveAuthResult?.error(
      "AUTH_INTERRUPTED",
      "Activity was destroyed before authorization completed.",
      null,
    )
    pendingDriveAuthResult = null
    pendingFolderPickResult?.error(
      "PICK_FOLDER_INTERRUPTED",
      "Activity was destroyed before folder selection completed.",
      null,
    )
    pendingFolderPickResult = null
  }

  private fun authorizeGoogleDrive(call: MethodCall, result: MethodChannel.Result) {
    val interactive = call.argument<Boolean>("interactive") ?: false
    val authRequest = AuthorizationRequest.Builder()
      .setRequestedScopes(listOf(Scope(DRIVE_FILE_SCOPE)))
      .build()

    Identity.getAuthorizationClient(appContext)
      .authorize(authRequest)
      .addOnSuccessListener { authResult ->
        if (authResult.hasResolution()) {
          val pendingIntent = authResult.pendingIntent
          val activity = activeActivity()
          if (!interactive || activity == null || pendingIntent == null) {
            result.success(mapOf("authRequired" to true))
            return@addOnSuccessListener
          }
          if (pendingDriveAuthResult != null) {
            result.error(
              "AUTH_IN_PROGRESS",
              "Google Drive authorization is already in progress.",
              null,
            )
            return@addOnSuccessListener
          }
          pendingDriveAuthResult = result
          try {
            @Suppress("DEPRECATION")
            activity.startIntentSenderForResult(
              pendingIntent.intentSender,
              GOOGLE_DRIVE_AUTH_REQUEST_CODE,
              null,
              0,
              0,
              0,
            )
          } catch (e: Exception) {
            pendingDriveAuthResult = null
            result.error(
              "GOOGLE_DRIVE_AUTH_FAILED",
              e.localizedMessage ?: "Failed to launch Google Drive consent.",
              null,
            )
          }
          return@addOnSuccessListener
        }
        completeToken(result, authResult.accessToken, cancelled = false)
      }
      .addOnFailureListener { e ->
        result.error(
          "GOOGLE_DRIVE_AUTH_FAILED",
          e.localizedMessage ?: "Failed to authorize Google Drive.",
          null,
        )
      }
  }

  private fun clearGoogleDriveToken(call: MethodCall, result: MethodChannel.Result) {
    val token = call.argument<String>("accessToken")?.takeIf { it.isNotBlank() } ?: lastAccessToken
    lastAccessToken = null
    if (token.isNullOrEmpty()) {
      result.success(null)
      return
    }
    runIo(result, "GOOGLE_DRIVE_AUTH_FAILED", "Failed to clear token") {
      @Suppress("DEPRECATION")
      runCatching { GoogleAuthUtil.clearToken(appContext, token) }
      null
    }
  }

  private fun pickLocalFolder(result: MethodChannel.Result) {
    val activity = activeActivity() ?: run {
      result.error("NO_ACTIVITY", "Folder picker requires an active foreground screen.", null)
      return
    }
    if (pendingFolderPickResult != null) {
      result.error("PICK_IN_PROGRESS", "A folder picker dialog is already active.", null)
      return
    }
    pendingFolderPickResult = result
    val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE)
    try {
      @Suppress("DEPRECATION")
      activity.startActivityForResult(intent, PICK_FOLDER_REQUEST_CODE)
    } catch (_: ActivityNotFoundException) {
      pendingFolderPickResult = null
      result.error("NO_DOCUMENT_PROVIDER", "No system folder picker is available.", null)
    }
  }

  private fun resolveAccessibleTreeUri(treeUriStr: String?, requireWrite: Boolean): Uri? {
    if (treeUriStr.isNullOrBlank()) return null
    val treeUri = Uri.parse(treeUriStr)
    val hasPerm = appContext.contentResolver.persistedUriPermissions.any {
      it.uri == treeUri && it.isReadPermission && (!requireWrite || it.isWritePermission)
    }
    if (!hasPerm) return null

    val treeDocId = DocumentsContract.getTreeDocumentId(treeUri)
    val treeDocUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, treeDocId)
    val projection = arrayOf(
      DocumentsContract.Document.COLUMN_MIME_TYPE,
      DocumentsContract.Document.COLUMN_FLAGS,
    )
    return runCatching {
      appContext.contentResolver.query(treeDocUri, projection, null, null, null)?.use { c ->
        if (!c.moveToFirst()) return@use null
        val mime = c.str(DocumentsContract.Document.COLUMN_MIME_TYPE)
        if (mime != DocumentsContract.Document.MIME_TYPE_DIR) return@use null
        if (requireWrite) {
          val flags = c.lng(DocumentsContract.Document.COLUMN_FLAGS).toInt()
          if ((flags and DocumentsContract.Document.FLAG_DIR_SUPPORTS_CREATE) == 0) {
            return@use null
          }
        }
        treeUri
      }
    }.getOrNull()
  }

  private fun isLocalFolderAccessible(call: MethodCall, result: MethodChannel.Result) {
    val treeUriStr = call.argument<String>("treeUri")?.trim()
    if (treeUriStr.isNullOrEmpty()) {
      result.success(false)
      return
    }
    runIo(result, "FOLDER_ACCESS_LOST", "Failed to check folder access") {
      runCatching { resolveAccessibleTreeUri(treeUriStr, requireWrite = true) != null }
        .getOrDefault(false)
    }
  }

  private fun resolveAllowedExportSource(sourcePath: String): File {
    val exportsDir = File(PathUtils.getDataDirectory(appContext), "exports").canonicalFile
    val sourceFile = File(sourcePath).canonicalFile
    val exportsPrefix = exportsDir.path.trimEnd(File.separatorChar) + File.separatorChar
    if (!sourceFile.path.startsWith(exportsPrefix)) {
      throw ChannelError("INVALID_ARGS", "Source path is outside exports directory.")
    }
    if (!sourceFile.exists() || !sourceFile.isFile) {
      throw ChannelError("FILE_NOT_FOUND", "Source backup file not found.")
    }
    return sourceFile
  }

  private fun writeLocalFolderFile(call: MethodCall, result: MethodChannel.Result) {
    val treeUriStr = call.argument<String>("treeUri")?.trim()
    val sourcePath = call.argument<String>("sourcePath")?.trim()
    val fileName = call.argument<String>("fileName")?.trim()
    if (treeUriStr.isNullOrEmpty() || sourcePath.isNullOrEmpty() || fileName.isNullOrEmpty()) {
      result.error("INVALID_ARGS", "treeUri, sourcePath, and fileName are required.", null)
      return
    }
    if (!isManagedBackupFileName(fileName)) {
      result.error("INVALID_ARGS", "Invalid backup file name.", null)
      return
    }

    runIo(result, "WRITE_FAILED", "Failed to write backup to folder.") {
      val sourceFile = resolveAllowedExportSource(sourcePath)
      val treeUri = resolveAccessibleTreeUri(treeUriStr, requireWrite = true)
        ?: throw ChannelError("FOLDER_ACCESS_LOST", "Backup folder is no longer accessible.")
      val parentDocId = DocumentsContract.getTreeDocumentId(treeUri)
      val parentDocUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, parentDocId)

      val partialName = ".$fileName.partial"
      var targetUri = try {
        DocumentsContract.createDocument(
          appContext.contentResolver,
          parentDocUri,
          "application/octet-stream",
          partialName,
        )
      } catch (_: SecurityException) {
        throw ChannelError("FOLDER_ACCESS_LOST", "Backup folder is no longer accessible.")
      } ?: throw IllegalStateException("Failed to create backup file in selected folder.")

      var resolvedName = fileName
      try {
        val out = appContext.contentResolver.openOutputStream(targetUri)
          ?: throw IllegalStateException("Failed to open output stream for selected folder.")
        out.use { outputStream ->
          sourceFile.inputStream().use { inputStream ->
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
              FileUtils.copy(inputStream, outputStream)
            } else {
              inputStream.copyTo(outputStream, COPY_BUFFER_BYTES)
            }
          }
          outputStream.flush()
        }

        val renamed = try {
          DocumentsContract.renameDocument(appContext.contentResolver, targetUri, fileName)
        } catch (_: UnsupportedOperationException) {
          null
        }
        if (renamed != null) {
          targetUri = renamed
          val finalName = queryDisplayName(targetUri)
          if (finalName == "$fileName.bin") {
            val fixed = runCatching {
              DocumentsContract.renameDocument(appContext.contentResolver, targetUri, fileName)
            }.getOrNull()
            if (fixed != null) {
              targetUri = fixed
              resolvedName = queryDisplayName(targetUri) ?: fileName
            } else {
              resolvedName = finalName
            }
          } else if (finalName != null) {
            resolvedName = finalName
          }
        } else {
          // Provider does not support rename: fall back to direct final filename write.
          val directUri = try {
            DocumentsContract.createDocument(
              appContext.contentResolver,
              parentDocUri,
              "application/octet-stream",
              fileName,
            )
          } catch (_: SecurityException) {
            throw ChannelError("FOLDER_ACCESS_LOST", "Backup folder is no longer accessible.")
          } ?: throw IllegalStateException("Failed to create backup file in selected folder.")
          val previousTemp = targetUri
          targetUri = directUri
          runCatching { DocumentsContract.deleteDocument(appContext.contentResolver, previousTemp) }
          val directOut = appContext.contentResolver.openOutputStream(targetUri)
            ?: throw IllegalStateException("Failed to open output stream for selected folder.")
          directOut.use { outputStream ->
            sourceFile.inputStream().use { inputStream ->
              if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                FileUtils.copy(inputStream, outputStream)
              } else {
                inputStream.copyTo(outputStream, COPY_BUFFER_BYTES)
              }
            }
            outputStream.flush()
          }
          resolvedName = queryDisplayName(targetUri) ?: fileName
        }
      } catch (e: SecurityException) {
        runCatching { DocumentsContract.deleteDocument(appContext.contentResolver, targetUri) }
        throw ChannelError("FOLDER_ACCESS_LOST", "Backup folder is no longer accessible.")
      } catch (e: Exception) {
        runCatching { DocumentsContract.deleteDocument(appContext.contentResolver, targetUri) }
        throw e
      }

      mapOf(
        "id" to targetUri.toString(),
        "fileName" to resolvedName,
        "sizeBytes" to sourceFile.length(),
      )
    }
  }

  private fun queryDisplayName(uri: Uri): String? =
    appContext.contentResolver.query(
      uri,
      arrayOf(DocumentsContract.Document.COLUMN_DISPLAY_NAME),
      null,
      null,
      null,
    )?.use { c -> if (c.moveToFirst()) c.str(DocumentsContract.Document.COLUMN_DISPLAY_NAME) else null }

  private fun listLocalFolderFiles(call: MethodCall, result: MethodChannel.Result) {
    val treeUriStr = call.argument<String>("treeUri")?.trim()
    if (treeUriStr.isNullOrEmpty()) {
      result.error("FOLDER_ACCESS_LOST", "Backup folder URI is missing.", null)
      return
    }
    runIo(result, "FOLDER_ACCESS_LOST", "Failed to list folder.") {
      val treeUri = resolveAccessibleTreeUri(treeUriStr, requireWrite = false)
        ?: throw ChannelError("FOLDER_ACCESS_LOST", "Backup folder is no longer accessible.")
      val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(
        treeUri,
        DocumentsContract.getTreeDocumentId(treeUri),
      )
      val projection = arrayOf(
        DocumentsContract.Document.COLUMN_DOCUMENT_ID,
        DocumentsContract.Document.COLUMN_DISPLAY_NAME,
        DocumentsContract.Document.COLUMN_MIME_TYPE,
        DocumentsContract.Document.COLUMN_SIZE,
        DocumentsContract.Document.COLUMN_LAST_MODIFIED,
      )
      val entries = mutableListOf<Map<String, Any>>()
      appContext.contentResolver.query(childrenUri, projection, null, null, null)?.use { cursor ->
        while (cursor.moveToNext()) {
          val docId = cursor.str(DocumentsContract.Document.COLUMN_DOCUMENT_ID)
          val name = cursor.str(DocumentsContract.Document.COLUMN_DISPLAY_NAME)
          val mime = cursor.str(DocumentsContract.Document.COLUMN_MIME_TYPE)
          if (docId.isNullOrEmpty() || name.isNullOrEmpty()) continue
          if (mime == DocumentsContract.Document.MIME_TYPE_DIR) continue
          if (!isManagedBackupFileName(name)) continue
          entries.add(
            mapOf(
              "id" to DocumentsContract.buildDocumentUriUsingTree(treeUri, docId).toString(),
              "fileName" to name,
              "sizeBytes" to cursor.lng(DocumentsContract.Document.COLUMN_SIZE),
              "modifiedAtMs" to cursor.lng(DocumentsContract.Document.COLUMN_LAST_MODIFIED),
            ),
          )
        }
      }
      entries.sortWith(
        compareByDescending<Map<String, Any>> { (it["modifiedAtMs"] as? Long) ?: 0L }
          .thenByDescending { (it["fileName"] as? String) ?: "" },
      )
      entries
    }
  }

  private fun deleteLocalFolderFiles(call: MethodCall, result: MethodChannel.Result) {
    val treeUriStr = call.argument<String>("treeUri")?.trim()
    val fileUris = call.argument<List<String>>("fileUris")
    if (treeUriStr.isNullOrEmpty() || fileUris.isNullOrEmpty()) {
      result.success(null)
      return
    }
    deleteTreeFileUris(treeUriStr, fileUris, result)
  }

  private fun deleteTreeFileUris(
    treeUriStr: String,
    fileUriStrs: List<String>,
    result: MethodChannel.Result,
  ) {
    runIo(result, "FOLDER_ACCESS_LOST", "Failed to delete backup files.") {
      val treeUri = resolveAccessibleTreeUri(treeUriStr, requireWrite = true) ?: return@runIo null
      val expectedAuthority = treeUri.authority
      val expectedTreeId = DocumentsContract.getTreeDocumentId(treeUri)
      for (uriStr in fileUriStrs) {
        runCatching {
          val fileUri = Uri.parse(uriStr)
          if (fileUri.authority != expectedAuthority ||
            DocumentsContract.getTreeDocumentId(fileUri) != expectedTreeId
          ) {
            return@runCatching
          }
          val name = queryDisplayName(fileUri)
          if (name != null && isManagedBackupFileName(name)) {
            DocumentsContract.deleteDocument(appContext.contentResolver, fileUri)
          }
        }
      }
      null
    }
  }

  private fun runSchedulerIo(
    result: MethodChannel.Result,
    fallbackMessage: String,
    block: () -> Unit,
  ) {
    scope.launch(schedulerDispatcher) {
      try {
        block()
        withContext(Dispatchers.Main) { result.success(null) }
      } catch (e: CancellationException) {
        throw e
      } catch (e: Exception) {
        withContext(Dispatchers.Main) {
          result.error("SCHEDULE_FAILED", e.localizedMessage ?: fallbackMessage, null)
        }
      }
    }
  }

  private fun releaseLocalFolder(call: MethodCall, result: MethodChannel.Result) {
    val treeUriStr = call.argument<String>("treeUri")?.trim()
    if (treeUriStr.isNullOrEmpty()) {
      result.success(null)
      return
    }
    runIo(result, "RELEASE_FAILED", "Failed to release folder access.") {
      runCatching {
        appContext.contentResolver.releasePersistableUriPermission(
          Uri.parse(treeUriStr),
          Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION,
        )
      }
      null
    }
  }

  private fun handleSchedulerCall(call: MethodCall, result: MethodChannel.Result) {
    when (call.method) {
      "syncSchedule" -> {
        val enabled = call.argument<Boolean>("enabled") ?: false
        val intervalHours = (call.argument<Int>("intervalHours") ?: 24).coerceAtLeast(1)
        val intervalSeconds = (call.argument<Int>("intervalSeconds") ?: (intervalHours * 3600))
          .coerceAtLeast(60)
          .toLong()
        val requiresNetwork = call.argument<Boolean>("requiresNetwork") ?: true
        val requiresUnmetered = call.argument<Boolean>("requiresUnmetered") ?: true
        val lastCompletedAt = call.argument<Number>("lastCompletedAt")?.toLong()
        runSchedulerIo(result, "Failed to sync backup schedule.") {
          val prefs = appContext.getSharedPreferences(SCHEDULE_PREFS_NAME, Context.MODE_PRIVATE)
          prefs.edit().apply {
            putBoolean(PREF_ENABLED, enabled)
            putLong(PREF_INTERVAL_SECONDS, intervalSeconds)
            if (enabled && lastCompletedAt != null && lastCompletedAt > 0L) {
              putLong(PREF_LAST_COMPLETED_AT, lastCompletedAt)
            } else {
              remove(PREF_LAST_COMPLETED_AT)
            }
          }.apply()
          val workManager = WorkManager.getInstance(appContext)
          if (!enabled) {
            workManager.cancelUniqueWork(UNIQUE_WORK_NAME)
            return@runSchedulerIo
          }
          val networkType = when {
            !requiresNetwork -> NetworkType.NOT_REQUIRED
            requiresUnmetered -> NetworkType.UNMETERED
            else -> NetworkType.CONNECTED
          }
          val constraints = Constraints.Builder()
            .setRequiredNetworkType(networkType)
            .setRequiresBatteryNotLow(true)
            .setRequiresStorageNotLow(true)
            .build()
          val periodMinutes = maxOf(15L, (intervalSeconds / 6L) / 60L)
          val request = PeriodicWorkRequestBuilder<ScheduledBackupWorker>(
            periodMinutes,
            TimeUnit.MINUTES,
          )
            .setConstraints(constraints)
            .setBackoffCriteria(BackoffPolicy.EXPONENTIAL, 15, TimeUnit.MINUTES)
            .build()
          workManager.enqueueUniquePeriodicWork(
            UNIQUE_WORK_NAME,
            ExistingPeriodicWorkPolicy.UPDATE,
            request,
          )
        }
      }
      "recordLastCompletedAt" -> {
        val completedAt = call.argument<Number>("lastCompletedAt")?.toLong() ?: 0L
        if (completedAt > 0L) {
          runSchedulerIo(result, "Failed to record last completed backup timestamp.") {
            val prefs = appContext.getSharedPreferences(SCHEDULE_PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit().putLong(PREF_LAST_COMPLETED_AT, completedAt).apply()
          }
        } else {
          result.success(null)
        }
      }
      "cancelSchedule" -> {
        runSchedulerIo(result, "Failed to cancel backup schedule.") {
          val prefs = appContext.getSharedPreferences(SCHEDULE_PREFS_NAME, Context.MODE_PRIVATE)
          prefs.edit()
            .putBoolean(PREF_ENABLED, false)
            .remove(PREF_LAST_COMPLETED_AT)
            .apply()
          WorkManager.getInstance(appContext).cancelUniqueWork(UNIQUE_WORK_NAME)
        }
      }
      else -> result.notImplemented()
    }
  }

  private fun Cursor.str(column: String): String? {
    val idx = getColumnIndex(column)
    return if (idx >= 0 && !isNull(idx)) getString(idx) else null
  }

  private fun Cursor.lng(column: String): Long {
    val idx = getColumnIndex(column)
    return if (idx >= 0 && !isNull(idx)) getLong(idx) else 0L
  }

  companion object {
    const val EXECUTION_LOCK_CHANNEL = "myfitnesstale/backup_execution_lock"
    const val GOOGLE_DRIVE_AUTH_CHANNEL = "myfitnesstale/google_drive_auth"
    const val LOCAL_FOLDER_CHANNEL = "myfitnesstale/local_folder_backup"
    const val BACKUP_SCHEDULER_CHANNEL = "myfitnesstale/backup_scheduler"
    const val UNIQUE_WORK_NAME = "mft_scheduled_backup"
    const val SCHEDULE_PREFS_NAME = "mft_backup_schedule_prefs"
    const val PREF_ENABLED = "enabled"
    const val PREF_INTERVAL_SECONDS = "interval_seconds"
    const val PREF_LAST_COMPLETED_AT = "last_completed_at"

    private const val DRIVE_FILE_SCOPE = "https://www.googleapis.com/auth/drive.file"
    private const val GOOGLE_DRIVE_AUTH_REQUEST_CODE = 4203
    private const val PICK_FOLDER_REQUEST_CODE = 4204
    private const val COPY_BUFFER_BYTES = 128 * 1024

    fun isManagedBackupFileName(name: String): Boolean {
      if (name.isEmpty() || name.contains('/') || name.contains('\\') || name.contains("..")) {
        return false
      }
      return name.startsWith("my_fitness_tale_backup_") &&
        (name.endsWith(".emftbackup") || name.endsWith(".umftbackup"))
    }
  }
}
