package com.example.myflutter

import android.content.Context
import org.json.JSONObject
import java.nio.ByteBuffer
import java.nio.ByteOrder

internal data class PhoneCity(
    val id: String,
    val province: String,
    val city: String,
    val areaCodes: List<String>,
)

internal data class PhoneAttributionInfo(
    val province: String,
    val city: String,
    val carrier: String,
)

internal data class PhoneCityCatalog(
    val version: String,
    val updated: String,
    val source: String,
    val license: String,
    val cities: List<PhoneCity>,
    val areaToCities: Map<String, Set<String>>,
    val areaCodesLongestFirst: List<String>,
) {
    companion object {
        val EMPTY = PhoneCityCatalog(
            version = "",
            updated = "",
            source = "",
            license = "",
            cities = emptyList(),
            areaToCities = emptyMap(),
            areaCodesLongestFirst = emptyList(),
        )
    }
}

internal object PhoneNumberDb {
    private const val PHONE_DAT = "phone_location/phone.dat"
    private const val PATCH_DAT = "phone_location/patch.dat"
    private const val CITIES_JSON = "phone_location/cities.json"
    private val areaCodePattern = Regex("^0\\d{2,3}$")

    private var phoneData: PhoneData? = null
    private var patchData: PhoneData? = null
    private var phoneDataFailed = false
    private var patchDataFailed = false
    private var catalogCache: PhoneCityCatalog? = null

    @Synchronized
    fun catalog(context: Context): PhoneCityCatalog {
        catalogCache?.let { return it }
        val loaded = try {
            parseCatalog(
                context.assets.open(CITIES_JSON).use { it.readBytes() }.toString(Charsets.UTF_8),
            )
        } catch (_: Exception) {
            PhoneCityCatalog.EMPTY
        }
        catalogCache = loaded
        return loaded
    }

    @Synchronized
    fun warmUp(context: Context) {
        catalog(context)
        phoneData(context)
        patchData(context)
    }

    fun mobileCity(context: Context, prefix7: String): String? {
        if (prefix7.length != 7 || prefix7[0] != '1') return null
        return lookup(context, prefix7) { it.lookupCityId(prefix7) }
    }

    fun mobileAttribution(context: Context, prefix7: String): PhoneAttributionInfo? {
        if (prefix7.length != 7 || prefix7[0] != '1') return null
        return lookup(context, prefix7) { it.lookupAttribution(prefix7) }
    }

    /// Queries the bundled database first, then the patch database with
    /// segments that are missing upstream (see tool/generate_phone_patch.py).
    private fun <T> lookup(
        context: Context,
        prefix7: String,
        query: (PhoneData) -> T?,
    ): T? {
        val database = phoneData(context)
        val found = database?.let {
            try {
                query(it)
            } catch (_: Exception) {
                null
            }
        }
        if (found != null) return found
        val patch = patchData(context) ?: return null
        return try {
            query(patch)
        } catch (_: Exception) {
            null
        }
    }

    fun landlineCities(context: Context, canonicalNumber: String): Set<String> {
        val loaded = try {
            catalog(context)
        } catch (_: Exception) {
            return emptySet()
        }
        val areaCode = loaded.areaCodesLongestFirst.firstOrNull {
            canonicalNumber.length > it.length && canonicalNumber.startsWith(it)
        } ?: return emptySet()
        return loaded.areaToCities[areaCode].orEmpty()
    }

    fun attributionLabel(context: Context, rawNumber: String): String {
        val digits = rawNumber.filter { it in '0'..'9' }
        val local = when {
            digits.length == 14 && digits.startsWith("0086") -> digits.substring(4)
            digits.length == 13 && digits.startsWith("86") -> digits.substring(2)
            else -> digits
        }
        if (local.length == 11 && local.startsWith("1")) {
            val info = mobileAttribution(context, local.substring(0, 7)) ?: return ""
            return when {
                info.province.isEmpty() -> info.carrier
                info.carrier.isEmpty() -> if (info.city.isEmpty() || info.city == info.province) {
                    info.province
                } else {
                    "${info.province} ${info.city}"
                }
                info.city.isEmpty() || info.city == info.province ->
                    "${info.province} ${info.carrier}"
                else -> "${info.province} ${info.city} ${info.carrier}"
            }
        }
        if (local.startsWith("0")) {
            val city = landlineCities(context, local).firstOrNull() ?: return ""
            val parts = city.split('|', limit = 2)
            if (parts.size < 2) return ""
            return if (parts[0] == parts[1]) parts[0] else "${parts[0]} ${parts[1]}"
        }
        return ""
    }

    @Synchronized
    private fun phoneData(context: Context): PhoneData? {
        phoneData?.let { return it }
        if (phoneDataFailed) return null
        return try {
            val loaded = PhoneData(
                context.assets.open(PHONE_DAT).use { it.readBytes() },
            )
            phoneData = loaded
            loaded
        } catch (_: Exception) {
            phoneDataFailed = true
            null
        }
    }

