package com.example.myflutter

import android.graphics.Paint
import android.graphics.fonts.Font
import android.graphics.fonts.FontStyle
import android.graphics.fonts.SystemFonts
import android.graphics.text.TextRunShaper
import android.os.Build
import android.util.Log
import android.util.Xml
import androidx.annotation.RequiresApi
import org.xmlpull.v1.XmlPullParser
import java.io.File
import java.io.FileInputStream
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.util.Locale
import java.util.zip.CRC32

/**
 * Enumerates the Chinese-capable fonts present on the device (system font
 * directories plus fonts.xml language hints). The app loads the chosen font
 * file itself, so only metadata needed to read and display it is returned.
 */
internal object SystemFontsBridge {
    private const val TAG = "SystemFonts"

    private val FONT_DIRS = listOf(
        "/system/fonts",
        "/system_ext/fonts",
        "/product/fonts",
        "/vendor/fonts",
    )

    private val FONT_XMLS = listOf(
        "/system/etc/font_fallback.xml",
        "/system/etc/fonts.xml",
        "/system_ext/etc/font_fallback.xml",
        "/system_ext/etc/fonts.xml",
        "/product/etc/font_fallback.xml",
        "/product/etc/fonts.xml",
        "/product/etc/fonts_customization.xml",
    )

    private val SIMPLIFIED_PATTERN = Regex(
        "(?i)(^|[\\s_-])(sc|cn|hans|simplified|gb)([\\s_-]|\$)",
    )

    private const val CURRENT_ONLY = "当前系统字体"
    private const val MAX_BYTES = 64 * 1024 * 1024
    private const val CACHE_DIR = "reader-system-fonts"
    private val zteOrder = listOf("中兴正圆", "思源黑体", "方正盛世楷体", "方正姚体")

    // Startup and resume only need the face Android actually uses, not the reader catalog.
    @Synchronized
    fun currentFont(cacheDir: File): Map<String, Any>? {
        if (Build.VERSION.SDK_INT < 31) return null
        return try {
            val font = activeFont() ?: return null
            val file = resolveFile(font, File(cacheDir, CACHE_DIR), true, MAX_BYTES.toLong()) ?: return null
            inspectActiveFace(file, font.ttcIndex)
        } catch (error: Exception) {
            Log.w(TAG, "Could not read the current system font", error)
            null
        }
    }

    internal fun inspectActiveFace(file: File, index: Int): Map<String, Any>? =
        inspectFile(file, emptyList(), activeIndex = index).firstOrNull { it.active }?.asMap()

    // A theme change can replace both the default face and the registered files.
    @Synchronized
    fun listFonts(cacheDir: File): List<Map<String, Any>> = try {
        scan(cacheDir)
    } catch (error: Exception) {
        Log.w(TAG, "Could not enumerate the system fonts", error)
        emptyList()
    }

    fun inspectImportedFont(file: File, originalName: String = file.name): Map<String, Any>? =
        inspectFile(file, emptyList(), originalName = originalName).minWithOrNull(preference)?.asMap()

    private data class Hint(val order: Int, val index: Int)

    private data class TableInfo(val offset: Long, val length: Long)

    private data class Entry(
        val name: String,
        val file: File,
        val index: Int,
        val hintOrder: Int,
        val zhFace: Boolean,
        val weightDistance: Int,
        val active: Boolean,
    ) {
        fun asMap(): Map<String, Any> = mapOf(
            "id" to "${file.absolutePath}#$index",
            "name" to name,
            "path" to file.absolutePath,
            "version" to "${file.lastModified()}-${file.length()}",
            "index" to index,
            "active" to active,
            "activeOnly" to (active && name == CURRENT_ONLY),
        )
    }

    private val preference = compareBy<Entry>(
        { !it.active }, { it.hintOrder == Int.MAX_VALUE }, { !it.zhFace },
        { it.weightDistance }, { it.hintOrder }, { it.file.path }, { it.index },
    )

