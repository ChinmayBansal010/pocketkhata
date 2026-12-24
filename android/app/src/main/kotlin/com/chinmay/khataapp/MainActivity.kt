package com.chinmay.khataapp

import android.app.AlarmManager
import android.content.Context
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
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
