package com.chinmay.khataapp

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build

object AlarmScheduler {
    fun schedule(context: Context, id: Int, title: String, body: String, triggerAt: Long) {
        val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pending = pendingIntent(context, id, title, body)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            manager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pending)
        } else {
            manager.setExact(AlarmManager.RTC_WAKEUP, triggerAt, pending)
        }
    }

    fun cancel(context: Context, id: Int) {
        val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        manager.cancel(pendingIntent(context, id, "", ""))
    }

    fun reschedule(context: Context) {
        val preferences = context.getSharedPreferences("scheduled_reminder_alarms", Context.MODE_PRIVATE)
        val all = preferences.all
        for ((key, value) in all) {
            val parts = (value as? String)?.split("|") ?: continue
            if (parts.size != 3) continue
            val id = key.toIntOrNull() ?: continue
            val triggerAt = parts[0].toLongOrNull() ?: continue
            if (triggerAt <= System.currentTimeMillis()) continue
            schedule(context, id, parts[1], parts[2], triggerAt)
        }
    }

    private fun pendingIntent(context: Context, id: Int, title: String, body: String): PendingIntent {
        val intent = Intent(context, AlarmReceiver::class.java).apply {
            putExtra(AlarmPlaybackService.EXTRA_ID, id)
            putExtra(AlarmPlaybackService.EXTRA_TITLE, title)
            putExtra(AlarmPlaybackService.EXTRA_BODY, body)
        }
        return PendingIntent.getBroadcast(
            context,
            id,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }
}