    private fun scan(cacheDir: File): List<Map<String, Any>> {
        val hints = parseHints()
        val files = linkedSetOf<File>()
        for (path in FONT_DIRS) {
            val children = File(path).listFiles() ?: continue
            for (file in children) {
                if (file.extension.lowercase() in setOf("ttf", "otf", "ttc", "otc")) files.add(file)
            }
        }
        val cache = File(cacheDir, CACHE_DIR)
        val active = if (Build.VERSION.SDK_INT >= 29) {
            collectPublicFonts(files, hints, cache)
        } else null
        val entries = files.mapNotNull { file ->
            val activeIndex = active?.takeIf { it.first == file }?.second
            inspectFile(file, hints[file.absolutePath].orEmpty(), activeIndex).minWithOrNull(preference)
        }
        val zte = Build.MANUFACTURER.equals("zte", ignoreCase = true) ||
            Build.BRAND.equals("zte", ignoreCase = true) || entries.any { it.name == "中兴正圆" }
        val result = entries.sortedWith(preference).distinctBy { it.name.lowercase() }
            .filter { !zte || it.name != "思源宋体" || it.active }
            .sortedWith(compareBy<Entry>(
                { if (zte) zteOrder.indexOf(it.name).takeIf { i -> i >= 0 } ?: Int.MAX_VALUE else 0 },
                { it.hintOrder }, { it.name.lowercase() },
            ))
        val retained = result.map { it.file }.toSet()
        cache.listFiles()?.filter { it !in retained }?.forEach { it.delete() }
        return result.map { it.asMap() }
    }

    // Only a face that actually shaped the Chinese sample is the current system font.
    @RequiresApi(31)
    private fun activeFont(): Font? {
        val text = "中国小说阅读"
        val paint = Paint().apply {
            textLocale = Locale.SIMPLIFIED_CHINESE
            textSize = 24f
        }
        val glyphs = TextRunShaper.shapeTextRun(text, 0, text.length, 0, text.length, 0f, 0f, false, paint)
        if (glyphs.glyphCount() != text.length) return null
        val first = glyphs.getFont(0)
        for (i in 0 until glyphs.glyphCount()) {
            if (glyphs.getGlyphId(i) == 0) return null
            val face = glyphs.getFont(i)
            if (face.sourceIdentifier != first.sourceIdentifier || face.ttcIndex != first.ttcIndex) return null
        }
        return first
    }

    @RequiresApi(29)
    private fun collectPublicFonts(
        files: MutableSet<File>,
        hints: MutableMap<String, MutableList<Hint>>,
        cache: File,
    ): Pair<File, Int>? {
        val current = if (Build.VERSION.SDK_INT >= 31) runCatching { activeFont() }.getOrNull() else null
        val fonts = runCatching { SystemFonts.getAvailableFonts() }.getOrDefault(emptySet())
        var active: Pair<File, Int>? = null
        var cachedBytes = 0L
        for (font in listOfNotNull(current) + fonts) {
            try {
                val isCurrent = font === current
                val simplified = isZhHansLang(font.localeList.toLanguageTags())
                val file = resolveFile(font, cache, isCurrent, MAX_BYTES - cachedBytes) ?: continue
                if (files.add(file) && file.parentFile == cache) cachedBytes += file.length()
                if (simplified) hints.getOrPut(file.absolutePath) { arrayListOf() }
                    .add(Hint(Int.MAX_VALUE - 1, font.ttcIndex))
                if (isCurrent) active = file to font.ttcIndex
            } catch (error: Exception) {
                Log.w(TAG, "Could not inspect an Android font", error)
            }
        }
        return active
    }

