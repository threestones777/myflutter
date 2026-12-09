package com.example.myflutter

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class PhoneNumberNormalizerTest {
    @Test
    fun normalizesCommonIncomingFormats() {
        assertEquals("13800138000", PhoneNumberNormalizer.normalizeIncoming("+86 138 0013 8000"))
        assertEquals("13800138000", PhoneNumberNormalizer.normalizeIncoming("+86-138-0013-8000"))
        assertEquals("13800138000", PhoneNumberNormalizer.normalizeIncoming("0086 13800138000"))
        assertEquals("13800138000", PhoneNumberNormalizer.normalizeIncoming("8613800138000"))
        assertEquals("01012345678", PhoneNumberNormalizer.normalizeIncoming("+86 10 1234 5678"))
        assertEquals("075512345678", PhoneNumberNormalizer.normalizeIncoming("+86 755 1234 5678"))
        assertEquals("4001234567", PhoneNumberNormalizer.normalizeIncoming("+86 400 123 4567"))
        assertEquals("10016", PhoneNumberNormalizer.normalizeIncoming("10016"))
    }

    @Test
    fun rejectsMissingOrNonNumericNumbers() {
        assertNull(PhoneNumberNormalizer.normalizeIncoming(null))
        assertNull(PhoneNumberNormalizer.normalizeIncoming(""))
        assertNull(PhoneNumberNormalizer.normalizeIncoming("anonymous"))
        assertNull(PhoneNumberNormalizer.normalizeIncoming("+"))
    }

    @Test
    fun validatesUserEnteredNumbers() {
        assertEquals("10016", PhoneNumberNormalizer.normalizeUserNumber("10016"))
        assertEquals("4008", PhoneNumberNormalizer.normalizeUserNumber("4008"))
        assertEquals("13800138000", PhoneNumberNormalizer.normalizeUserNumber("+86 13800138000"))
        assertEquals("02112345678", PhoneNumberNormalizer.normalizeUserNumber("+86 21 12345678"))
        assertNull(PhoneNumberNormalizer.normalizeUserNumber("12"))
    }
}

class CallBlockerMatcherTest {
    private val enabled = CallBlockerConfig(
        enabled = true,
        prefixes = emptyList(),
        exactNumbers = emptySet(),
    )

    @Test
    fun disabledConfigAllowsEverything() {
        val config = enabled.copy(enabled = false, exactNumbers = setOf("10016"))
        assertNull(match("10016", config))
    }

    @Test
    fun defaultConfigBlocks17x400And10016() {
        val config = CallBlockerConfig(enabled = true)
        assertEquals("17", match("17012345678", config)?.detail)
        assertEquals("400", match("4001234567", config)?.detail)
        assertEquals(CallBlockerRule.EXACT, match("10016", config)?.rule)
        assertNull(match("13800138000", config))
    }

    @Test
    fun whitelistWinsOverEveryRule() {
        val config = enabled.copy(
            exactNumbers = setOf("13800138000"),
            prefixes = listOf("17"),
            whitelist = setOf("17012345678"),
            citiesMobile = setOf("浙江|杭州"),
        )
        assertNull(match("17012345678", config))
        assertEquals(CallBlockerRule.EXACT, match("13800138000", config)?.rule)
    }

    @Test
    fun matchesExactNumbers() {
        val config = enabled.copy(exactNumbers = setOf("10016"))
        assertEquals(CallBlockerRule.EXACT, match("10016", config)?.rule)
        assertNull(match("10017", config))
    }

    @Test
    fun matchesCustomPrefixesAndKeepsTheLongestOne() {
        val config = enabled.copy(prefixes = listOf("95", "955", "010"))
        assertEquals(CallBlockerRule.PREFIX, match("95512345", config)?.rule)
        assertEquals("955", match("95512345", config)?.detail)
        assertEquals("95", match("9512345", config)?.detail)
        assertEquals("010", match("01012345678", config)?.detail)
        assertNull(match("13800138000", config))
    }

    @Test
    fun prefixesMatchNumbersOfAnyLength() {
        val config = enabled.copy(prefixes = listOf("4008", "4001234567"))
        assertEquals("4008", match("4008123456", config)?.detail)
        assertNull(match("4009123456", config))
        assertEquals("4001234567", match("4001234567", config)?.detail)
    }

    @Test
    fun keepsPrefixRulesAheadOfCityRules() {
        val config = enabled.copy(
            prefixes = listOf("17"),
            citiesMobile = setOf("浙江|杭州"),
        )
        assertEquals(CallBlockerRule.PREFIX, match("17012345678", config)?.rule)
    }

    @Test
    fun sanitizesCustomPrefixes() {
        assertEquals(
            listOf("95", "010"),
            CallBlockerConfig.sanitizePrefixes(
                listOf("95", "0 10", "1", "12345678901", "abc", null, 95),
            ),
        )
    }

    @Test
    fun matchesSelectedCityForMobileAttribution() {
        val config = enabled.copy(citiesMobile = setOf("浙江|杭州"))
        val hit = CallBlockerMatcher.match(
            number = "17012345678",
            config = config,
            mobileCity = { prefix -> if (prefix == "1701234") "浙江|杭州" else null },
            landlineCities = { emptySet() },
        )
        assertEquals(CallBlockerRule.CITY_MOBILE, hit?.rule)
        assertEquals("浙江|杭州", hit?.detail)
    }

    @Test
    fun unknownAttributionFallsThroughToAllow() {
        val config = enabled.copy(citiesMobile = setOf("北京|北京"))
        val hit = CallBlockerMatcher.match(
            number = "13800000000",
            config = config,
            mobileCity = { null },
            landlineCities = { emptySet() },
        )
        assertNull(hit)
    }

    @Test
    fun matchesSelectedCityLandlineByAreaCode() {
        val config = enabled.copy(citiesLandline = setOf("广东|深圳"))
        val hit = CallBlockerMatcher.match(
            number = "075512345678",
            config = config,
            mobileCity = { null },
            landlineCities = { number ->
                if (number.startsWith("0755")) setOf("广东|深圳") else emptySet()
            },
        )
        assertEquals(CallBlockerRule.CITY_LANDLINE, hit?.rule)
        assertEquals("广东|深圳", hit?.detail)
    }

    @Test
    fun cityLookupsAreSkippedWhenNoCityRulesAreSelected() {
        val config = enabled.copy(prefixes = listOf("95"))
        var lookups = 0
        val hit = CallBlockerMatcher.match(
            number = "13800138000",
            config = config,
            mobileCity = { lookups++; null },
            landlineCities = { lookups++; emptySet() },
        )
        assertNull(hit)
        assertTrue(lookups == 0)
    }

    private fun match(
        number: String,
        config: CallBlockerConfig,
    ): BlockHit? = CallBlockerMatcher.match(
        number = number,
        config = config,
        mobileCity = { null },
        landlineCities = { emptySet() },
    )
}
