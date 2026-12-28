package com.chinmay.khataapp

import android.app.AlarmManager
import android.content.Context
import android.content.ContentValues
import android.provider.MediaStore
import android.os.Build
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.chinmay.khataapp/gallery")
            .setMethodCallHandler { call, result ->
                if (call.method != "saveImage") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                try {
                    val bytes = call.argument<ByteArray>("bytes")
                    val fileName = call.argument<String>("fileName")
                    if (bytes == null || fileName.isNullOrBlank()) {
                        result.error("INVALID_ARGUMENT", "Image bytes or file name missing.", null)
                        return@setMethodCallHandler
                    }
                    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
                        result.error("UNSUPPORTED_ANDROID_VERSION", "Public gallery saving requires Android 10 or later.", null)
                        return@setMethodCallHandler
                    }
                    val values = ContentValues().apply {
                        put(MediaStore.Images.Media.DISPLAY_NAME, fileName)
                        put(MediaStore.Images.Media.MIME_TYPE, "image/png")
                        put(MediaStore.Images.Media.RELATIVE_PATH, "Pictures/GPS_Camera")
                        put(MediaStore.Images.Media.IS_PENDING, 1)
                    }
                    val resolver = applicationContext.contentResolver
                    val uri = resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
                    if (uri == null) {
                        result.error("SAVE_FAILED", "Could not create gallery image.", null)
                        return@setMethodCallHandler
                    }
                    resolver.openOutputStream(uri)?.use { it.write(bytes) }
                        ?: throw IllegalStateException("Could not open gallery output stream.")
                    val completed = ContentValues().apply {
                        put(MediaStore.Images.Media.IS_PENDING, 0)
                    }
                    resolver.update(uri, completed, null, null)
                    result.success(uri.toString())
                } catch (error: Exception) {
                    result.error("SAVE_FAILED", error.message, null)
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.chinmay.khataapp/alarms")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "scheduleAlarm" -> {
                        val id = call.argument<Int>("id")
                        val title = call.argument<String>("title")
                        val body = call.argument<String>("body") ?: ""
                        val triggerAt = call.argument<Long>("triggerAt")
                        if (id == null || title == null || triggerAt == null) {
                            result.error("INVALID_ARGUMENT", "Missing alarm details", null)
                        } else {
                            try {
                                val prefs = getSharedPreferences("scheduled_reminder_alarms", Context.MODE_PRIVATE)
                                prefs.edit().putString(id.toString(), "$triggerAt|$title|$body").apply()
                                AlarmScheduler.schedule(this, id, title, body, triggerAt)
                                result.success(null)
                            } catch (error: Exception) {
                                result.error("ALARM_SCHEDULE_FAILED", error.message, null)
                            }
                        }
                    }
                    "cancelAlarm" -> {
                        val id = call.argument<Int>("id")
                        if (id == null) {
                            result.error("INVALID_ARGUMENT", "Missing alarm id", null)
                        } else {
                            AlarmScheduler.cancel(this, id)
                            getSharedPreferences("scheduled_reminder_alarms", Context.MODE_PRIVATE)
                                .edit().remove(id.toString()).apply()
                            result.success(null)
                        }
                    }
                    "canScheduleExactAlarms" -> {
                        val manager = getSystemService(Context.ALARM_SERVICE) as AlarmManager
                        result.success(Build.VERSION.SDK_INT < Build.VERSION_CODES.S || manager.canScheduleExactAlarms())
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
