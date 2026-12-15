package com.example.myfitnesstale

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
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
import java.io.File
import java.lang.ref.WeakReference
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean

object BackupExecutionLock {
  private val locked = AtomicBoolean(false)

  fun tryAcquire(): Boolean = locked.compareAndSet(false, true)

  fun release() {
    locked.set(false)
  }
}

class BackupPlatformChannels(
  private val appContext: Context,
  activityProvider: (() -> Activity?)? = null,
) {
  private val mainHandler = Handler(Looper.getMainLooper())
  private val ioExecutor = Executors.newSingleThreadExecutor()
  private val activityProviderRef = activityProvider

  private var pendingDriveAuthResult: MethodChannel.Result? = null
  private var pendingFolderPickResult: MethodChannel.Result? = null
  private var lastAccessToken: String? = null

  fun register(messenger: BinaryMessenger) {
    MethodChannel(messenger, EXECUTION_LOCK_CHANNEL).setMethodCallHandler { call, result ->
      when (call.method) {
        "tryAcquire" -> result.success(BackupExecutionLock.tryAcquire())
        "release" -> {
          BackupExecutionLock.release()
          result.success(null)
        }
        else -> result.notImplemented()
      }
    }

    MethodChannel(messenger, GOOGLE_DRIVE_AUTH_CHANNEL).setMethodCallHandler { call, result ->
      handleGoogleDriveAuthCall(call, result)
    }

    MethodChannel(messenger, LOCAL_FOLDER_CHANNEL).setMethodCallHandler { call, result ->
      handleLocalFolderCall(call, result)
    }

    MethodChannel(messenger, BACKUP_SCHEDULER_CHANNEL).setMethodCallHandler { call, result ->
      handleSchedulerCall(call, result)
    }
  }

  fun dispose() {
    ioExecutor.shutdown()
  }

  private fun activeActivity(): Activity? {
    val activity = activityProviderRef?.invoke() ?: return null
    val ref = WeakReference(activity).get() ?: return null
    if (ref.isFinishing || ref.isDestroyed) return null
    return ref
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

  private fun handleGoogleDriveAuthResult(resultCode: Int, data: Intent?) {
    val result = pendingDriveAuthResult
    pendingDriveAuthResult = null
    if (result == null) return
    if (resultCode != Activity.RESULT_OK || data == null) {
      result.success(mapOf("cancelled" to true, "authRequired" to true))
      return
    }
    try {
      val authResult = Identity.getAuthorizationClient(appContext)
        .getAuthorizationResultFromIntent(data)
      val token = authResult.accessToken
      if (!token.isNullOrEmpty()) {
        lastAccessToken = token
        result.success(mapOf("accessToken" to token, "authRequired" to false))
      } else {
        result.success(mapOf("cancelled" to true, "authRequired" to true))
      }
    } catch (e: Exception) {
      result.error(
        "GOOGLE_DRIVE_AUTH_FAILED",
        e.localizedMessage ?: "Failed to authorize Google Drive access.",
        null,
      )
    }
  }

  private fun handleFolderPickResult(resultCode: Int, data: Intent?) {
    val result = pendingFolderPickResult
    pendingFolderPickResult = null
    if (result == null) return
    val treeUri = data?.data
    if (resultCode != Activity.RESULT_OK || treeUri == null) {
      result.success(null)
      return
    }
    try {
      val takeFlags =
        Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
      appContext.contentResolver.takePersistableUriPermission(treeUri, takeFlags)
      val docTree = DocumentFile.fromTreeUri(appContext, treeUri)
      val label = docTree?.name?.takeIf { it.isNotBlank() } ?: "Selected folder"
      result.success(mapOf("uri" to treeUri.toString(), "displayName" to label))
    } catch (e: Exception) {
      result.error(
        "PICK_FOLDER_FAILED",
        e.localizedMessage ?: "Failed to persist selected folder permissions.",
        null,
      )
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

  private fun handleGoogleDriveAuthCall(call: MethodCall, result: MethodChannel.Result) {
    when (call.method) {
      "authorize" -> authorizeGoogleDrive(call, result)
      "clearToken" -> clearGoogleDriveToken(result)
      else -> result.notImplemented()
    }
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

        val token = authResult.accessToken
        if (token.isNullOrEmpty()) {
          result.success(mapOf("authRequired" to true))
        } else {
          lastAccessToken = token
          result.success(mapOf("accessToken" to token, "authRequired" to false))
        }
      }
      .addOnFailureListener { e ->
        result.error(
          "GOOGLE_DRIVE_AUTH_FAILED",
          e.localizedMessage ?: "Failed to authorize Google Drive.",
          null,
        )
      }
  }

  private fun clearGoogleDriveToken(result: MethodChannel.Result) {
    val token = lastAccessToken
    lastAccessToken = null
    if (token.isNullOrEmpty()) {
      result.success(null)
      return
    }
    ioExecutor.execute {
      runCatching { GoogleAuthUtil.clearToken(appContext, token) }
      mainHandler.post { result.success(null) }
    }
  }

  private fun handleLocalFolderCall(call: MethodCall, result: MethodChannel.Result) {
    when (call.method) {
      "pickFolder" -> pickLocalFolder(result)
      "isFolderAccessible" -> isLocalFolderAccessible(call, result)
      "writeFile" -> writeLocalFolderFile(call, result)
      "listFiles" -> listLocalFolderFiles(call, result)
      "deleteFile" -> deleteLocalFolderFile(call, result)
      else -> result.notImplemented()
    }
  }

  private fun pickLocalFolder(result: MethodChannel.Result) {
    val activity = activeActivity()
    if (activity == null) {
      result.error("NO_ACTIVITY", "Folder picker requires an active foreground screen.", null)
      return
    }
    if (pendingFolderPickResult != null) {
      result.error("PICK_IN_PROGRESS", "A folder picker dialog is already active.", null)
      return
    }
    pendingFolderPickResult = result
    val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
      addFlags(
        Intent.FLAG_GRANT_READ_URI_PERMISSION or
          Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
          Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION or
          Intent.FLAG_GRANT_PREFIX_URI_PERMISSION,
      )
    }
    try {
      @Suppress("DEPRECATION")
      activity.startActivityForResult(intent, PICK_FOLDER_REQUEST_CODE)
    } catch (_: ActivityNotFoundException) {
      pendingFolderPickResult = null
      result.error("NO_DOCUMENT_PROVIDER", "No system folder picker is available.", null)
    }
  }

  private fun resolveTreeDocument(treeUriStr: String?, requireWrite: Boolean): DocumentFile? {
    if (treeUriStr.isNullOrBlank()) return null
    val treeUri = Uri.parse(treeUriStr)
    val hasPerm = appContext.contentResolver.persistedUriPermissions.any {
      it.uri == treeUri && it.isReadPermission && (!requireWrite || it.isWritePermission)
    }
    if (!hasPerm) return null
    val docTree = DocumentFile.fromTreeUri(appContext, treeUri) ?: return null
    if (!docTree.exists() || !docTree.canRead() || (requireWrite && !docTree.canWrite())) {
      return null
    }
    return docTree
  }

  private fun isLocalFolderAccessible(call: MethodCall, result: MethodChannel.Result) {
    val treeUriStr = call.argument<String>("treeUri")?.trim()
    if (treeUriStr.isNullOrEmpty()) {
      result.success(false)
      return
    }
    ioExecutor.execute {
      val accessible = runCatching {
        resolveTreeDocument(treeUriStr, requireWrite = true) != null
      }.getOrDefault(false)
      mainHandler.post { result.success(accessible) }
    }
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
    ioExecutor.execute {
      var createdDoc: DocumentFile? = null
      try {
        val sourceFile = File(sourcePath)
        if (!sourceFile.exists() || !sourceFile.isFile) {
          mainHandler.post { result.error("FILE_NOT_FOUND", "Source backup file not found.", null) }
          return@execute
        }
        val docTree = resolveTreeDocument(treeUriStr, requireWrite = true)
        if (docTree == null) {
          mainHandler.post {
            result.error("FOLDER_ACCESS_LOST", "Backup folder is no longer accessible.", null)
          }
          return@execute
        }

        docTree.findFile(fileName)?.delete()
        val targetDoc = docTree.createFile("application/octet-stream", fileName)
          ?: throw IllegalStateException("Failed to create backup file in selected folder.")
        createdDoc = targetDoc
        val outputStream = appContext.contentResolver.openOutputStream(targetDoc.uri)
          ?: throw IllegalStateException("Failed to open output stream for selected folder.")
        outputStream.use { out ->
          sourceFile.inputStream().use { input ->
            input.copyTo(out)
          }
          out.flush()
        }
        val sizeBytes = sourceFile.length()
        mainHandler.post {
          result.success(
            mapOf(
              "id" to targetDoc.uri.toString(),
              "sizeBytes" to sizeBytes,
            ),
          )
        }
      } catch (e: Exception) {
        runCatching { createdDoc?.delete() }
        mainHandler.post {
          result.error(
            "WRITE_FAILED",
            e.localizedMessage ?: "Failed to write backup to folder.",
            null,
          )
        }
      }
    }
  }

  private fun listLocalFolderFiles(call: MethodCall, result: MethodChannel.Result) {
    val treeUriStr = call.argument<String>("treeUri")?.trim()
    if (treeUriStr.isNullOrEmpty()) {
      result.error("FOLDER_ACCESS_LOST", "Backup folder URI is missing.", null)
      return
    }
    ioExecutor.execute {
      try {
        val docTree = resolveTreeDocument(treeUriStr, requireWrite = false)
        if (docTree == null) {
          mainHandler.post {
            result.error("FOLDER_ACCESS_LOST", "Backup folder is no longer accessible.", null)
          }
          return@execute
        }
        val treeUri = Uri.parse(treeUriStr)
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
          val idIdx = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_DOCUMENT_ID)
          val nameIdx = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_DISPLAY_NAME)
          val mimeIdx = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_MIME_TYPE)
          val sizeIdx = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_SIZE)
          val modIdx = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_LAST_MODIFIED)
          while (cursor.moveToNext()) {
            val docId = if (idIdx >= 0) cursor.getString(idIdx) else null
            val name = if (nameIdx >= 0) cursor.getString(nameIdx) else null
            val mime = if (mimeIdx >= 0) cursor.getString(mimeIdx) else null
            if (docId.isNullOrEmpty() || name.isNullOrEmpty()) continue
            if (mime == DocumentsContract.Document.MIME_TYPE_DIR) continue
            if (!isManagedBackupFileName(name)) continue
            val docUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, docId)
            val sizeBytes = if (sizeIdx >= 0 && !cursor.isNull(sizeIdx)) cursor.getLong(sizeIdx) else 0L
            val modifiedAtMs = if (modIdx >= 0 && !cursor.isNull(modIdx)) cursor.getLong(modIdx) else 0L
            entries.add(
              mapOf(
                "id" to docUri.toString(),
                "fileName" to name,
                "sizeBytes" to sizeBytes,
                "modifiedAtMs" to modifiedAtMs,
              ),
            )
          }
        }
        entries.sortWith(
          compareByDescending<Map<String, Any>> { (it["modifiedAtMs"] as? Long) ?: 0L }
            .thenByDescending { (it["fileName"] as? String) ?: "" },
        )
        mainHandler.post { result.success(entries) }
      } catch (e: Exception) {
        mainHandler.post {
          result.error("FOLDER_ACCESS_LOST", e.localizedMessage ?: "Failed to list folder.", null)
        }
      }
    }
  }

  private fun deleteLocalFolderFile(call: MethodCall, result: MethodChannel.Result) {
    val fileUriStr = call.argument<String>("fileUri")?.trim()
    if (fileUriStr.isNullOrEmpty()) {
      result.success(null)
      return
    }
    ioExecutor.execute {
      runCatching {
        val fileUri = Uri.parse(fileUriStr)
        val doc = DocumentFile.fromSingleUri(appContext, fileUri)
        val name = doc?.name
        if (doc != null && name != null && isManagedBackupFileName(name)) {
          doc.delete()
        }
      }
      mainHandler.post { result.success(null) }
    }
  }

  private fun handleSchedulerCall(call: MethodCall, result: MethodChannel.Result) {
    val workManager = WorkManager.getInstance(appContext)
    when (call.method) {
      "syncSchedule" -> {
        val enabled = call.argument<Boolean>("enabled") ?: false
        if (!enabled) {
          workManager.cancelUniqueWork(UNIQUE_WORK_NAME)
          result.success(null)
          return
        }
        val intervalHours = (call.argument<Int>("intervalHours") ?: 24).coerceAtLeast(1)
        val requiresNetwork = call.argument<Boolean>("requiresNetwork") ?: true
        val requiresUnmetered = call.argument<Boolean>("requiresUnmetered") ?: true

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

        val request = PeriodicWorkRequestBuilder<ScheduledBackupWorker>(
          intervalHours.toLong(),
          TimeUnit.HOURS,
        )
          .setConstraints(constraints)
          .setBackoffCriteria(BackoffPolicy.EXPONENTIAL, 15, TimeUnit.MINUTES)
          .build()

        workManager.enqueueUniquePeriodicWork(
          UNIQUE_WORK_NAME,
          ExistingPeriodicWorkPolicy.UPDATE,
          request,
        )
        result.success(null)
      }
      "cancelSchedule" -> {
        workManager.cancelUniqueWork(UNIQUE_WORK_NAME)
        result.success(null)
      }
      else -> result.notImplemented()
    }
  }

  companion object {
    const val EXECUTION_LOCK_CHANNEL = "myfitnesstale/backup_execution_lock"
    const val GOOGLE_DRIVE_AUTH_CHANNEL = "myfitnesstale/google_drive_auth"
    const val LOCAL_FOLDER_CHANNEL = "myfitnesstale/local_folder_backup"
    const val BACKUP_SCHEDULER_CHANNEL = "myfitnesstale/backup_scheduler"
    const val UNIQUE_WORK_NAME = "mft_scheduled_backup"

    private const val DRIVE_FILE_SCOPE = "https://www.googleapis.com/auth/drive.file"
    private const val GOOGLE_DRIVE_AUTH_REQUEST_CODE = 4203
    private const val PICK_FOLDER_REQUEST_CODE = 4204

    fun isManagedBackupFileName(name: String): Boolean {
      if (name.isEmpty() || name.contains('/') || name.contains('\\') || name.contains("..")) {
        return false
      }
      return name.startsWith("my_fitness_tale_backup_") &&
        (name.endsWith(".emftbackup") || name.endsWith(".umftbackup"))
    }
  }
}
