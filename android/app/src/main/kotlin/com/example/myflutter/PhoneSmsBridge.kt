package com.example.myflutter

import android.Manifest
import android.app.Activity
import android.app.role.RoleManager
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.CallLog
import android.provider.Telephony
import android.telephony.SmsManager
import android.util.Log

internal object PhoneSmsBridge {
    private const val TAG = "PhoneSms"

    fun isDefaultDialer(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return false
        val roleManager = context.getSystemService(RoleManager::class.java) ?: return false
        return roleManager.isRoleHeld(RoleManager.ROLE_DIALER)
    }

    fun isDefaultSms(context: Context): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val roleManager = context.getSystemService(RoleManager::class.java)
            return roleManager?.isRoleHeld(RoleManager.ROLE_SMS) == true
        }
        return Telephony.Sms.getDefaultSmsPackage(context) == context.packageName
    }

    fun state(context: Context): Map<String, Any> = mapOf(
        "supported" to (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q),
        "phoneDefault" to isDefaultDialer(context),
        "smsDefault" to isDefaultSms(context),
        "callLogGranted" to granted(context, Manifest.permission.READ_CALL_LOG),
        "callLogWriteGranted" to granted(context, Manifest.permission.WRITE_CALL_LOG),
        "smsGranted" to granted(context, Manifest.permission.READ_SMS),
        "callGranted" to granted(context, Manifest.permission.CALL_PHONE),
        "contactsGranted" to ContactNames.granted(context),
    )

    fun contactNames(context: Context, numbers: List<String>): Map<String, String> =
        ContactNames.names(context, numbers)

    private fun granted(context: Context, permission: String): Boolean =
        context.checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

    fun callLogPage(
        context: Context,
        offset: Int,
        limit: Int,
        missedOnly: Boolean,
    ): Map<String, Any> {
        val entries = mutableListOf<Map<String, Any?>>()
        var total = 0
        val cursor = try {
            context.contentResolver.query(
                CallLog.Calls.CONTENT_URI,
                arrayOf(
                    CallLog.Calls._ID,
                    CallLog.Calls.NUMBER,
                    CallLog.Calls.DATE,
                    CallLog.Calls.DURATION,
                    CallLog.Calls.TYPE,
                ),
                null,
                null,
                "${CallLog.Calls.DATE} DESC, ${CallLog.Calls._ID} DESC",
            )
        } catch (error: Exception) {
            Log.w(TAG, "Could not query the call log", error)
            if (missedOnly) throw error
            null
        }
        cursor?.use { rows ->
            while (rows.moveToNext()) {
                // 在统计、分页前逐条判断，不依赖厂商通话记录提供程序支持筛选。
                val type = rows.getInt(4)
                if (missedOnly && type != CallLog.Calls.MISSED_TYPE &&
                    type != CallLog.Calls.REJECTED_TYPE && type != CallLog.Calls.BLOCKED_TYPE
                ) continue
                val number = rows.getString(1)?.trim().orEmpty()
                if (number.isEmpty()) continue
                val index = total
                total++
                if (index < offset || entries.size >= limit) continue
                entries.add(
                    mapOf(
                        "id" to rows.getLong(0),
                        "number" to number,
                        "date" to rows.getLong(2),
                        "duration" to rows.getLong(3),
                        "type" to type,
                    ),
                )
            }
        }
        return mapOf(
            "missedOnly" to missedOnly,
            "entries" to entries,
            "hasMore" to (offset + entries.size < total),
            "total" to total,
        )
    }

    fun deleteCallLogEntry(context: Context, id: Long) {
        context.contentResolver.delete(
            CallLog.Calls.CONTENT_URI,
            "${CallLog.Calls._ID} = ?",
            arrayOf(id.toString()),
        )
    }

    fun deleteConversation(context: Context, threadId: Long) {
        val addresses = threadAddresses(context, threadId)
        val removed = context.contentResolver.delete(
            Telephony.Sms.CONTENT_URI,
            "${Telephony.Sms.THREAD_ID} = ?",
            arrayOf(threadId.toString()),
        )
        check(removed > 0) { "No SMS removed" }
        addresses.forEach { SmsNotifications.cancelForAddress(context, it) }
    }

    fun messageThreadId(context: Context, id: Long): Long? =
        messageTarget(context, id)?.second

    fun deleteMessage(context: Context, id: Long) {
        val target = messageTarget(context, id)
        context.contentResolver.delete(
            Telephony.Sms.CONTENT_URI,
            "${Telephony.Sms._ID} = ?",
            arrayOf(id.toString()),
        )
        if (target != null && !threadHasUnread(context, target.second)) {
            SmsNotifications.cancelForAddress(context, target.first)
        }
    }

    private fun threadAddresses(context: Context, threadId: Long): List<String> {
        val addresses = LinkedHashSet<String>()
        val cursor = try {
            context.contentResolver.query(
                Telephony.Sms.CONTENT_URI,
                arrayOf(Telephony.Sms.ADDRESS),
                "${Telephony.Sms.THREAD_ID} = ?",
                arrayOf(threadId.toString()),
                null,
            )
        } catch (error: Exception) {
            Log.w(TAG, "Could not read thread addresses", error)
            null
        } ?: return emptyList()
        cursor.use { rows ->
            while (rows.moveToNext()) {
                val address = rows.getString(0).orEmpty()
                if (address.isNotEmpty()) addresses.add(address)
            }
        }
        return addresses.toList()
    }

    private fun messageTarget(context: Context, id: Long): Pair<String, Long>? {
        val cursor = try {
            context.contentResolver.query(
                Telephony.Sms.CONTENT_URI,
                arrayOf(Telephony.Sms.ADDRESS, Telephony.Sms.THREAD_ID),
                "${Telephony.Sms._ID} = ?",
                arrayOf(id.toString()),
                null,
            )
        } catch (error: Exception) {
            Log.w(TAG, "Could not read the message address", error)
            null
        } ?: return null
        return cursor.use { rows ->
            if (!rows.moveToFirst()) return@use null
            val address = rows.getString(0).orEmpty()
            if (address.isEmpty()) null else address to rows.getLong(1)
        }
    }

    private fun threadHasUnread(context: Context, threadId: Long): Boolean {
        val cursor = try {
            context.contentResolver.query(
                Telephony.Sms.CONTENT_URI,
                arrayOf(Telephony.Sms._ID),
                "${Telephony.Sms.THREAD_ID} = ? AND ${Telephony.Sms.READ} = 0",
                arrayOf(threadId.toString()),
                null,
            )
        } catch (error: Exception) {
            Log.w(TAG, "Could not check unread messages", error)
            null
        } ?: return true
        return cursor.use { it.count > 0 }
    }

    fun conversations(context: Context, limit: Int): List<Map<String, Any?>> {
        val unread = unreadCounts(context)
        val result = mutableListOf<Map<String, Any?>>()
        val seen = HashSet<Long>()
        val cursor = try {
            context.contentResolver.query(
                Telephony.Sms.CONTENT_URI,
                arrayOf(
                    Telephony.Sms.THREAD_ID,
                    Telephony.Sms.ADDRESS,
                    Telephony.Sms.BODY,
                    Telephony.Sms.DATE,
                ),
                null,
                null,
                "${Telephony.Sms.DATE} DESC",
            )
        } catch (error: Exception) {
            Log.w(TAG, "Could not query the SMS inbox", error)
            null
        } ?: return result
        cursor.use { rows ->
            while (rows.moveToNext() && result.size < limit) {
                val threadId = rows.getLong(0)
                if (!seen.add(threadId)) continue
                result.add(
                    mapOf(
                        "threadId" to threadId,
                        "address" to (rows.getString(1) ?: ""),
                        "snippet" to (rows.getString(2) ?: ""),
                        "date" to rows.getLong(3),
                        "unread" to (unread[threadId] ?: 0),
                    ),
                )
            }
        }
        return result
    }

    private fun unreadCounts(context: Context): Map<Long, Int> {
        val counts = mutableMapOf<Long, Int>()
        val cursor = try {
            context.contentResolver.query(
                Telephony.Sms.CONTENT_URI,
                arrayOf(Telephony.Sms.THREAD_ID),
                "${Telephony.Sms.READ} = 0",
                null,
                null,
            )
        } catch (_: Exception) {
            return counts
        } ?: return counts
        cursor.use { rows ->
            while (rows.moveToNext()) {
                val threadId = rows.getLong(0)
                counts[threadId] = (counts[threadId] ?: 0) + 1
            }
        }
        return counts
    }

    fun thread(context: Context, threadId: Long, limit: Int): List<Map<String, Any?>> {
        val result = mutableListOf<Map<String, Any?>>()
        val cursor = try {
            context.contentResolver.query(
                Telephony.Sms.CONTENT_URI,
                arrayOf(
                    Telephony.Sms._ID,
                    Telephony.Sms.ADDRESS,
                    Telephony.Sms.BODY,
                    Telephony.Sms.DATE,
                    Telephony.Sms.TYPE,
                ),
                "${Telephony.Sms.THREAD_ID} = ?",
                arrayOf(threadId.toString()),
                "${Telephony.Sms.DATE} ASC",
            )
        } catch (error: Exception) {
            Log.w(TAG, "Could not query the SMS thread", error)
            null
        } ?: return result
        cursor.use { rows ->
            while (rows.moveToNext() && result.size < limit) {
                result.add(
                    mapOf(
                        "id" to rows.getLong(0),
                        "address" to (rows.getString(1) ?: ""),
                        "body" to (rows.getString(2) ?: ""),
                        "date" to rows.getLong(3),
                        "type" to rows.getInt(4),
                    ),
                )
            }
        }
        return result
    }

    fun markThreadRead(context: Context, threadId: Long) {
        val marked = try {
            val values = ContentValues().apply {
                put(Telephony.Sms.READ, 1)
                put(Telephony.Sms.SEEN, 1)
            }
            context.contentResolver.update(
                Telephony.Sms.CONTENT_URI,
                values,
                "${Telephony.Sms.THREAD_ID} = ? AND ${Telephony.Sms.READ} = 0",
                arrayOf(threadId.toString()),
            )
            true
        } catch (error: Exception) {
            Log.w(TAG, "Could not mark the thread as read", error)
            false
        }
        if (marked) {
            threadAddresses(context, threadId).forEach {
                SmsNotifications.cancelForAddress(context, it)
            }
        }
    }

    fun sendSms(context: Context, address: String, body: String): Long? {
        val manager = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            context.getSystemService(SmsManager::class.java)
        } else {
            @Suppress("DEPRECATION")
            SmsManager.getDefault()
        } ?: throw IllegalStateException("sms manager unavailable")
        val parts = manager.divideMessage(body)
        if (parts.size > 1) {
            manager.sendMultipartTextMessage(address, null, parts, null, null)
        } else {
            manager.sendTextMessage(address, null, body, null, null)
        }
        return try {
            val values = ContentValues().apply {
                put(Telephony.Sms.ADDRESS, address)
                put(Telephony.Sms.BODY, body)
                put(Telephony.Sms.DATE, System.currentTimeMillis())
                put(Telephony.Sms.READ, 1)
                put(Telephony.Sms.SEEN, 1)
                put(Telephony.Sms.TYPE, Telephony.Sms.MESSAGE_TYPE_SENT)
                runCatching {
                    Telephony.Threads.getOrCreateThreadId(context, address)
                }.getOrNull()?.let { put(Telephony.Sms.THREAD_ID, it) }
            }
            context.contentResolver
                .insert(Telephony.Sms.Sent.CONTENT_URI, values)
                ?.lastPathSegment
                ?.toLongOrNull()
        } catch (error: Exception) {
            Log.w(TAG, "Could not store the sent SMS", error)
            null
        }
    }

    fun attributions(context: Context, numbers: List<String>): Map<String, Map<String, String>> {
        val result = LinkedHashMap<String, Map<String, String>>()
        for (raw in numbers) {
            val digits = raw.filter { it in '0'..'9' }
            val local = when {
                digits.length == 14 && digits.startsWith("0086") -> digits.substring(4)
                digits.length == 13 && digits.startsWith("86") -> digits.substring(2)
                else -> digits
            }
            if (local.length == 11 && local.startsWith("1")) {
                val info = PhoneNumberDb.mobileAttribution(
                    context,
                    local.substring(0, 7),
                ) ?: continue
                result[raw] = mapOf(
                    "province" to info.province,
                    "city" to info.city,
                    "carrier" to info.carrier,
                )
            } else if (local.startsWith("0")) {
                // Landline: resolve province/city from the area code. The
                // carrier is unknown for landlines, so it stays empty.
                val city = PhoneNumberDb.landlineCities(context, local)
                    .firstOrNull() ?: continue
                val parts = city.split('|', limit = 2)
                if (parts.size < 2) continue
                result[raw] = mapOf(
                    "province" to parts[0],
                    "city" to parts[1],
                    "carrier" to "",
                )
            }
        }
        return result
    }

    fun dial(activity: Activity, rawNumber: String): String {
        val number = rawNumber.trim()
        if (number.isEmpty()) throw IllegalArgumentException("empty number")
        val direct = granted(activity, Manifest.permission.CALL_PHONE)
        val intent = Intent(
            if (direct) Intent.ACTION_CALL else Intent.ACTION_DIAL,
            Uri.fromParts("tel", number, null),
        )
        activity.startActivity(intent)
        return if (direct) "call" else "dialer"
    }
}