    // Android may only expose a buffer. Cache readable Chinese faces within the same
    // size budget, using the same file and identifier for the catalog and current font.
    @RequiresApi(29)
    private fun resolveFile(font: Font, cache: File, isCurrent: Boolean, available: Long): File? {
        val file = runCatching { font.file?.takeIf { it.isFile && it.canRead() } }.getOrNull()
        if (file != null) return file
        if (!isCurrent && (font.style.slant != FontStyle.FONT_SLANT_UPRIGHT ||
                font.style.weight != FontStyle.FONT_WEIGHT_NORMAL)) return null
        val buffer = font.buffer.duplicate().apply { rewind() }
        if (buffer.remaining() !in 12..MAX_BYTES || buffer.remaining() > available) return null
        val source = FontData(buffer.limit().toLong()) { offset, bytes ->
            buffer.position(offset.toInt())
            buffer.get(bytes)
        }
        val offset = faceOffset(source, font.ttcIndex) ?: return null
        val tables = tableDirectory(source, offset) ?: return null
        if (!hasChineseGlyphs(source, tables)) return null
        buffer.rewind()
        return cacheBuffer(cache, buffer)
    }

    private fun cacheBuffer(cache: File, buffer: ByteBuffer): File {
        val checksum = CRC32().apply { update(buffer.duplicate()) }
        val target = File(cache, "face-${buffer.remaining()}-${checksum.value}.ttf")
        if (target.length() == buffer.remaining().toLong()) return target
        cache.mkdirs()
        val temp = File.createTempFile("face-", ".tmp", cache)
        try {
            temp.outputStream().channel.use { channel ->
                while (buffer.hasRemaining()) channel.write(buffer)
            }
            check(temp.renameTo(target))
            return target
        } finally {
            temp.delete()
        }
    }

    private class FontData(val length: Long, val readAt: (Long, ByteArray) -> Unit) {
        fun read(offset: Long, length: Int): ByteArray? {
            if (length <= 0 || offset < 0 || offset + length > this.length) return null
            return ByteArray(length).also { readAt(offset, it) }
        }
    }

    private fun inspectFile(
        file: File,
        hints: List<Hint>,
        activeIndex: Int? = null,
        originalName: String? = null,
    ): List<Entry> {
        if (!file.isFile || !file.canRead() || file.length() !in 12L..MAX_BYTES.toLong()) return emptyList()
        return try {
            RandomAccessFile(file, "r").use { raf ->
                val source = FontData(raf.length()) { offset, bytes -> raf.seek(offset); raf.readFully(bytes) }
                val count = faceCount(source)
                val preferred = hints.map { it.index }.filter { it in 0 until count }.toMutableSet()
                if (activeIndex != null && activeIndex in 0 until count) preferred.add(activeIndex)
                val indices = preferred.ifEmpty { (0 until count).toSet() }
                indices.mapNotNull { index ->
                    inspectFace(file, source, index, hints, index == activeIndex, originalName)
                }
            }
        } catch (error: Exception) {
            if (originalName == null) Log.w(TAG, "Could not inspect ${file.name}", error)
            emptyList()
        }
    }

    private fun inspectFace(
        file: File,
        source: FontData,
        index: Int,
        hints: List<Hint>,
        active: Boolean,
        originalName: String?,
    ): Entry? {
        val face = faceOffset(source, index) ?: return null
        val tables = tableDirectory(source, face) ?: return null
        if (!hasChineseGlyphs(source, tables)) return null
        val names = readFamilyNames(source, tables)
        val fallback = File(originalName ?: file.name).nameWithoutExtension
        val display = displayName(names, fallback, originalName != null) ?: if (active) CURRENT_ONLY else return null
        return Entry(
            name = display,
            file = file,
            index = index,
            hintOrder = hints.firstOrNull { it.index == index }?.order ?: Int.MAX_VALUE,
            zhFace = names.any { isSimplifiedName(it) },
            weightDistance = kotlin.math.abs(readWeight(source, tables) - 400),
            active = active,
        )
    }

    private val internalName = Regex("(?i)cnz[hi]?([ _-]?(regular|italic|bold|light))?")
    private val weightSuffix = Regex(
        "(?i)[ _-]+(regular|medium|thin|light|bold|heavy|black|italic|normal|semibold|常规|粗体|细体)$",
    )

