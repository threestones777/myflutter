package com.example.myflutter

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.ContactsContract
import android.util.Log

internal object ContactNames {
    private const val TAG = "PhoneSms"

    fun granted(context: Context): Boolean =
        context.checkSelfPermission(Manifest.permission.READ_CONTACTS) ==
            PackageManager.PERMISSION_GRANTED

    fun names(context: Context, numbers: List<String>): Map<String, String> {
        if (!granted(context)) return emptyMap()
        val result = LinkedHashMap<String, String>()
        for (raw in numbers.distinct()) {
            val name = lookupName(context, raw)
            if (!name.isNullOrBlank()) result[raw] = name
        }
        return result
    }

    fun lookupName(context: Context, raw: String): String? {
        if (!granted(context)) return null
        val trimmed = raw.trim()
        if (trimmed.isEmpty()) return null
        for (candidate in candidates(trimmed)) {
            val name = query(context, candidate)
            if (!name.isNullOrBlank()) return name
        }
        return null
    }

    private fun candidates(raw: String): List<String> {
        val list = LinkedHashSet<String>()
        list.add(raw)
        val digits = raw.filter { it in '0'..'9' }
        if (digits.isNotEmpty()) {
            list.add(digits)
            val local = when {
                digits.length == 14 && digits.startsWith("0086") -> digits.substring(4)
                digits.length == 13 && digits.startsWith("86") -> digits.substring(2)
                else -> digits
            }
            list.add(local)
            if (local.length == 11 && local.startsWith("1")) {
                list.add("+86$local")
            }
        }
        return list.toList()
    }

    private fun query(context: Context, number: String): String? {
        val uri = Uri.withAppendedPath(
            ContactsContract.PhoneLookup.CONTENT_FILTER_URI,
            Uri.encode(number),
        )
        val cursor = try {
            context.contentResolver.query(
                uri,
                arrayOf(ContactsContract.PhoneLookup.DISPLAY_NAME),
                null,
                null,
                null,
            )
        } catch (error: Exception) {
            Log.w(TAG, "Could not look up the saved contact", error)
            null
        } ?: return null
        return cursor.use { rows ->
            if (rows.moveToFirst()) rows.getString(0) else null
        }
    }
}
