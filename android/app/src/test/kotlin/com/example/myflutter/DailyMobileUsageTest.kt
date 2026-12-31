package com.example.myflutter

import java.time.LocalDateTime
import java.util.TimeZone
import org.junit.Assert.assertEquals
import org.junit.Assert.assertThrows
import org.junit.Test

class DailyMobileUsageTest {
    private val shanghai = TimeZone.getTimeZone("Asia/Shanghai")

    private fun millis(dateTime: String, zone: TimeZone = shanghai) =
        LocalDateTime.parse(dateTime).atZone(zone.toZoneId()).toInstant().toEpochMilli()

    @Test
    fun startsAtLocalMonthBoundaryAndEndsAtCurrentTime() {
        val now = millis("2027-01-02T11:30:59")
        var lastEnd = millis("2027-01-01T00:00")
        val data = DailyMobileUsage.collect(now, shanghai) { start, end ->
            assertEquals(lastEnd, start)
            lastEnd = end
            3_000_000_000L to (end - start)
        }
        assertEquals(listOf("2027-01-01", "2027-01-02"), data.map { it["date"] })
        assertEquals(now, lastEnd)
        assertEquals(3_000_000_000L, data.last()["rxBytes"])
        assertEquals(now - millis("2027-01-02T00:00"), data.last()["txBytes"])
    }

    @Test
    fun includesEveryDayThroughLeapDayAndLongMonthEnd() {
        for ((month, count) in listOf("2024-02" to 29, "2026-12" to 31)) {
            val now = millis("$month-${count}T18:00")
            var lastEnd = millis("$month-01T00:00")
            val data = DailyMobileUsage.collect(now, shanghai) { start, end ->
                assertEquals(lastEnd, start)
                lastEnd = end
                1L to 2L
            }
            assertEquals(
                (1..count).map { "$month-${it.toString().padStart(2, '0')}" },
                data.map { it["date"] },
            )
            assertEquals(now, lastEnd)
        }
    }

    @Test
    fun firstDayAtMidnightDoesNotQueryPreviousMonthOrEmptyInterval() {
        val data = DailyMobileUsage.collect(millis("2024-03-01T00:00"), shanghai) { _, _ ->
            error("Expected no query at midnight")
        }
        assertEquals(mapOf("date" to "2024-03-01", "rxBytes" to 0L, "txBytes" to 0L), data.single())
    }

    @Test
    fun calibrationAddsOnePartialQueryWithoutChangingDailyChart() {
        val now = millis("2026-12-03T11:00")
        val calibratedAt = millis("2026-12-02T14:57")
        val intervals = mutableListOf<Pair<Long, Long>>()
        val data = DailyMobileUsage.collect(now, shanghai, calibratedAt) { start, end ->
            intervals.add(start to end)
            if (start == calibratedAt) 3_000_000_000L to 50L else 4_000_000_000L to 100L
        }
        assertEquals(4, intervals.size)
        assertEquals(calibratedAt to millis("2026-12-03T00:00"), intervals.single { it.first == calibratedAt })
        assertEquals(listOf(null, 3_000_000_050L, null), data.map { it["afterBytes"] })
        assertEquals(List(3) { 4_000_000_000L }, data.map { it["rxBytes"] })
        assertEquals(List(3) { 100L }, data.map { it["txBytes"] })
    }

    @Test
    fun midnightAndCurrentTimeUseExistingTotalsWithoutExtraQueries() {
        val midnight = millis("2026-12-02T00:00")
        val now = millis("2026-12-02T12:34")
        fun after(at: Long, until: Long = now): List<Any?> {
            var calls = 0
            val data = DailyMobileUsage.collect(until, shanghai, at) { start, end ->
                check(start < end && end <= until)
                calls++
                10L to 2L
            }
            assertEquals(if (until == midnight) 1 else 2, calls)
            return data.map { it["afterBytes"] }
        }
        assertEquals(listOf(null, 12L), after(midnight))
        assertEquals(listOf(null, 0L), after(midnight, midnight))
        assertEquals(listOf(null, 0L), after(now))
        assertEquals(listOf(null, null), after(now + 1))
        assertEquals(listOf(null, null), after(millis("2026-11-30T23:59")))
    }

    @Test
    fun todaysPartialUsageStopsAtNowAndCannotExceedTheDay() {
        val now = millis("2026-12-01T12:34")
        val at = millis("2026-12-01T12:00")
        val data = DailyMobileUsage.collect(now, shanghai, at) { start, end ->
            assertEquals(now, end)
            if (start == at) 10L to 4L else 10L to 2L
        }
        assertEquals(12L, data.single()["afterBytes"])
        assertThrows(IllegalStateException::class.java) {
            DailyMobileUsage.collect(now, shanghai, at) { start, _ ->
                if (start == at) -1L to 2L else 10L to 2L
            }
        }
    }

    @Test
    fun daylightSavingChangesUseLocalDayLengths() {
        val zone = TimeZone.getTimeZone("America/New_York")
        for ((today, hours) in listOf("2026-03-09" to 23, "2026-11-02" to 25)) {
            val now = millis("${today}T09:00", zone)
            val data = DailyMobileUsage.collect(now, zone) { start, end -> (end - start) to 0L }
            assertEquals(hours * 3_600_000L, data[data.lastIndex - 1]["rxBytes"])
            assertEquals(9 * 3_600_000L, data.last()["rxBytes"])
        }
    }

    @Test
    fun failedStatsAreNotReportedAsZeroUsage() {
        assertThrows(SecurityException::class.java) {
            DailyMobileUsage.collect(millis("2026-12-28T16:30"), shanghai) { _, _ ->
                throw SecurityException()
            }
        }
        assertThrows(IllegalStateException::class.java) {
            DailyMobileUsage.collect(millis("2026-12-28T16:30"), shanghai) { _, _ -> -1L to 0L }
        }
    }
}
