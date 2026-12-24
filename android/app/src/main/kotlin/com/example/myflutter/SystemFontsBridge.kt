package com.example.myflutter

import android.util.Log
import android.util.Xml
import org.xmlpull.v1.XmlPullParser
import java.io.File
import java.io.FileInputStream
import java.io.RandomAccessFile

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
        "/data/fonts",
    )

    private val FONT_XMLS = listOf(
        "/system/etc/font_fallback.xml",
        "/system/etc/fonts.xml",
        "/system_ext/etc/font_fallback.xml",
        "/system_ext/etc/fonts.xml",
        "/product/etc/font_fallback.xml",
        "/product/etc/fonts.xml",
    )

    private val SIMPLIFIED_PATTERN = Regex(
        "(?i)(^|[\\s_-])(sc|cn|hans|simplified|gb)([\\s_-]|\$)",
    )

    @Volatile
    private var cached: List<Map<String, Any>>? = null

    fun listFonts(): List<Map<String, Any>> {
        cached?.let { return it }
        synchronized(this) {
            cached?.let { return it }
            val fonts = try {
                scan()
            } catch (error: Exception) {
                Log.w(TAG, "Could not enumerate the system fonts", error)
                emptyList()
            }
            cached = fonts
            return fonts
        }
    }

    private data class Hint(
        val order: Int,
        val zhHans: Boolean,
        val index: Int,
    )

    private data class TableInfo(
        val offset: Long,
        val length: Long,
    )

    private data class Entry(
        val id: String,
        val name: String,
        val path: String,
        val index: Int,
        val hintOrder: Int,
        val zhFace: Boolean,
        val weightDistance: Int,
    )

    private fun scan(): List<Map<String, Any>> {
        val hints = parseHints()
        val chosen = HashMap<String, Entry>()
        for (path in FONT_DIRS) {
            val dir = File(path)
            if (!dir.isDirectory || !dir.canRead()) continue
            val files = dir.listFiles() ?: continue
            for (file in files) {
                if (!file.isFile || !file.canRead()) continue
                val extension = file.name.substringAfterLast('.', "").lowercase()
                if (extension != "ttf" && extension != "otf" && extension != "ttc") continue
                val entries = inspectFile(file, hints[file.absolutePath].orEmpty())
                val entry = pickFace(entries) ?: continue
                val existing = chosen[entry.name]
                if (existing == null || better(entry, existing)) {
                    chosen[entry.name] = entry
                }
            }
        }
        return chosen.values
            .sortedWith(compareBy<Entry>({ it.hintOrder }, { it.name.lowercase() }))
            .map { entry ->
                mapOf(
                    "id" to entry.id,
                    "name" to entry.name,
                    "path" to entry.path,
                    "index" to entry.index,
                )
            }
    }

    private fun better(candidate: Entry, current: Entry): Boolean {
        if (candidate.hintOrder != current.hintOrder) {
            return candidate.hintOrder < current.hintOrder
        }
        if (candidate.zhFace != current.zhFace) return candidate.zhFace
        if (candidate.weightDistance != current.weightDistance) {
            return candidate.weightDistance < current.weightDistance
        }
        return candidate.path < current.path
    }

    private fun pickFace(entries: List<Entry>): Entry? {
        if (entries.isEmpty()) return null
        val hinted = entries.filter { it.hintOrder != Int.MAX_VALUE }
        if (hinted.isNotEmpty()) {
            return hinted.minWithOrNull(
                compareBy<Entry>({ it.hintOrder }, { it.weightDistance }, { it.index }),
            )
        }
        val simplified = entries.filter { it.zhFace }
        val pool = if (simplified.isNotEmpty()) simplified else entries
        return pool.minWithOrNull(
            compareBy<Entry>({ it.weightDistance }, { it.index }),
        )
    }

    private fun inspectFile(file: File, hints: List<Hint>): List<Entry> {
        val entries = ArrayList<Entry>()
        try {
            RandomAccessFile(file, "r").use { raf ->
                val count = faceCount(raf)
                if (count <= 0) return entries
                val zhHints = hints.filter { it.zhHans && it.index in 0 until count }
                val indices = if (zhHints.isNotEmpty()) {
                    zhHints.map { it.index }.distinct()
                } else {
                    (0 until count).toList()
                }
                for (index in indices) {
                    inspectFace(file, raf, index, zhHints)?.let(entries::add)
                }
            }
        } catch (error: Exception) {
            Log.w(TAG, "Could not inspect ${file.name}", error)
        }
        return entries
    }

    private fun inspectFace(
        file: File,
        raf: RandomAccessFile,
        index: Int,
        zhHints: List<Hint>,
    ): Entry? {
        val face = faceOffset(raf, index) ?: return null
        val tables = tableDirectory(raf, face) ?: return null
        if (!hasChineseGlyphs(raf, tables)) return null
        val names = readFamilyNames(raf, tables)
        val rawZh = names?.first
        val rawEn = names?.second
        val display = friendlyName(rawZh ?: rawEn ?: file.nameWithoutExtension)
        val hint = zhHints.firstOrNull { it.index == index }
        return Entry(
            id = "${file.absolutePath}#$index",
            name = display,
            path = file.absolutePath,
            index = index,
            hintOrder = hint?.order ?: Int.MAX_VALUE,
            zhFace = isSimplifiedName(rawZh) || isSimplifiedName(rawEn),
            weightDistance = kotlin.math.abs(readWeight(raf, tables) - 400),
        )
    }

    private fun friendlyName(raw: String): String {
        val name = raw.replace('\u0000', ' ').trim()
        val lower = name.lowercase()
        return when {
            lower.startsWith("noto sans cjk") || lower.startsWith("noto sans sc") ||
                lower.startsWith("source han sans") || name.contains("思源黑体") ||
                name.contains("思源黑體") -> "思源黑体"
            lower.startsWith("noto serif cjk") || lower.startsWith("noto serif sc") ||
                lower.startsWith("source han serif") || name.contains("思源宋体") ||
                name.contains("思源宋體") -> "思源宋体"
            else -> name
        }
    }

    private fun isSimplifiedName(name: String?): Boolean {
        if (name.isNullOrEmpty()) return false
        if (name.contains("简体") || name.contains("简")) return true
        return SIMPLIFIED_PATTERN.containsMatchIn(name)
    }

    private fun parseHints(): Map<String, List<Hint>> {
        val result = HashMap<String, MutableList<Hint>>()
        var order = 0
        for (path in FONT_XMLS) {
            val file = File(path)
            if (!file.isFile || !file.canRead()) continue
            val fontDir = File(file.parentFile?.parentFile, "fonts").path
            try {
                val parser = Xml.newPullParser()
                parser.setFeature(XmlPullParser.FEATURE_PROCESS_NAMESPACES, false)
                var currentLang: String? = null
                FileInputStream(file).use { input ->
                    parser.setInput(input, null)
                    var event = parser.eventType
                    while (event != XmlPullParser.END_DOCUMENT) {
                        if (event == XmlPullParser.START_TAG) {
                            val tag = parser.name
                            if (tag == "family" || tag == "fallback-family") {
                                currentLang = parser.getAttributeValue(null, "lang")
                                event = parser.next()
                            } else if (tag == "font" && currentLang != null) {
                                val index = parser.getAttributeValue(null, "index")
                                    ?.toIntOrNull() ?: 0
                                val reference = parser.nextText().trim()
                                val entry = Hint(order, isZhHansLang(currentLang), index)
                                order++
                                if (reference.isNotEmpty()) {
                                    val resolved = if (reference.contains('/')) {
                                        reference
                                    } else {
                                        "$fontDir/$reference"
                                    }
                                    result.getOrPut(resolved) { ArrayList() }.add(entry)
                                }
                                event = parser.eventType
                            } else {
                                event = parser.next()
                            }
                        } else if (event == XmlPullParser.END_TAG) {
                            val tag = parser.name
                            if (tag == "family" || tag == "fallback-family") {
                                currentLang = null
                            }
                            event = parser.next()
                        } else {
                            event = parser.next()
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
            when (part.trim().lowercase()) {
                "zh-hans", "zh-cn", "zh-sg", "zh-hans-cn" -> true
                else -> false
            }
        }
    }

    private fun faceCount(raf: RandomAccessFile): Int {
        val header = ByteArray(12)
        raf.seek(0)
        if (raf.read(header) < 12) return 0
        if (tag(header, 0) != "ttcf") return 1
        val count = u32(header, 8)
        return if (count in 1..64) count else 0
    }

    private fun faceOffset(raf: RandomAccessFile, index: Int): Int? {
        val header = ByteArray(12)
        raf.seek(0)
        if (raf.read(header) < 12) return null
        if (tag(header, 0) != "ttcf") return if (index == 0) 0 else null
        val count = u32(header, 8)
        if (index < 0 || index >= count) return null
        val bytes = ByteArray(4)
        raf.seek(12L + index * 4L)
        if (raf.read(bytes) < 4) return null
        return u32(bytes, 0)
    }

    private fun tableDirectory(raf: RandomAccessFile, face: Int): Map<String, TableInfo>? {
        val header = ByteArray(12)
        raf.seek(face.toLong())
        if (raf.read(header) < 12) return null
        val numTables = u16(header, 4)
        if (numTables <= 0 || numTables > 1000) return null
        val directory = ByteArray(numTables * 16)
        raf.seek(face + 12L)
        if (raf.read(directory) < directory.size) return null
        val fileLength = raf.length()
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
        raf: RandomAccessFile,
        table: TableInfo,
        limit: Int,
    ): ByteArray? {
        val length = table.length.coerceAtMost(limit.toLong()).toInt()
        if (length <= 0) return null
        val bytes = ByteArray(length)
        raf.seek(table.offset)
        val read = raf.read(bytes)
        if (read <= 0) return null
        return if (read == length) bytes else bytes.copyOf(read)
    }

    private fun hasChineseGlyphs(
        raf: RandomAccessFile,
        tables: Map<String, TableInfo>,
    ): Boolean {
        val cmap = tables["cmap"] ?: return false
        val data = readTable(raf, cmap, 1 shl 20) ?: return false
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
            if (offset < 0 || offset + 4 > data.size) continue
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

    private fun readFamilyNames(
        raf: RandomAccessFile,
        tables: Map<String, TableInfo>,
    ): Pair<String?, String?>? {
        val name = tables["name"] ?: return null
        val data = readTable(raf, name, 1 shl 18) ?: return null
        if (data.size < 6) return null
        val count = u16(data, 2).coerceAtMost(512)
        val stringsBase = u16(data, 4)
        var zh: String? = null
        var en: String? = null
        var zhTypo: String? = null
        var enTypo: String? = null
        for (i in 0 until count) {
            val at = 6 + i * 12
            if (at + 12 > data.size) break
            val platform = u16(data, at)
            val language = u16(data, at + 4)
            val nameId = u16(data, at + 6)
            if (nameId != 1 && nameId != 16) continue
            if (platform != 0 && platform != 3) continue
            val length = u16(data, at + 8)
            val start = stringsBase + u16(data, at + 10)
            if (length <= 0 || length % 2 != 0 || start + length > data.size) continue
            val text = try {
                String(data, start, length, Charsets.UTF_16BE)
                    .filter { it >= ' ' }
                    .trim()
            } catch (_: Exception) {
                continue
            }
            if (text.isEmpty()) continue
            val zhLang = platform == 3 && (language == 0x0804 || language == 0x1004)
            val enLang = (platform == 3 && language == 0x0409) || platform == 0
            if (nameId == 16) {
                if (zhLang) zhTypo = zhTypo ?: text
                else if (enLang && enTypo == null && !text.any { it.code > 0x2E7F }) {
                    enTypo = text
                }
            } else {
                if (zhLang) zh = zh ?: text
                else if (enLang && en == null && !text.any { it.code > 0x2E7F }) {
                    en = text
                }
            }
        }
        val chosenZh = zhTypo ?: zh
        val chosenEn = enTypo ?: en
        if (chosenZh == null && chosenEn == null) return null
        return chosenZh to chosenEn
    }

    private fun readWeight(raf: RandomAccessFile, tables: Map<String, TableInfo>): Int {
        val os2 = tables["OS/2"] ?: return 400
        return try {
            val bytes = ByteArray(2)
            raf.seek(os2.offset + 4)
            if (raf.read(bytes) < 2) return 400
            val weight = u16(bytes, 0)
            if (weight in 1..1000) weight else 400
        } catch (_: Exception) {
            400
        }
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
