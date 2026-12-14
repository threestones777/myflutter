package com.example.myflutter

import android.app.Service
import android.content.Intent
import android.os.Build
import android.os.IBinder
import android.telephony.SmsManager

class SmsQuickResponseService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val text = intent?.getStringExtra(Intent.EXTRA_TEXT).orEmpty()
        val recipients = intent?.data?.schemeSpecificPart
            ?.split(',')
            ?.map { it.trim() }
            ?.filter { it.isNotEmpty() }
            .orEmpty()
        if (text.isNotEmpty() && recipients.isNotEmpty()) {
            try {
                val manager = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    getSystemService(SmsManager::class.java)
                } else {
                    @Suppress("DEPRECATION")
                    SmsManager.getDefault()
                }
                recipients.forEach { recipient ->
                    manager.sendTextMessage(recipient, null, text, null, null)
                }
            } catch (_: Exception) {
                // Quick replies are best effort; the dialer does not need a result.
            }
        }
        stopSelf(startId)
        return START_NOT_STICKY
    }
}
