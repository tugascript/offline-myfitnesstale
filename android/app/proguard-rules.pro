# My Fitness Tale — Android R8 / ProGuard rules

# WorkManager worker instantiated via reflection
-keep class com.kiwiscript.myfitnesstale.ScheduledBackupWorker {
    public <init>(android.content.Context, androidx.work.WorkerParameters);
}

# youtube_player_android (JNI/jnigen lookups on Pigeon classes & $Companion objects)
-keep class np.com.sarbagyastha.youtube_player_android.pigeon.** { *; }