    private fun friendlyName(raw: String): String? {
        val name = raw.trim().replace(weightSuffix, "").trim()
        if (name.isBlank() || internalName.matches(name)) return null
        val key = name.lowercase().replace(" ", "").replace("-", "").replace("_", "")
        return when {
            key.startsWith("notosanscjk") || key.startsWith("notosanssc") ||
                key.startsWith("sourcehansans") || name.startsWith("思源黑体") ||
                name.startsWith("思源黑體") -> "思源黑体"
            key.startsWith("notoserifcjk") || key.startsWith("notoserifsc") ||
                key.startsWith("sourcehanserif") || name.startsWith("思源宋体") ||
                name.startsWith("思源宋體") -> "思源宋体"
            key.startsWith("ztezhengyuan") || name.startsWith("中兴正圆") ||
                name.startsWith("中興正圓") -> "中兴正圆"
            key.startsWith("fzshengshikaiti") || name.startsWith("方正盛世楷体") ||
                name.startsWith("方正盛世楷體") -> "方正盛世楷体"
            key.startsWith("fzyaoti") || name.startsWith("方正姚体") ||
                name.startsWith("方正姚體") -> "方正姚体"
            else -> name
        }
    }

    internal fun displayName(names: List<String>, fallback: String, imported: Boolean): String? {
        val label = names.firstNotNullOfOrNull { friendlyName(it) }
        if (label != null) return label
        val fileName = friendlyName(fallback) ?: return null
        return fileName.takeIf { imported || it.any { c -> c in '\u3400'..'\u9fff' } }
    }

    private fun isSimplifiedName(name: String): Boolean =
        name.contains("简") || SIMPLIFIED_PATTERN.containsMatchIn(name) ||
            name.contains("CJKsc", ignoreCase = true)

    private fun parseHints(): MutableMap<String, MutableList<Hint>> {
        val result = HashMap<String, MutableList<Hint>>()
        var order = 0
        for (path in FONT_XMLS) {
            val file = File(path)
            if (!file.isFile || !file.canRead()) continue
            val fontDir = File(file.parentFile?.parentFile, "fonts")
            try {
                val parser = Xml.newPullParser()
                parser.setFeature(XmlPullParser.FEATURE_PROCESS_NAMESPACES, false)
                FileInputStream(file).use { input ->
                    parser.setInput(input, null)
                    var simplified = false
                    while (parser.next() != XmlPullParser.END_DOCUMENT) {
                        if (parser.eventType == XmlPullParser.END_TAG &&
                            parser.name in listOf("family", "fallback-family")) simplified = false
                        if (parser.eventType != XmlPullParser.START_TAG) continue
                        when (parser.name) {
                            "family", "fallback-family" ->
                                simplified = isZhHansLang(parser.getAttributeValue(null, "lang"))
                            "font" -> if (simplified) {
                                val index = parser.getAttributeValue(null, "index")?.toIntOrNull() ?: 0
                                // A variable font can contain axis children after its file name.
                                val depth = parser.depth
                                val text = StringBuilder()
                                while (parser.next() != XmlPullParser.END_DOCUMENT) {
                                    if (parser.depth == depth && parser.eventType == XmlPullParser.END_TAG) break
                                    if (parser.depth == depth && parser.eventType == XmlPullParser.TEXT) {
                                        text.append(parser.text)
                                    }
                                }
                                val reference = text.toString().trim()
                                if (reference.isBlank()) continue
                                val resolved = fontDir.resolve(reference).path
                                result.getOrPut(resolved) { ArrayList() }.add(Hint(order++, index))
                            }
                        }
                    }
                }
            } catch (error: Exception) {
                Log.w(TAG, "Could not parse $path", error)
            }
        }
        return result
    }

    private fun isZhHansLang(lang: String?): Boolean {
        if (lang.isNullOrEmpty()) return false
        return lang.split(',').any { part ->
            when (part.trim().lowercase().replace('_', '-')) {
                "zh-hans", "zh-cn", "zh-sg", "zh-hans-cn" -> true
                else -> false
            }
        }
    }

    private fun faceCount(source: FontData): Int {
        val header = source.read(0, 12) ?: return 0
        if (tag(header, 0) != "ttcf") return 1
        val count = u32(header, 8)
        return if (count in 1..64) count else 0
    }

