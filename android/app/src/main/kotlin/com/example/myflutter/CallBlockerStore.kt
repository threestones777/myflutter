package com.example.myflutter

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONArray
import org.json.JSONObject
import java.util.concurrent.CopyOnWriteArraySet

internal data class BlockLogEntry(
    val time: Long,
    val number: String,
    val rule: String,
    val detail: String,
    val type: String,
    val preview: String,
    val location: String = "",
    val name: String = "",
    val needsEnrich: Boolean = false,
)

internal object CallBlockerStore {
    private const val PREFS_NAME = "call_blocker"
    private const val KEY_CONFIG = "config"
    private const val KEY_LOG = "block_log"
    private const val MAX_LOG = 100

    const val TYPE_CALL = "call"
    const val TYPE_SMS = "sms"

    private val logLock = Any()
    val listeners: MutableSet<() -> Unit> = CopyOnWriteArraySet()

    fun state(
        context: Context,
        supported: Boolean,
        roleHeld: Boolean,
        smsDefault: Boolean = false,
    ): Map<String, Any> {
        val config = config(context)
        val catalog = try {
            PhoneNumberDb.catalog(context)
        } catch (_: Exception) {
            PhoneCityCatalog.EMPTY
        }
        return mapOf(
            "supported" to supported,
            "roleHeld" to roleHeld,
            "enabled" to config.enabled,
            "prefixes" to config.prefixes,
            "exactNumbers" to config.exactNumbers.toList(),
            "whitelist" to config.whitelist.toList(),
            "citiesMobile" to config.citiesMobile.toList(),
            "citiesLandline" to config.citiesLandline.toList(),
            "keywords" to config.keywords,
            "smsDefault" to smsDefault,
            "blockLog" to loadLog(context).map { entry ->
                mapOf(
                    "time" to entry.time,
                    "number" to entry.number,
                    "rule" to entry.rule,
                    "detail" to entry.detail,
                    "type" to entry.type,
                    "preview" to entry.preview,
                    "location" to entry.location,
                    "name" to entry.name,
                )
            },
            "dataVersion" to catalog.version,
            "dataUpdated" to catalog.updated,
            "dataSource" to catalog.source,
            "dataLicense" to catalog.license,
        )
    }

    private fun loadLog(context: Context): List<BlockLogEntry> = synchronized(logLock) {
        val preferences = prefs(context)
        val stored = readLog(preferences)
        if (stored.none { it.needsEnrich }) return stored
        val enriched = stored.map { enrich(context, it) }
        writeLog(preferences, enriched)
        enriched
    }

    private fun enrich(context: Context, entry: BlockLogEntry): BlockLogEntry {
        if (!entry.needsEnrich) return entry
        var next = entry.copy(needsEnrich = false)
        if (next.location.isEmpty()) {
            val location = runCatching {
                PhoneNumberDb.attributionLabel(context, next.number)
            }.getOrDefault("")
            if (location.isNotEmpty()) next = next.copy(location = location)
        }
        if (next.name.isEmpty()) {
            val name = runCatching {
                ContactNames.lookupName(context, next.number)
            }.getOrNull().orEmpty()
            if (name.isNotEmpty()) next = next.copy(name = name)
        }
        return next
    }

    fun config(context: Context): CallBlockerConfig {
        return try {
            parseConfig(prefs(context).getString(KEY_CONFIG, null))
        } catch (_: Exception) {
            CallBlockerConfig()
        }
    }

    fun setEnabled(context: Context, enabled: Boolean): CallBlockerConfig {
        val next = config(context).copy(enabled = enabled)
        writeConfig(context, next)
        return next
    }

    fun saveRules(context: Context, arguments: Map<*, *>?): CallBlockerConfig {
        val current = config(context)
        val values = arguments ?: emptyMap<Any?, Any?>()
        val next = current.copy(
            prefixes = if (values.containsKey("prefixes")) {
                CallBlockerConfig.sanitizePrefixes(values["prefixes"] as? Iterable<*>)
            } else {
                current.prefixes
            },
            exactNumbers = if (values.containsKey("exactNumbers")) {
                CallBlockerConfig.sanitizeNumbers(values["exactNumbers"] as? Iterable<*>)
            } else {
                current.exactNumbers
            },
            whitelist = if (values.containsKey("whitelist")) {
                CallBlockerConfig.sanitizeNumbers(values["whitelist"] as? Iterable<*>)
            } else {
                current.whitelist
            },
            citiesMobile = if (values.containsKey("citiesMobile")) {
                CallBlockerConfig.sanitizeCities(values["citiesMobile"] as? Iterable<*>)
            } else {
                current.citiesMobile
            },
            citiesLandline = if (values.containsKey("citiesLandline")) {
                CallBlockerConfig.sanitizeCities(values["citiesLandline"] as? Iterable<*>)
            } else {
                current.citiesLandline
            },
            keywords = if (values.containsKey("keywords")) {
                CallBlockerConfig.sanitizeKeywords(values["keywords"] as? Iterable<*>)
            } else {
                current.keywords
            },
        )
        writeConfig(context, next)
        return next
    }

    fun readLog(context: Context): List<BlockLogEntry> = synchronized(logLock) {
        readLog(prefs(context))
    }

