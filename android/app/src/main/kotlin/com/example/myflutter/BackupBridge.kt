package com.example.myflutter

import android.Manifest
import android.content.ContentUris
import android.content.ContentValues
import android.content.Context
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyPermanentlyInvalidatedException
import android.security.keystore.KeyProperties
import android.util.Base64
import java.io.File
import java.io.IOException
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

internal object BackupBridge {
    private val RELATIVE_DIR = "${Environment.DIRECTORY_DOCUMENTS}/inTaroAdo/"
    private const val DIRECTORY_NAME = "inTaroAdo"

    // 保留原有的坚果云凭据格式，两个密码各用一把不可导出的本机密钥。
    enum class PasswordSlot(
        private val preferences: String,
        private val key: String,
        private val alias: String,
    ) {
        CLOUD("backup_cloud", "app_password", "intaroado_cloud_backup"),
        BACKUP("backup_security", "backup_password", "intaroado_backup_password");

        private fun store() = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }

        private fun storedKey(): SecretKey? =
            (store().getEntry(alias, null) as? KeyStore.SecretKeyEntry)?.secretKey

        private fun createKey(): SecretKey {
            val spec = KeyGenParameterSpec.Builder(
                alias,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
            )
                .setKeySize(256)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .build()
            val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
            generator.init(spec)
            return generator.generateKey()
        }

        fun save(context: Context, password: String) {
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            try {
                cipher.init(Cipher.ENCRYPT_MODE, storedKey() ?: createKey())
            } catch (_: KeyPermanentlyInvalidatedException) {
                // 用户已重新输入密码，才允许重建失效的本机密钥。
                store().deleteEntry(alias)
                cipher.init(Cipher.ENCRYPT_MODE, createKey())
            }
            val iv = cipher.iv
            val cleartext = password.toByteArray(Charsets.UTF_8)
            val encrypted = try {
                cipher.doFinal(cleartext)
            } finally {
                cleartext.fill(0)
            }
            val payload = Base64.encodeToString(iv, Base64.NO_WRAP) + ":" +
                Base64.encodeToString(encrypted, Base64.NO_WRAP)
            val prefs = context.getSharedPreferences(preferences, Context.MODE_PRIVATE)
            check(prefs.edit().putString(key, payload).commit())
        }

        fun read(context: Context): String? {
            val payload = context.getSharedPreferences(preferences, Context.MODE_PRIVATE)
                .getString(key, null) ?: return null
            val parts = payload.split(":", limit = 2)
            if (parts.size != 2) return null
            val secret = storedKey() ?: return null
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(
                Cipher.DECRYPT_MODE,
                secret,
                GCMParameterSpec(128, Base64.decode(parts[0], Base64.NO_WRAP)),
            )
            val cleartext = cipher.doFinal(Base64.decode(parts[1], Base64.NO_WRAP))
            return try {
                String(cleartext, Charsets.UTF_8)
            } finally {
                cleartext.fill(0)
            }
        }