    private fun faceOffset(source: FontData, index: Int): Int? {
        val header = source.read(0, 12) ?: return null
        if (tag(header, 0) != "ttcf") return if (index == 0) 0 else null
        val count = u32(header, 8)
        if (count !in 1..64 || index !in 0 until count) return null
        val bytes = source.read(12L + index * 4L, 4) ?: return null
        return u32(bytes, 0)
    }

    private fun tableDirectory(source: FontData, face: Int): Map<String, TableInfo>? {
        val header = source.read(face.toLong(), 12) ?: return null
        if (u32(header, 0) != 0x00010000 && tag(header, 0) !in listOf("OTTO", "true")) return null
        val numTables = u16(header, 4)
        if (numTables <= 0 || numTables > 1000) return null
        val directory = source.read(face + 12L, numTables * 16) ?: return null
        val fileLength = source.length
        val tables = HashMap<String, TableInfo>(numTables)
        for (i in 0 until numTables) {
            val at = i * 16
            val tableTag = String(directory, at, 4, Charsets.US_ASCII)
            val offset = u32(directory, at + 8).toLong() and 0xFFFFFFFFL
            val length = u32(directory, at + 12).toLong() and 0xFFFFFFFFL
            if (offset < 0 || length <= 0 || offset + length > fileLength) continue
            tables[tableTag] = TableInfo(offset, length)
        }
        return if (tables.isEmpty()) null else tables
    }

    private fun readTable(
        source: FontData,
        table: TableInfo,
        limit: Int,
    ): ByteArray? {
        val length = table.length.coerceAtMost(limit.toLong()).toInt()
        return source.read(table.offset, length)
    }

    private fun hasChineseGlyphs(
        source: FontData,
        tables: Map<String, TableInfo>,
    ): Boolean {
        val cmap = tables["cmap"] ?: return false
        val data = readTable(source, cmap, 1 shl 20) ?: return false
        if (data.size < 4) return false
        val count = u16(data, 2).coerceAtMost(64)
        var bestOffset = -1
        var bestRank = -1
        for (i in 0 until count) {
            val at = 4 + i * 8
            if (at + 8 > data.size) break
            val platform = u16(data, at)
            val encoding = u16(data, at + 2)
            val offset = u32(data, at + 4)
            if (offset < 0 || offset > data.size - 4) continue
            val format = u16(data, offset)
            val unicode = platform == 0 || (platform == 3 && (encoding == 1 || encoding == 10))
            if (!unicode || (format != 4 && format != 12)) continue
            val rank = when {
                format == 12 && platform == 3 && encoding == 10 -> 5
                format == 12 -> 4
                platform == 3 && encoding == 1 -> 3
                else -> 2
            }
            if (rank > bestRank) {
                bestRank = rank
                bestOffset = offset
            }
        }
        if (bestOffset < 0) return false
        return lookupGlyph(data, bestOffset, 0x4E2D) &&
            lookupGlyph(data, bestOffset, 0x56FD)
    }

    private fun lookupGlyph(data: ByteArray, offset: Int, codePoint: Int): Boolean {
        return when (u16(data, offset)) {
            4 -> lookupFormat4(data, offset, codePoint)
            12 -> lookupFormat12(data, offset, codePoint)
            else -> false
        }
    }

    private fun lookupFormat4(data: ByteArray, offset: Int, codePoint: Int): Boolean {
        if (codePoint > 0xFFFF || offset + 14 > data.size) return false
        val segCount = u16(data, offset + 6) / 2
        if (segCount <= 0) return false
        val endBase = offset + 14
        val startBase = endBase + segCount * 2 + 2
        val deltaBase = startBase + segCount * 2
        val rangeBase = deltaBase + segCount * 2
        if (rangeBase + segCount * 2 > data.size) return false
        for (i in 0 until segCount) {
            val end = u16(data, endBase + i * 2)
            if (codePoint > end) continue
            val start = u16(data, startBase + i * 2)
            if (codePoint < start) return false
            val delta = u16(data, deltaBase + i * 2)
            val rangeOffset = u16(data, rangeBase + i * 2)
            if (rangeOffset == 0) {
                return ((codePoint + delta) and 0xFFFF) != 0
            }
            val glyphAt = rangeBase + i * 2 + rangeOffset + (codePoint - start) * 2
            if (glyphAt + 2 > data.size) return false
            val glyph = u16(data, glyphAt)
            return glyph != 0 && ((glyph + delta) and 0xFFFF) != 0
        }
        return false
    }

