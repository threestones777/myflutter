package com.example.myflutter

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.os.Build
import android.provider.Telephony
import android.util.Log

class SmsReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Telephony.Sms.Intents.SMS_DELIVER_ACTION) return
        val messages = try {
            Telephony.Sms.Intents.getMessagesFromIntent(intent)
        } catch (error: Exception) {
            Log.w(TAG, "Could not parse the incoming SMS", error)
            null
        } ?: return
        if (messages.isEmpty()) return
        val sender = messages.firstOrNull()?.originatingAddress.orEmpty()
        val body = buildString {
            for (message in messages) {
                message?.messageBody?.let(::append)
            }
        }
        val timestamp = messages.firstOrNull()?.timestampMillis ?: System.currentTimeMillis()
        val subscription = intent.getIntExtra("subscription", -1)
        try {
            SmsDelivery.deliver(context.applicationContext, sender, body, timestamp, subscription)
        } catch (error: Exception) {
            Log.w(TAG, "Could not handle the incoming SMS", error)
        }
    }

    private companion object {
        const val TAG = "CallBlocker"
    }
}

class MmsReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Telephony.Sms.Intents.WAP_PUSH_DELIVER_ACTION) return
        try {
            val notification = SmsNotifications.build(
                context,
                channelId = SmsNotifications.MMS_CHANNEL_ID,
                title = "收到一条彩信",
                body = "本应用暂不支持彩信，请改用系统短信应用查看。",
                tag = SmsNotifications.MMS_CHANNEL_ID,
                open = SmsNotifications.OPEN_SMS,
            )
            val manager = context.getSystemService(NotificationManager::class.java) ?: return
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                manager.createNotificationChannel(
                    NotificationChannel(
                        SmsNotifications.MMS_CHANNEL_ID,
                        "彩信提醒",
                        NotificationManager.IMPORTANCE_DEFAULT,
                    ),
                )
            }
            manager.notify(SmsNotifications.MMS_NOTIFICATION_ID, notification)
        } catch (error: Exception) {
            Log.w("CallBlocker", "Could not handle the incoming MMS", error)
        }
    }
}

internal object SmsDelivery {
    private const val TAG = "CallBlocker"
    private const val SMS_CHANNEL_ID = "incoming_sms"
    private const val SMS_CHANNEL_NAME = "收到的短信"

    fun deliver(
        context: Context,
        sender: String,
        body: String,
        timestamp: Long,
        subscriptionId: Int,
    ) {
        val config = try {
            CallBlockerStore.config(context)
        } catch (_: Exception) {
            CallBlockerConfig()
        }
        val number = PhoneNumberNormalizer.normalizeIncoming(sender)
        val hit = try {
            SmsBlockerMatcher.match(number, body, config)
        } catch (_: Exception) {
            null
        }
        if (hit != null) {
            try {
                CallBlockerStore.logBlock(
                    context,
                    sender.ifEmpty { "未知号码" },
                    hit,
                    type = CallBlockerStore.TYPE_SMS,
                    preview = body,
                    time = if (timestamp > 0) timestamp else System.currentTimeMillis(),
                )
            } catch (error: Exception) {
                Log.w(TAG, "Could not log the blocked SMS", error)
            }
            return
        }
        val threadId = saveToInbox(context, sender, body, timestamp, subscriptionId)
        try {
            val manager = context.getSystemService(NotificationManager::class.java) ?: return
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                manager.createNotificationChannel(
                    NotificationChannel(
                        SMS_CHANNEL_ID,
                        SMS_CHANNEL_NAME,
                        NotificationManager.IMPORTANCE_HIGH,
                    ),
                )
            }
            val notification = SmsNotifications.build(
                context,
                channelId = SMS_CHANNEL_ID,
                title = ContactNames.lookupName(context, sender)
                    ?: sender.ifEmpty { SMS_CHANNEL_NAME },
                body = body,
                tag = sender,
                open = SmsNotifications.OPEN_SMS,
                address = sender,
                threadId = threadId,
            )
            manager.notify(sender.hashCode(), notification)
        } catch (error: Exception) {
            Log.w(TAG, "Could not post the SMS notification", error)
        }
    }

    private fun saveToInbox(
        context: Context,
        address: String,
        body: String,
        timestamp: Long,
        subscriptionId: Int,
    ): Long? {
        val threadId = runCatching {
            Telephony.Threads.getOrCreateThreadId(context, address)
        }.getOrNull()
        try {
            val values = ContentValues().apply {
                put(Telephony.Sms.ADDRESS, address)
                put(Telephony.Sms.BODY, body)
                put(Telephony.Sms.DATE, timestamp)
                put(Telephony.Sms.READ, 0)
                put(Telephony.Sms.SEEN, 0)
                put(Telephony.Sms.TYPE, Telephony.Sms.MESSAGE_TYPE_INBOX)
                if (subscriptionId >= 0) {
                    put(Telephony.Sms.SUBSCRIPTION_ID, subscriptionId)
                }
                threadId?.let { put(Telephony.Sms.THREAD_ID, it) }
            }
            context.contentResolver.insert(Telephony.Sms.Inbox.CONTENT_URI, values)
        } catch (error: Exception) {
            Log.w(TAG, "Could not save the incoming SMS", error)
        }
        return threadId
    }
}

internal object SmsNotifications {
    const val EXTRA_OPEN = "intaroado.open"
    const val EXTRA_ADDRESS = "intaroado.address"
    const val EXTRA_THREAD_ID = "intaroado.thread_id"
    const val OPEN_CALLS = "calls"
    const val OPEN_SMS = "sms"
    const val MMS_CHANNEL_ID = "incoming_mms"
    const val MMS_NOTIFICATION_ID = 4102

    fun cancelForAddress(context: Context, address: String) {
        if (address.isEmpty()) return
        try {
            context.getSystemService(NotificationManager::class.java)
                ?.cancel(address.hashCode())
        } catch (error: Exception) {
            Log.w("CallBlocker", "Could not clear the SMS notification", error)
        }
    }

    fun build(
        context: Context,
        channelId: String,
        title: String,
        body: String,
        tag: String,
        open: String? = null,
        address: String? = null,
        threadId: Long? = null,
    ): Notification {
        val intent = Intent(context, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        if (open != null) intent.putExtra(EXTRA_OPEN, open)
        if (address != null) intent.putExtra(EXTRA_ADDRESS, address)
        if (threadId != null) intent.putExtra(EXTRA_THREAD_ID, threadId)
        val pending = PendingIntent.getActivity(
            context,
            tag.hashCode(),
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, channelId)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
        return builder
            .setSmallIcon(android.R.drawable.ic_dialog_email)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setAutoCancel(true)
            .setContentIntent(pending)
            .build()
    }
}
