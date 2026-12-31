package com.example.myflutter

import android.Manifest
import android.content.ContentUris
import android.content.ContentValues
import android.content.Context
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.ContactsContract
import android.provider.ContactsContract.CommonDataKinds.Phone
import android.provider.ContactsContract.CommonDataKinds.StructuredName
import android.provider.ContactsContract.Data
import android.provider.ContactsContract.RawContacts
import android.util.Log

internal object ContactsBridge {
    private const val TAG = "Contacts"

    fun granted(context: Context, permission: String): Boolean =
        context.checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

    fun state(context: Context): Map<String, Any> {
        val supported = Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q
        return mapOf(
            "supported" to supported,
            "readGranted" to granted(context, Manifest.permission.READ_CONTACTS),
            "writeGranted" to granted(context, Manifest.permission.WRITE_CONTACTS),
        )
    }

    fun list(context: Context): List<Map<String, Any?>> {
        val phones = phoneMap(context)
        val result = mutableListOf<Map<String, Any?>>()
        val cursor = try {
            context.contentResolver.query(
                ContactsContract.Contacts.CONTENT_URI,
                arrayOf(
                    ContactsContract.Contacts._ID,
                    ContactsContract.Contacts.DISPLAY_NAME,
                ),
                null,
                null,
                "${ContactsContract.Contacts.DISPLAY_NAME} COLLATE LOCALIZED ASC",
            )
        } catch (error: Exception) {
            Log.w(TAG, "Could not query contacts", error)
            null
        } ?: return result
        cursor.use { rows ->
            while (rows.moveToNext() && result.size < 5000) {
                val id = rows.getLong(0)
                val name = rows.getString(1)?.trim().orEmpty()
                val numbers = phones[id].orEmpty()
                if (name.isEmpty() && numbers.isEmpty()) continue
                result.add(mapOf("id" to id, "name" to name, "phones" to numbers))
            }
        }
        return result
    }

    fun get(context: Context, id: Long): Map<String, Any?>? {
        if (id <= 0) return null
        var name = ""
        var found = false
        val cursor = try {
            context.contentResolver.query(
                ContactsContract.Contacts.CONTENT_URI,
                arrayOf(
                    ContactsContract.Contacts._ID,
                    ContactsContract.Contacts.DISPLAY_NAME,
                ),
                "${ContactsContract.Contacts._ID} = ?",
                arrayOf(id.toString()),
                null,
            )
        } catch (error: Exception) {
            Log.w(TAG, "Could not read the contact", error)
            null
        } ?: return null
        cursor.use { rows ->
            if (rows.moveToFirst()) {
                found = true
                name = rows.getString(1)?.trim().orEmpty()
            }
        }
        if (!found) return null
        val phones = mutableListOf<String>()
        val phoneCursor = try {
            context.contentResolver.query(
                Phone.CONTENT_URI,
                arrayOf(Phone.NUMBER),
                "${Phone.CONTACT_ID} = ?",
                arrayOf(id.toString()),
                "_id ASC",
            )
        } catch (error: Exception) {
            Log.w(TAG, "Could not read the contact numbers", error)
            null
        } ?: return null
        phoneCursor.use { rows ->
            while (rows.moveToNext()) {
                val number = rows.getString(0)?.trim().orEmpty()
                if (number.isNotEmpty() && !phones.contains(number)) phones.add(number)
            }
        }
        return mapOf("id" to id, "name" to name, "phones" to phones)
    }

    fun save(
        context: Context,
        id: Long?,
        name: String,
        phones: List<String>,
    ): Map<String, Any?>? {
        val trimmedName = name.trim()
        require(trimmedName.isNotEmpty()) { "Contact name is required" }
        val numbers = phones.map { it.trim() }.filter { it.isNotEmpty() }.distinct()
        if (id == null || id <= 0) {
            return create(context, trimmedName, numbers)
        }
        // Adding a sender from an SMS must preserve structured names, labels
        // and the original phone rows, including those on linked contacts.
        val current = get(context, id) ?: throw IllegalStateException("Contact not found")
        val existing = current["phones"] as List<*>
        val appendOnly = current["name"] == trimmedName &&
            numbers.take(existing.size) == existing
        if (appendOnly && numbers.size == existing.size) return current
        val rawId = rawContactId(context, id)
            ?: throw IllegalStateException("Contact not found")
        if (appendOnly) {
            for (number in numbers.drop(existing.size)) insertPhone(context, rawId, number)
            return get(context, id)
        }
        updateName(context, rawId, trimmedName)
        val resolver = context.contentResolver
        resolver.delete(
            Data.CONTENT_URI,
            "${Data.RAW_CONTACT_ID} = ? AND ${Data.MIMETYPE} = ?",
            arrayOf(rawId.toString(), Phone.CONTENT_ITEM_TYPE),
        )
        for (number in numbers) insertPhone(context, rawId, number)
        return get(context, id)
    }

    private fun create(
        context: Context,
        name: String,
        phones: List<String>,
    ): Map<String, Any?>? {
        val resolver = context.contentResolver
        val rawUri = resolver.insert(RawContacts.CONTENT_URI, ContentValues())
            ?: throw IllegalStateException("Could not create the contact")
        val rawId = ContentUris.parseId(rawUri)
        try {
            insertName(context, rawId, name)
            for (phone in phones) insertPhone(context, rawId, phone)
            val contactId = contactIdForRaw(context, rawId)
                ?: throw IllegalStateException("Could not read the new contact")
            return get(context, contactId)
                ?: mapOf("id" to contactId, "name" to name, "phones" to phones)
        } catch (error: Exception) {
            try {
                resolver.delete(rawUri, null, null)
            } catch (_: Exception) {
                // The broken raw contact is cleaned up on the next sync.
            }
            throw error
        }
    }

