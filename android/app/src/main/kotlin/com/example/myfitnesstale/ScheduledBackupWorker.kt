package com.example.myfitnesstale

import android.content.Context
import androidx.work.CoroutineWorker
import androidx.work.WorkerParameters
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugins.GeneratedPluginRegistrant
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull

class ScheduledBackupWorker(
  appContext: Context,
  workerParams: WorkerParameters,
) : CoroutineWorker(appContext, workerParams) {

  override suspend fun doWork(): Result {
    // Fast native short-circuit before spinning up a headless FlutterEngine.
    val prefs = applicationContext.getSharedPreferences(
      BackupPlatformChannels.SCHEDULE_PREFS_NAME,
      Context.MODE_PRIVATE,
    )
    if (!prefs.getBoolean(BackupPlatformChannels.PREF_ENABLED, false)) {
      return Result.success()
    }
    val intervalSeconds = prefs.getLong(BackupPlatformChannels.PREF_INTERVAL_SECONDS, 86_400L)
    val lastCompletedAt = prefs.getLong(BackupPlatformChannels.PREF_LAST_COMPLETED_AT, 0L)
    val nowUnix = System.currentTimeMillis() / 1000L
    if (lastCompletedAt > 0L && nowUnix >= lastCompletedAt && (nowUnix - lastCompletedAt) < intervalSeconds) {
      return Result.success()
    }

    if (!BackupExecutionLock.tryAcquire()) {
      return Result.success()
    }

    var engine: FlutterEngine? = null
    var backupChannels: BackupPlatformChannels? = null
    try {
      val outcomeDeferred = CompletableDeferred<String>()

      engine = withContext(Dispatchers.Main) {
        val flutterLoader = FlutterInjector.instance().flutterLoader()
        flutterLoader.startInitialization(applicationContext)
        flutterLoader.ensureInitializationComplete(applicationContext, null)

        val createdEngine = FlutterEngine(applicationContext)
        engine = createdEngine
        GeneratedPluginRegistrant.registerWith(createdEngine)

        val channels = BackupPlatformChannels(applicationContext, null)
        channels.register(createdEngine.dartExecutor.binaryMessenger)
        backupChannels = channels

        MethodChannel(
          createdEngine.dartExecutor.binaryMessenger,
          WORKER_CALLBACK_CHANNEL,
        ).setMethodCallHandler { call, result ->
          if (call.method == "complete") {
            val outcome = call.argument<String>("outcome") ?: "failure"
            outcomeDeferred.complete(outcome)
            result.success(null)
          } else {
            result.notImplemented()
          }
        }

        val entrypoint = DartExecutor.DartEntrypoint(
          flutterLoader.findAppBundlePath(),
          ENTRYPOINT_LIBRARY,
          ENTRYPOINT_FUNCTION,
        )
        createdEngine.dartExecutor.executeDartEntrypoint(entrypoint)
        createdEngine
      }

      val outcome = withTimeoutOrNull(90_000L) { outcomeDeferred.await() } ?: "retry"
      return when (outcome) {
        "success" -> Result.success()
        "retry" -> Result.retry()
        else -> Result.failure()
      }
    } catch (e: CancellationException) {
      throw e
    } catch (_: Exception) {
      return Result.retry()
    } finally {
      try {
        withContext(Dispatchers.Main + NonCancellable) {
          backupChannels?.dispose()
          engine?.destroy()
        }
      } finally {
        BackupExecutionLock.release()
      }
    }
  }

  companion object {
    private const val WORKER_CALLBACK_CHANNEL = "myfitnesstale/backup_worker_callback"
    private const val ENTRYPOINT_LIBRARY =
      "package:myfitnesstale/src/data/services/backup/backup_background_entrypoint.dart"
    private const val ENTRYPOINT_FUNCTION = "runScheduledBackupEntrypoint"
  }
}
