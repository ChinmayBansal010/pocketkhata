package com.chinmay.khataapp

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val serviceIntent = Intent(context, AlarmPlaybackService::class.java).apply {
            action = AlarmPlaybackService.ACTION_START
            putExtra(AlarmPlaybackService.EXTRA_ID, intent.getIntExtra(AlarmPlaybackService.EXTRA_ID, 0))
            putExtra(AlarmPlaybackService.EXTRA_TITLE, intent.getStringExtra(AlarmPlaybackService.EXTRA_TITLE) ?: "Reminder")
            putExtra(AlarmPlaybackService.EXTRA_BODY, intent.getStringExtra(AlarmPlaybackService.EXTRA_BODY) ?: "")
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            context.startForegroundService(serviceIntent)
        } else {
            context.startService(serviceIntent)
        }
    }
}