        fun clear(context: Context) {
            val prefs = context.getSharedPreferences(preferences, Context.MODE_PRIVATE)
            check(prefs.edit().remove(key).commit())
            store().deleteEntry(alias)
        }
    }

    val backupNamePattern = Regex("""^backup-[0-9]{8}-[0-9]{6}\.(?:itbak|json)$""")
    class BackupAlreadyExists : IOException("backup_exists")

    fun hasPermission(context: Context, write: Boolean): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) return true
        val read = context.checkSelfPermission(Manifest.permission.READ_EXTERNAL_STORAGE) ==
            PackageManager.PERMISSION_GRANTED
        if (!read) return false
        if (!write) return true
        return context.checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) ==
            PackageManager.PERMISSION_GRANTED
    }

    fun list(context: Context): List<Map<String, Any>> {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val projection = arrayOf(
                MediaStore.MediaColumns.DISPLAY_NAME,
                MediaStore.MediaColumns.DATE_ADDED,
            )
            val selection = "${MediaStore.MediaColumns.RELATIVE_PATH} = ? AND " +
                "${MediaStore.MediaColumns.DISPLAY_NAME} LIKE ?"
            val args = arrayOf(RELATIVE_DIR, "backup-%")
            return context.contentResolver.query(
                collection(),
                projection,
                selection,
                args,
                "${MediaStore.MediaColumns.DATE_ADDED} DESC",
            )?.use { rows ->
                val nameIndex = rows.getColumnIndexOrThrow(MediaStore.MediaColumns.DISPLAY_NAME)
                val dateIndex = rows.getColumnIndexOrThrow(MediaStore.MediaColumns.DATE_ADDED)
                val items = mutableListOf<Map<String, Any>>()
                while (rows.moveToNext()) {
                    val name = rows.getString(nameIndex) ?: continue
                    if (!backupNamePattern.matches(name)) continue
                    items.add(
                        mapOf(
                            "name" to name,
                            "addedAt" to rows.getLong(dateIndex) * 1000L,
                        ),
                    )
                }
                items
            } ?: emptyList()
        }
        if (!hasPermission(context, write = false)) return emptyList()
        return legacyDir().listFiles()
            .orEmpty()
            .filter { it.isFile && backupNamePattern.matches(it.name) }
            .sortedByDescending { it.lastModified() }
            .map { mapOf("name" to it.name, "addedAt" to it.lastModified()) }
    }

    fun write(context: Context, name: String, bytes: ByteArray): Map<String, Any> {
        require(backupNamePattern.matches(name)) { "invalid_backup_name" }
        val addedAt = System.currentTimeMillis()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            if (findUri(context, name) != null) throw BackupAlreadyExists()
            val mime = if (name.endsWith(".itbak")) "application/octet-stream" else "application/json"
            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, name)
                put(MediaStore.MediaColumns.MIME_TYPE, mime)
                put(MediaStore.MediaColumns.RELATIVE_PATH, RELATIVE_DIR)
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
            val uri = context.contentResolver.insert(collection(), values)
                ?: throw IllegalStateException("backup_insert_failed")
            try {
                context.contentResolver.openOutputStream(uri, "w")?.use { stream ->
                    stream.write(bytes)
                } ?: throw IllegalStateException("backup_open_failed")
                val completed = ContentValues().apply {
                    put(MediaStore.MediaColumns.IS_PENDING, 0)
                }
                check(context.contentResolver.update(uri, completed, null, null) == 1)
                // MediaStore 可能在发布时自动改名。只保留可按原文件名精确读回的记录。
                if (findUri(context, name)?.lastPathSegment != uri.lastPathSegment) {
                    throw BackupAlreadyExists()
                }
            } catch (error: Exception) {
                runCatching { context.contentResolver.delete(uri, null, null) }
                throw error
            }
            return mapOf("name" to name, "addedAt" to addedAt)
        }
        val dir = legacyDir()
        if (!dir.exists() && !dir.mkdirs()) {
            throw IllegalStateException("backup_dir_failed")
        }
        val file = File(dir, name)
        if (!file.createNewFile()) throw BackupAlreadyExists()
        try {
            file.writeBytes(bytes)
        } catch (error: Exception) {
            file.delete()
            throw error
        }
        return mapOf("name" to name, "addedAt" to addedAt)
    }

    private fun findUri(context: Context, name: String): Uri? {
        val selection = "${MediaStore.MediaColumns.DISPLAY_NAME} = ? AND " +
            "${MediaStore.MediaColumns.RELATIVE_PATH} = ?"
        return context.contentResolver.query(
            collection(),
            arrayOf(MediaStore.MediaColumns._ID),
            selection,
            arrayOf(name, RELATIVE_DIR),
            null,
        )?.use { rows ->
            if (!rows.moveToNext()) return@use null
            ContentUris.withAppendedId(collection(), rows.getLong(0))
        }
    }

    fun read(context: Context, name: String): ByteArray {
        require(backupNamePattern.matches(name)) { "invalid_backup_name" }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val uri = findUri(context, name) ?: throw IllegalStateException("backup_not_found")
            return context.contentResolver.openInputStream(uri)?.use { it.readBytes() }
                ?: throw IllegalStateException("backup_open_failed")
        }
        val file = File(legacyDir(), name)
        if (!file.exists()) throw IllegalStateException("backup_not_found")
        return file.readBytes()
    }

    fun delete(context: Context, name: String): Boolean {
        require(backupNamePattern.matches(name)) { "invalid_backup_name" }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val selection = "${MediaStore.MediaColumns.DISPLAY_NAME} = ? AND " +
                "${MediaStore.MediaColumns.RELATIVE_PATH} = ?"
            return context.contentResolver.delete(
                collection(),
                selection,
                arrayOf(name, RELATIVE_DIR),
            ) > 0
        }
        val file = File(legacyDir(), name)
        return file.exists() && file.delete()
    }

    private fun collection() =
        MediaStore.Files.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)

    @Suppress("DEPRECATION")
    private fun legacyDir() =
        File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOCUMENTS), DIRECTORY_NAME)
}
