package com.elgenius.fajralarm.fajr_alarm

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class OccurrenceIdentityTest {
    private val fixedCodes = setOf(1001, 1002, 1003, 4001, 4002, 4102, 4103)

    private fun key(prayer: String, at: Long, dry: Boolean = false) = OccurrenceKey(prayer, at, dry)

    @Test
    fun sameOccurrenceAlwaysGetsTheSameUriAndRequestCode() {
        val uri = OccurrenceIdentity.triggerUri(key("fajr", 1_700_000_000_000L))

        assertEquals(uri, OccurrenceIdentity.triggerUri(key("fajr", 1_700_000_000_000L)))
        assertEquals(OccurrenceIdentity.requestCode(uri), OccurrenceIdentity.requestCode(uri))
    }

    @Test
    fun differentPrayersAtTheSameTimeGetDifferentUris() {
        assertNotEquals(
            OccurrenceIdentity.triggerUri(key("fajr", 5L)),
            OccurrenceIdentity.triggerUri(key("dhuhr", 5L)),
        )
    }

    @Test
    fun snoozeAndDryRunNeverShareAnIdentityWithTheRealAlarm() {
        val real = OccurrenceIdentity.triggerUri(key("fajr", 5L))

        assertNotEquals(real, OccurrenceIdentity.snoozeUri(key("fajr", 5L)))
        assertNotEquals(real, OccurrenceIdentity.triggerUri(key("fajr", 5L, dry = true)))
    }

    @Test
    fun uriFollowsTheDocumentedShape() {
        assertEquals("fajralarm://alarm/asr/42", OccurrenceIdentity.triggerUri(key("asr", 42L)))
    }

    @Test
    fun requestCodesStayInTheReservedRangeAndAvoidFixedCodes() {
        val prayers = listOf("fajr", "dhuhr", "asr", "maghrib", "isha", "jumuah")
        val codes = prayers.flatMap { prayer ->
            (0 until 200).map { day ->
                OccurrenceIdentity.requestCode(OccurrenceIdentity.triggerUri(key(prayer, 1_700_000_000_000L + day * 86_400_000L)))
            }
        }

        assertTrue(codes.all { it in 0x20000000..0x2FFFFFFF })
        assertTrue(codes.none { it in fixedCodes })
        assertEquals(codes.size, codes.toSet().size)
    }
}