    @Synchronized
    private fun patchData(context: Context): PhoneData? {
        patchData?.let { return it }
        if (patchDataFailed) return null
        return try {
            val loaded = PhoneData(
                context.assets.open(PATCH_DAT).use { it.readBytes() },
            )
            patchData = loaded
            loaded
        } catch (_: Exception) {
            // The patch is optional; older builds may not ship it.
            patchDataFailed = true
            null
        }
    }

    private fun parseCatalog(json: String): PhoneCityCatalog {
        val root = JSONObject(json)
        val array = root.optJSONArray("cities") ?: return PhoneCityCatalog.EMPTY
        val cities = ArrayList<PhoneCity>(array.length())
        val areaToCities = LinkedHashMap<String, MutableSet<String>>()
        for (index in 0 until array.length()) {
            val item = array.optJSONObject(index) ?: continue
            val id = item.optString("id").trim()
            val province = item.optString("province").trim()
            val city = item.optString("city").trim()
            if (id.isEmpty() || province.isEmpty() || city.isEmpty()) continue
            val codesArray = item.optJSONArray("areaCodes")
            val codes = ArrayList<String>()
            if (codesArray != null) {
                for (codeIndex in 0 until codesArray.length()) {
                    val code = codesArray.optString(codeIndex).trim()
                    if (areaCodePattern.matches(code) && code !in codes) codes.add(code)
                }
            }
            cities.add(PhoneCity(id, province, city, codes))
            for (code in codes) {
                areaToCities.getOrPut(code) { LinkedHashSet() }.add(id)
            }
        }
        return PhoneCityCatalog(
            version = root.optString("version"),
            updated = root.optString("updated"),
            source = root.optString("source"),
            license = root.optString("license"),
            cities = cities,
            areaToCities = areaToCities.mapValues { it.value.toSet() },
            areaCodesLongestFirst = areaToCities.keys.sortedByDescending { it.length },
        )
    }

    private class PhoneData(bytes: ByteArray) {
        private val buffer: ByteBuffer =
            ByteBuffer.wrap(bytes).asReadOnlyBuffer().order(ByteOrder.LITTLE_ENDIAN)
        private val indexStart: Int =
            if (bytes.size >= 8) buffer.getInt(4) else 0
        private val count: Int =
            if (indexStart in 8 until bytes.size) (bytes.size - indexStart) / 9 else 0

        fun lookupCityId(prefix7: String): String? {
            val key = prefix7.toIntOrNull() ?: return null
            var low = 0
            var high = count - 1
            while (low <= high) {
                val middle = (low + high) ushr 1
                val position = indexStart + middle * 9
                val prefix = buffer.getInt(position)
                when {
                    prefix == key -> return recordCityId(buffer.getInt(position + 4))
                    prefix < key -> low = middle + 1
                    else -> high = middle - 1
                }
            }
            return null
        }

        fun lookupAttribution(prefix7: String): PhoneAttributionInfo? {
            val key = prefix7.toIntOrNull() ?: return null
            var low = 0
            var high = count - 1
            while (low <= high) {
                val middle = (low + high) ushr 1
                val position = indexStart + middle * 9
                val prefix = buffer.getInt(position)
                when {
                    prefix == key -> return recordAttribution(
                        buffer.getInt(position + 4),
                        buffer.get(position + 8).toInt(),
                    )
                    prefix < key -> low = middle + 1
                    else -> high = middle - 1
                }
            }
            return null
        }

        private fun recordAttribution(offset: Int, carrierCode: Int): PhoneAttributionInfo? {
            val carrier = when (carrierCode) {
                1, 6 -> "移动"
                2, 5 -> "联通"
                3, 4 -> "电信"
                7, 8 -> "广电"
                else -> return null
            }
            if (offset < 8 || offset >= indexStart) return null
            var end = offset
            while (end < indexStart && buffer.get(end) != 0.toByte()) end++
            val raw = ByteArray(end - offset) { buffer.get(offset + it) }
            val parts = String(raw, Charsets.UTF_8).split('|', limit = 3)
            if (parts.size < 2 || parts[0].isBlank() || parts[1].isBlank()) return null
            return PhoneAttributionInfo(parts[0].trim(), parts[1].trim(), carrier)
        }

        private fun recordCityId(offset: Int): String? {
            if (offset < 8 || offset >= indexStart) return null
            var end = offset
            while (end < indexStart && buffer.get(end) != 0.toByte()) end++
            val raw = ByteArray(end - offset) { buffer.get(offset + it) }
            val parts = String(raw, Charsets.UTF_8).split('|', limit = 3)
            if (parts.size < 2 || parts[0].isBlank() || parts[1].isBlank()) return null
            return "${parts[0]}|${parts[1]}"
        }
    }
}