    private fun lookupFormat12(data: ByteArray, offset: Int, codePoint: Int): Boolean {
        if (offset + 16 > data.size) return false
        val groups = u32(data, offset + 12)
        if (groups < 0 || offset + 16L + groups.toLong() * 12L > data.size) return false
        var low = 0
        var high = groups - 1
        while (low <= high) {
            val mid = (low + high) ushr 1
            val at = offset + 16 + mid * 12
            val start = u32(data, at)
            val end = u32(data, at + 4)
            val startGlyph = u32(data, at + 8)
            when {
                codePoint < start -> high = mid - 1
                codePoint > end -> low = mid + 1
                else -> return (startGlyph + (codePoint - start)) != 0
            }
        }
        return false
    }

    // Prefer Chinese family records (IDs 16 and 1). Some themes store their only
    // meaningful Chinese name as ID 4, or under the Unicode rather than Windows platform.
    private fun readFamilyNames(source: FontData, tables: Map<String, TableInfo>): List<String> {
        val name = tables["name"] ?: return emptyList()
        val data = readTable(source, name, 1 shl 18) ?: return emptyList()
        if (data.size < 6) return emptyList()
        val count = u16(data, 2).coerceAtMost(1024)
        val stringsBase = u16(data, 4)
        val candidates = mutableListOf<Pair<Int, String>>()
        for (i in 0 until count) {
            val at = 6 + i * 12
            if (at + 12 > data.size) break
            val platform = u16(data, at)
            if (platform != 0 && platform != 3) continue
            val language = u16(data, at + 4)
            val rank = when (u16(data, at + 6)) {
                16 -> 0
                1 -> 1
                4 -> 2
                6 -> 3
                else -> continue
            }
            val length = u16(data, at + 8)
            val start = stringsBase + u16(data, at + 10)
            if (length !in 2..512 || length % 2 != 0 || start + length > data.size) continue
            val text = String(data, start, length, Charsets.UTF_16BE).filter { it >= ' ' }.trim()
            if (text.isBlank()) continue
            val han = text.any { it in '\u3400'..'\u9fff' }
            val localeRank = when {
                han && language in listOf(0x0804, 0x1004) -> 0
                han && (platform == 0 || (language and 0x3ff) == 4 || language == 0x0409) -> 1
                platform == 0 || language == 0x0409 || (language and 0x3ff) == 4 -> 2
                else -> continue
            }
            candidates.add((localeRank * 4 + rank) to text)
        }
        return candidates.sortedBy { it.first }.map { it.second }
    }

    private fun readWeight(source: FontData, tables: Map<String, TableInfo>): Int {
        val os2 = tables["OS/2"] ?: return 400
        if (os2.length < 6) return 400
        val bytes = source.read(os2.offset + 4, 2) ?: return 400
        return u16(bytes, 0).takeIf { it in 1..1000 } ?: 400
    }

    private fun tag(bytes: ByteArray, at: Int): String =
        String(bytes, at, 4, Charsets.US_ASCII)

    private fun u16(bytes: ByteArray, at: Int): Int =
        ((bytes[at].toInt() and 0xFF) shl 8) or (bytes[at + 1].toInt() and 0xFF)

    private fun u32(bytes: ByteArray, at: Int): Int =
        ((bytes[at].toInt() and 0xFF) shl 24) or
            ((bytes[at + 1].toInt() and 0xFF) shl 16) or
            ((bytes[at + 2].toInt() and 0xFF) shl 8) or
            (bytes[at + 3].toInt() and 0xFF)
}