    fun logBlock(
        context: Context,
        number: String,
        hit: BlockHit,
        type: String = TYPE_CALL,
        preview: String = "",
        time: Long = System.currentTimeMillis(),
    ) {
        val location = runCatching {
            PhoneNumberDb.attributionLabel(context, number)
        }.getOrDefault("")
        val name = runCatching {
            ContactNames.lookupName(context, number)
        }.getOrNull().orEmpty()
        synchronized(logLock) {
            val preferences = prefs(context)
            val previous = readLog(preferences)
            val array = JSONArray()
            array.put(
                entryJson(
                    BlockLogEntry(
                        time = time,
                        number = number,
                        rule = hit.rule,
                        detail = hit.detail,
                        type = type,
                        preview = preview,
                        location = location,
                        name = name,
                    ),
                ),
            )
            previous.take(MAX_LOG - 1).forEach { entry ->
                array.put(entryJson(entry))
            }
            preferences.edit().putString(KEY_LOG, array.toString()).commit()
        }
        notifyListeners()
    }

    fun clearLog(context: Context, type: String? = null) {
        synchronized(logLock) {
            val preferences = prefs(context)
            if (type == null) {
                preferences.edit().remove(KEY_LOG).commit()
            } else {
                val kept = readLog(preferences).filter { it.type != type }
                if (kept.isEmpty()) {
                    preferences.edit().remove(KEY_LOG).commit()
                } else {
                    val array = JSONArray()
                    kept.forEach { entry -> array.put(entryJson(entry)) }
                    preferences.edit().putString(KEY_LOG, array.toString()).commit()
                }
            }
        }
        notifyListeners()
    }

    private fun writeLog(preferences: SharedPreferences, entries: List<BlockLogEntry>) {
        val array = JSONArray()
        entries.forEach { entry -> array.put(entryJson(entry)) }
        preferences.edit().putString(KEY_LOG, array.toString()).commit()
    }

    private fun entryJson(entry: BlockLogEntry): JSONObject =
        JSONObject()
            .put("time", entry.time)
            .put("number", entry.number)
            .put("rule", entry.rule)
            .put("detail", entry.detail)
            .put("type", entry.type)
            .put("preview", entry.preview)
            .put("location", entry.location)
            .put("name", entry.name)

    private fun readLog(preferences: SharedPreferences): List<BlockLogEntry> {
        val raw = preferences.getString(KEY_LOG, null) ?: return emptyList()
        return try {
            val array = JSONArray(raw)
            val entries = ArrayList<BlockLogEntry>(array.length())
            for (index in 0 until array.length()) {
                val item = array.optJSONObject(index) ?: continue
                val number = item.optString("number")
                val rule = item.optString("rule")
                if (number.isEmpty() || rule.isEmpty()) continue
                entries.add(
                    BlockLogEntry(
                        time = item.optLong("time"),
                        number = number,
                        rule = rule,
                        detail = item.optString("detail"),
                        type = item.optString("type").ifEmpty { TYPE_CALL },
                        preview = item.optString("preview"),
                        location = item.optString("location"),
                        name = item.optString("name"),
                        needsEnrich = !item.has("location") || !item.has("name"),
                    ),
                )
            }
            entries
        } catch (_: Exception) {
            emptyList()
        }
    }

    private fun parseConfig(raw: String?): CallBlockerConfig {
        if (raw.isNullOrBlank()) return CallBlockerConfig()
        val json = JSONObject(raw)
        return CallBlockerConfig(
            enabled = json.optBoolean("enabled", false),
            prefixes = CallBlockerConfig.sanitizePrefixes(
                (json.optJSONArray("prefixes")?.values() ?: emptyList()) + legacyPrefixes(json),
            ),
            exactNumbers = CallBlockerConfig.sanitizeNumbers(
                json.optJSONArray("exactNumbers")?.values(),
            ),
            whitelist = CallBlockerConfig.sanitizeNumbers(
                json.optJSONArray("whitelist")?.values(),
            ),
            citiesMobile = CallBlockerConfig.sanitizeCities(
                json.optJSONArray("citiesMobile")?.values(),
            ),
            citiesLandline = CallBlockerConfig.sanitizeCities(
                json.optJSONArray("citiesLandline")?.values(),
            ),
            keywords = CallBlockerConfig.sanitizeKeywords(
                json.optJSONArray("keywords")?.values(),
            ),
        )
    }

    private fun legacyPrefixes(json: JSONObject): List<Any?> {
        val values = ArrayList<Any?>()
        values.addAll(json.optJSONArray("segments17x")?.values() ?: emptyList())
        values.addAll(json.optJSONArray("custom400")?.values() ?: emptyList())
        if (json.optBoolean("block400", false)) values.add("400")
        return values
    }

    private fun writeConfig(context: Context, config: CallBlockerConfig) {
        val json = JSONObject()
            .put("enabled", config.enabled)
            .put("prefixes", JSONArray(config.prefixes))
            .put("exactNumbers", JSONArray(config.exactNumbers.toList()))
            .put("whitelist", JSONArray(config.whitelist.toList()))
            .put("citiesMobile", JSONArray(config.citiesMobile.toList()))
            .put("citiesLandline", JSONArray(config.citiesLandline.toList()))
            .put("keywords", JSONArray(config.keywords))
        prefs(context).edit().putString(KEY_CONFIG, json.toString()).apply()
    }

    private fun JSONArray.values(): List<Any?> =
        (0 until length()).map { opt(it) }

    private fun prefs(context: Context): SharedPreferences =
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    private fun notifyListeners() {
        listeners.forEach { listener ->
            runCatching { listener() }
        }
    }
}
