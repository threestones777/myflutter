package com.example.myflutter

import java.io.ByteArrayOutputStream
import java.io.DataOutputStream
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class SystemFontsBridgeTest {
    @get:Rule val temp = TemporaryFolder()

    @Test
    fun internalCodesAreNotGuessedAsFontNames() {
        for (code in listOf("CNZ", "CNZH", "CNZI", "CNZI Italic")) {
            assertNull(SystemFontsBridge.displayName(listOf(code), code, false))
        }
        assertEquals("中兴正圆", SystemFontsBridge.displayName(listOf("中兴正圆 Regular"), "CNZ", false))
        assertEquals("思源黑体", SystemFontsBridge.displayName(listOf("Noto Sans CJK SC"), "x", false))
        assertEquals("思源宋体", SystemFontsBridge.displayName(listOf("Noto Serif CJK SC"), "x", false))
        assertEquals("方正姚体", SystemFontsBridge.displayName(listOf("FZYaoTi"), "x", false))
    }

    @Test
    fun localizedFullNameOverridesOpaqueFamilyAndFileName() {
        val file = temp.newFile("selected.ttf")
        file.writeBytes(face(listOf(16 to "CNZH", 1 to "CNZ", 4 to "方正盛世楷体 Regular")))
        val info = requireNotNull(SystemFontsBridge.inspectImportedFont(file, "other.ttf"))
        assertEquals("方正盛世楷体", info["name"])
        assertEquals("${file.absolutePath}#0", info["id"])
        assertEquals(false, info["active"])
        assertEquals(false, info["activeOnly"])
    }

    @Test
    fun selectedFileNameIsFallbackForUnnamedChineseFont() {
        val file = temp.newFile("copied.otf")
        file.writeBytes(face(listOf(1 to "CNZ")))
        val info = SystemFontsBridge.inspectImportedFont(file, "方正姚体.ttf")
        assertEquals("方正姚体", info?.get("name"))
    }

    @Test
    fun collectionSelectsSimplifiedFaceAndUsesAbsoluteTableOffsets() {
        val file = temp.newFile("sample.ttc")
        val first = face(listOf(1 to "Example TC"), base = 20)
        val second = face(listOf(1 to "Example SC"), base = 20 + first.size)
        file.writeBytes(bytes {
            writeBytes("ttcf")
            writeInt(0x10000)
            writeInt(2)
            writeInt(20)
            writeInt(20 + first.size)
            write(first)
            write(second)
        })
        val info = requireNotNull(SystemFontsBridge.inspectImportedFont(file))
        assertEquals("Example SC", info["name"])
        assertEquals(1, info["index"])
        assertEquals("${file.absolutePath}#1", info["id"])
        val current = requireNotNull(SystemFontsBridge.inspectActiveFace(file, 1))
        assertEquals(info + ("active" to true), current)
        assertEquals("${file.lastModified()}-${file.length()}", current["version"])
        assertEquals("Example TC", SystemFontsBridge.inspectActiveFace(file, 0)?.get("name"))
        assertNull(SystemFontsBridge.inspectActiveFace(file, 2))
    }

    @Test
    fun unknownCurrentFaceCanBeUsedWithoutPublishingAnInternalName() {
        val file = temp.newFile("CNZI.ttf")
        file.writeBytes(face(listOf(1 to "CNZI")))
        val current = requireNotNull(SystemFontsBridge.inspectActiveFace(file, 0))
        assertEquals(true, current["activeOnly"])
        assertEquals(true, current["active"])
        assertEquals("当前系统字体", current["name"])
        file.writeBytes(face(listOf(1 to "CNZI"), chinese = false))
        assertNull(SystemFontsBridge.inspectActiveFace(file, 0))
    }

    @Test
    fun rejectsTruncatedAndNonChineseFilesEvenWithChineseName() {
        val file = temp.newFile("方正姚体.ttf")
        file.writeBytes(byteArrayOf(0, 0, 0))
        assertNull(SystemFontsBridge.inspectImportedFont(file))
        file.writeBytes(face(listOf(1 to "方正姚体"), chinese = false))
        assertNull(SystemFontsBridge.inspectImportedFont(file))
    }

    // Only the name and cmap metadata read by the scanner are needed here.
    private fun face(
        names: List<Pair<Int, String>>,
        base: Int = 0,
        chinese: Boolean = true,
    ): ByteArray {
        val name = bytes {
            writeShort(0)
            writeShort(names.size)
            writeShort(6 + names.size * 12)
            var start = 0
            for ((id, label) in names) {
                writeShort(3)
                writeShort(1)
                writeShort(0x0804)
                writeShort(id)
                writeShort(label.length * 2)
                writeShort(start)
                start += label.length * 2
            }
            names.forEach { write(it.second.toByteArray(Charsets.UTF_16BE)) }
        }
        val cmap = bytes {
            writeShort(0)
            writeShort(1)
            writeShort(3)
            writeShort(10)
            writeInt(12)
            writeShort(12)
            writeShort(0)
            writeInt(28)
            writeInt(0)
            writeInt(1)
            writeInt(if (chinese) 0x4e00 else 0x41)
            writeInt(if (chinese) 0x9fff else 0x5a)
            writeInt(1)
        }
        return bytes {
            writeInt(0x10000)
            writeShort(2)
            write(ByteArray(6))
            var offset = base + 12 + 2 * 16
            for ((tag, table) in listOf("name" to name, "cmap" to cmap)) {
                writeBytes(tag)
                writeInt(0)
                writeInt(offset)
                writeInt(table.size)
                offset += table.size
            }
            write(name)
            write(cmap)
        }
    }

    private fun bytes(block: DataOutputStream.() -> Unit): ByteArray {
        val buffer = ByteArrayOutputStream()
        DataOutputStream(buffer).use { it.block() }
        return buffer.toByteArray()
    }
}