    private fun contactIdForRaw(context: Context, rawId: Long): Long? {
        val cursor = try {
            context.contentResolver.query(
                RawContacts.CONTENT_URI,
                arrayOf(RawContacts.CONTACT_ID),
                "${RawContacts._ID} = ?",
                arrayOf(rawId.toString()),
                null,
            )
        } catch (error: Exception) {
            Log.w(TAG, "Could not read the contact id", error)
            null
        } ?: return null
        return cursor.use { rows -> if (rows.moveToFirst()) rows.getLong(0) else null }
    }

    private fun rawContactId(context: Context, contactId: Long): Long? {
        val cursor = try {
            context.contentResolver.query(
                RawContacts.CONTENT_URI,
                arrayOf(RawContacts._ID),
                "${RawContacts.CONTACT_ID} = ?",
                arrayOf(contactId.toString()),
                "${RawContacts._ID} ASC",
            )
        } catch (error: Exception) {
            Log.w(TAG, "Could not read the raw contact", error)
            null
        } ?: return null
        return cursor.use { rows -> if (rows.moveToFirst()) rows.getLong(0) else null }
    }

    private fun insertName(context: Context, rawId: Long, name: String) {
        val values = ContentValues().apply {
            put(Data.RAW_CONTACT_ID, rawId)
            put(Data.MIMETYPE, StructuredName.CONTENT_ITEM_TYPE)
            put(StructuredName.GIVEN_NAME, name)
        }
        context.contentResolver.insert(Data.CONTENT_URI, values)
    }

    private fun updateName(context: Context, rawId: Long, name: String) {
        val values = ContentValues().apply {
            put(StructuredName.GIVEN_NAME, name)
            putNull(StructuredName.FAMILY_NAME)
            putNull(StructuredName.MIDDLE_NAME)
            putNull(StructuredName.PREFIX)
            putNull(StructuredName.SUFFIX)
        }
        val updated = context.contentResolver.update(
            Data.CONTENT_URI,
            values,
            "${Data.RAW_CONTACT_ID} = ? AND ${Data.MIMETYPE} = ?",
            arrayOf(rawId.toString(), StructuredName.CONTENT_ITEM_TYPE),
        )
        if (updated == 0) insertName(context, rawId, name)
    }

    private fun insertPhone(context: Context, rawId: Long, phone: String) {
        val values = ContentValues().apply {
            put(Data.RAW_CONTACT_ID, rawId)
            put(Data.MIMETYPE, Phone.CONTENT_ITEM_TYPE)
            put(Phone.NUMBER, phone)
            put(Phone.TYPE, Phone.TYPE_MOBILE)
        }
        context.contentResolver.insert(Data.CONTENT_URI, values)
            ?: throw IllegalStateException("Could not add the phone number")
    }

    fun delete(context: Context, id: Long) {
        context.contentResolver.delete(
            RawContacts.CONTENT_URI,
            "${RawContacts.CONTACT_ID} = ?",
            arrayOf(id.toString()),
        )
    }

    private fun phoneMap(context: Context): Map<Long, List<String>> {
        val map = LinkedHashMap<Long, MutableList<String>>()
        val cursor = try {
            context.contentResolver.query(
                Phone.CONTENT_URI,
                arrayOf(Phone.CONTACT_ID, Phone.NUMBER),
                null,
                null,
                "_id ASC",
            )
        } catch (error: Exception) {
            Log.w(TAG, "Could not query contact numbers", error)
            null
        } ?: return map
        cursor.use { rows ->
            while (rows.moveToNext()) {
                val contactId = rows.getLong(0)
                val number = rows.getString(1)?.trim().orEmpty()
                if (number.isEmpty()) continue
                val list = map.getOrPut(contactId) { mutableListOf() }
                if (!list.contains(number)) list.add(number)
            }
        }
        return map
    }

    fun contactIdForUri(context: Context, uri: Uri?): Long? {
        if (uri == null) return null
        try {
            val contactUri = ContactsContract.Contacts.lookupContact(
                context.contentResolver,
                uri,
            )
            if (contactUri != null) {
                val id = ContentUris.parseId(contactUri)
                if (id > 0) return id
            }
        } catch (_: Exception) {
            // Fall through to parsing the URI.
        }
        val segments = uri.pathSegments
        val last = segments.lastOrNull()?.toLongOrNull() ?: return null
        return try {
            when {
                segments.contains("data") -> queryLong(
                    context,
                    Data.CONTENT_URI,
                    Data.CONTACT_ID,
                    "${Data._ID} = ?",
                    last,
                )
                segments.contains("raw_contacts") -> queryLong(
                    context,
                    RawContacts.CONTENT_URI,
                    RawContacts.CONTACT_ID,
                    "${RawContacts._ID} = ?",
                    last,
                )
                else -> queryLong(
                    context,
                    ContactsContract.Contacts.CONTENT_URI,
                    ContactsContract.Contacts._ID,
                    "${ContactsContract.Contacts._ID} = ?",
                    last,
                )
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun queryLong(
        context: Context,
        uri: Uri,
        column: String,
        selection: String,
        arg: Long,
    ): Long? {
        val cursor = try {
            context.contentResolver.query(
                uri,
                arrayOf(column),
                selection,
                arrayOf(arg.toString()),
                null,
            )
        } catch (_: Exception) {
            null
        } ?: return null
        return cursor.use { rows -> if (rows.moveToFirst()) rows.getLong(0) else null }
    }
}
