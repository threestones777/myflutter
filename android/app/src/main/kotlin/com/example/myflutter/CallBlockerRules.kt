package com.example.myflutter

import java.util.LinkedHashSet

internal object PhoneNumberNormalizer {
    private val nonDigits = Regex("[^0-9]")

    fun normalizeIncoming(raw: String?): String? {
        if (raw.isNullOrBlank()) return null
        return canonicalize(raw, raw.trimStart().startsWith("+86"))
    }

    fun normalizeUserNumber(raw: String?): String? {
        if (raw.isNullOrBlank()) return null
        val canonical = canonicalize(raw, raw.trimStart().startsWith("+86")) ?: return null
        return canonical.takeIf { it.length in 3..20 }
    }

    private fun canonicalize(raw: String, explicitPlus86: Boolean): String? {
        var digits = raw.replace(nonDigits, "")
        if (digits.isEmpty()) return null
        var strippedCountry = false
        if (digits.startsWith("0086")) {
            digits = digits.substring(4)
            strippedCountry = true
        } else if (digits.startsWith("86") && (explicitPlus86 || digits.length >= 12)) {
            digits = digits.substring(2)
            strippedCountry = true
        }
        if (digits.isEmpty() || digits.length > 20) return null
        if (digits.length == 11 && digits[0] == '1') return digits
        if (strippedCountry && digits[0] != '0' && digits.length in 10..11 &&
            !(digits.length == 10 && (digits.startsWith("400") || digits.startsWith("800")))
        ) {
            return "0$digits"
        }
        return digits
    }
}

internal object CallBlockerRule {
    const val EXACT = "exact"
    const val PREFIX = "prefix"
    const val CITY_MOBILE = "cityMobile"
    const val CITY_LANDLINE = "cityLandline"
    const val SMS_KEYWORD = "smsKeyword"
}

internal data class BlockHit(val rule: String, val detail: String)

internal data class CallBlockerConfig(
    val enabled: Boolean = false,
    val prefixes: List<String> = DEFAULT_PREFIXES,
    val exactNumbers: Set<String> = DEFAULT_EXACT_NUMBERS,
    val whitelist: Set<String> = emptySet(),
    val citiesMobile: Set<String> = emptySet(),
    val citiesLandline: Set<String> = emptySet(),
    val keywords: List<String> = emptyList(),
) {
    companion object {
        private const val MAX_NUMBERS = 200
        private const val MAX_PREFIXES = 50
        private const val MAX_CITIES = 500
        private const val MAX_KEYWORDS = 50
        private const val MAX_KEYWORD_LENGTH = 30

        val DEFAULT_PREFIXES = listOf("17", "400")
        val DEFAULT_EXACT_NUMBERS = setOf("10016")

        fun sanitizePrefixes(values: Iterable<*>?): List<String> {
            val result = LinkedHashSet<String>()
            values?.forEach { value ->
                val digits = value?.toString()?.filter { it.isDigit() } ?: return@forEach
                if (digits.length in 2..10) result.add(digits)
            }
            return result.take(MAX_PREFIXES)
        }

        fun sanitizeNumbers(values: Iterable<*>?): Set<String> {
            val result = LinkedHashSet<String>()
            values?.forEach { value ->
                val number = PhoneNumberNormalizer.normalizeUserNumber(value?.toString()) ?: return@forEach
                result.add(number)
            }
            return result.take(MAX_NUMBERS).toCollection(LinkedHashSet())
        }

        fun sanitizeCities(values: Iterable<*>?): Set<String> {
            val result = LinkedHashSet<String>()
            values?.forEach { value ->
                val id = value?.toString()?.trim() ?: return@forEach
                if (id.contains('|') && id.length in 1..80) result.add(id)
            }
            return result.take(MAX_CITIES).toCollection(LinkedHashSet())
        }

        fun sanitizeKeywords(values: Iterable<*>?): List<String> {
            val result = LinkedHashSet<String>()
            values?.forEach { value ->
                val keyword = (value as? String)?.trim() ?: return@forEach
                if (keyword.isNotEmpty() && keyword.length <= MAX_KEYWORD_LENGTH) {
                    result.add(keyword)
                }
            }
            return result.take(MAX_KEYWORDS)
        }
    }
}

internal object CallBlockerMatcher {
    fun match(
        number: String?,
        config: CallBlockerConfig,
        mobileCity: (String) -> String?,
        landlineCities: (String) -> Set<String>,
    ): BlockHit? {
        if (number == null || !config.enabled) return null
        if (number in config.whitelist) return null
        if (number in config.exactNumbers) {
            return BlockHit(CallBlockerRule.EXACT, number)
        }
        val prefix = config.prefixes
            .filter { number.startsWith(it) }
            .maxByOrNull { it.length }
        if (prefix != null) return BlockHit(CallBlockerRule.PREFIX, prefix)
        if (isMobile(number)) {
            if (config.citiesMobile.isEmpty()) return null
            val city = mobileCity(number.substring(0, 7))
            if (city != null && city in config.citiesMobile) {
                return BlockHit(CallBlockerRule.CITY_MOBILE, city)
            }
        } else if (number.startsWith("0") && config.citiesLandline.isNotEmpty()) {
            val city = landlineCities(number).firstOrNull { it in config.citiesLandline }
            if (city != null) return BlockHit(CallBlockerRule.CITY_LANDLINE, city)
        }
        return null
    }

    fun isMobile(number: String) = number.length == 11 && number[0] == '1'
}

internal object SmsBlockerMatcher {
    fun match(number: String?, body: String, config: CallBlockerConfig): BlockHit? {
        if (!config.enabled) return null
        if (number != null) {
            if (number in config.whitelist) return null
            if (number in config.exactNumbers) {
                return BlockHit(CallBlockerRule.EXACT, number)
            }
            val prefix = config.prefixes
                .filter { number.startsWith(it) }
                .maxByOrNull { it.length }
            if (prefix != null) return BlockHit(CallBlockerRule.PREFIX, prefix)
        }
        val keyword = config.keywords.firstOrNull { body.contains(it, ignoreCase = true) }
        if (keyword != null) return BlockHit(CallBlockerRule.SMS_KEYWORD, keyword)
        return null
    }
}
