package com.example.myflutter

import android.content.Context
import android.graphics.Typeface
import android.net.Uri
import android.os.Build
import java.io.File

/** Keep fonts picked by the reader separate from temporary copies and system fonts. */
internal class ReaderFontStore(private val context: Context) {
    private val directory = File(context.noBackupFilesDir, "reader-fonts")

    fun list(): List<Map<String, Any>> {
        val system = SystemFontsBridge.listFonts(context.cacheDir)
        val imported = directory.listFiles().orEmpty()
            .filter { it.isFile && it.extension.lowercase() in formats }
            .sortedByDescending { it.lastModified() }
            .mapNotNull { SystemFontsBridge.inspectImportedFont(it) }
            .distinctBy { it["name"] }
        // A local replacement must not change the face used by "Follow system".
        val importedNames = imported.map { it["name"] }.toSet()
        val builtIn = system.mapNotNull {
            when {
                it["name"] !in importedNames -> it
                it["active"] == true -> it + ("activeOnly" to true)
                else -> null
            }
        }
        return builtIn + imported
    }

    fun importFont(uri: Uri, name: String): String {
        val extension = name.substringAfterLast('.', "").lowercase()
        require(extension in formats)
        // FilePicker supplies an app cache file or a document explicitly selected by the user.
        when (uri.scheme) {
            "file" -> require(File(requireNotNull(uri.path)).canonicalFile
                .startsWith(context.cacheDir.canonicalFile))
            "content" -> Unit
            else -> throw IllegalArgumentException("Not a document")
        }
        check(directory.isDirectory || directory.mkdirs())
        val staged = File.createTempFile("font-", ".part", directory)
        try {
            requireNotNull(context.contentResolver.openInputStream(uri)).use { input ->
                staged.outputStream().buffered().use { output ->
                    val buffer = ByteArray(64 * 1024)
                    var total = 0L
                    while (true) {
                        val size = input.read(buffer)
                        if (size < 0) break
                        total += size
                        require(total <= 64L * 1024 * 1024)
                        output.write(buffer, 0, size)
                    }
                }
            }
            val metadata = requireNotNull(SystemFontsBridge.inspectImportedFont(staged, name))
            val index = metadata.getValue("index") as Int
            if (Build.VERSION.SDK_INT >= 26) {
                requireNotNull(Typeface.Builder(staged).setTtcIndex(index).build())
            }
            val family = metadata.getValue("name") as String
            // Files of the same family share an entry, even if the picker adds a suffix.
            val base = family.replace(Regex("""[/\\\p{Cntrl}]"""), "_").take(60)
            val saved = File(directory, "$base.$extension")
            check(staged.renameTo(saved))
            return family
        } finally {
            staged.delete()
        }
    }

    private companion object {
        val formats = setOf("ttf", "otf", "ttc")
    }
}
