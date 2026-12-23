package com.elgenius.fajralarm.fajr_alarm

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Test

class RingSessionPolicyTest {
    private val start = 100_000_000L
    private val minute = 60_000L
    private val medium = Occurrence("asr", start, "medium")
    private val light = Occurrence("dhuhr", start, "light")

    private fun thirdRing(): RingSession {
        val first = RingSessionPolicy.ring(null, medium, start)
        val second = RingSessionPolicy.ring(first, medium, start + 5 * minute)
        return RingSessionPolicy.ring(second, medium, start + 10 * minute)
    }

    @Test
    fun ignoredMediumRingsAgainFiveMinutesAfterItStarted() {
        val session = RingSessionPolicy.ring(null, medium, start)

        assertEquals(start + 5 * minute, session.followUpAtEpochMillis)
        assertEquals(true, session.followUpRings)
    }

    @Test
    fun ignoringTheThirdRingIsMissedAfterOneMinute() {
        val third = thirdRing()

        assertEquals(start + 11 * minute, third.followUpAtEpochMillis)
        assertEquals(SessionStep(null, "missed"), RingSessionPolicy.followUp(third, start + 11 * minute))
    }

    @Test
    fun mediumCanBeSnoozedTwiceOnly() {
        val first = RingSessionPolicy.ring(null, medium, start)

        assertEquals(true, RingSessionPolicy.canSnooze(first))
        assertFalse(RingSessionPolicy.canSnooze(thirdRing()))
    }

    @Test
    fun stoppingAMediumRingKeepsTheNextOne() {
        val first = RingSessionPolicy.ring(null, medium, start)

        val step = RingSessionPolicy.stop(first)

        assertNull(step.outcome)
        assertEquals(start + 5 * minute, step.session?.followUpAtEpochMillis)
    }

    @Test
    fun stoppingTheThirdMediumRingIsMissed() {
        assertEquals("missed", RingSessionPolicy.stop(thirdRing()).outcome)
    }

    @Test
    fun stopEndsALightAlarm() {
        val session = RingSessionPolicy.ring(null, light, start)

        assertEquals(SessionStep(null, "stopped"), RingSessionPolicy.stop(session))
    }

    @Test
    fun lightSnoozesWithoutALimit() {
        var session = RingSessionPolicy.ring(null, light, start)
        repeat(6) {
            val snoozed = RingSessionPolicy.snooze(session, start).session!!
            session = RingSessionPolicy.followUp(snoozed, start).session!!
        }

        assertEquals(true, RingSessionPolicy.canSnooze(session))
    }

    @Test
    fun ignoredLightAlarmIsMissedWhenItFallsSilent() {
        val session = RingSessionPolicy.ring(null, light, start)

        assertEquals(start + 5 * minute, session.followUpAtEpochMillis)
        assertEquals("missed", RingSessionPolicy.followUp(session, start + 5 * minute).outcome)
    }

    @Test
    fun openingTheChallengeDoesNotUseARing() {
        val first = RingSessionPolicy.ring(null, medium, start)

        val held = RingSessionPolicy.hold(first, start + minute).session!!

        assertEquals(1, held.ringsUsed)
        assertEquals(start + 6 * minute, held.followUpAtEpochMillis)
    }

    @Test
    fun leavingTheChallengeRingsFiveMinutesLater() {
        val held = RingSessionPolicy.hold(RingSessionPolicy.ring(null, medium, start), start).session!!

        val left = RingSessionPolicy.leave(held, start + 2 * minute).session!!

        assertEquals(start + 7 * minute, left.followUpAtEpochMillis)
    }

    @Test
    fun leavingTheChallengeAfterTheThirdRingIsMissed() {
        val held = RingSessionPolicy.hold(thirdRing(), start + 10 * minute).session!!

        assertEquals("missed", RingSessionPolicy.leave(held, start + 12 * minute).outcome)
    }

    @Test
    fun aRingCutOffByARebootStartsAgainWithoutBeingCountedTwice() {
        val first = RingSessionPolicy.ring(null, medium, start)

        val restored = RingSessionPolicy.restore(first, start + 20_000).session!!
        val rung = RingSessionPolicy.followUp(restored, start + 21_000).session!!

        assertEquals(1, rung.ringsUsed)
    }

    @Test
    fun aWaitingSessionKeepsItsNextRingAcrossAReboot() {
        val first = RingSessionPolicy.ring(null, medium, start)

        val restored = RingSessionPolicy.restore(first, start + 2 * minute).session!!

        assertEquals(start + 5 * minute, restored.followUpAtEpochMillis)
    }

    @Test
    fun aSessionLongOverdueAtBootIsMissed() {
        val first = RingSessionPolicy.ring(null, medium, start)

        assertEquals("missed", RingSessionPolicy.restore(first, start + 60 * minute).outcome)
    }

    @Test
    fun aSessionWhoseExpiryWasLostEndsAsMissed() {
        val third = thirdRing()

        assertEquals("missed", RingSessionPolicy.reconcile(third, start + 20 * minute)?.outcome)
    }

    @Test
    fun aFollowUpStillOnItsWayIsLeftAlone() {
        val first = RingSessionPolicy.ring(null, medium, start)

        assertNull(RingSessionPolicy.reconcile(first, start + 5 * minute + 5_000))
    }

    @Test
    fun aRingUnderAStrictAlarmIsNotUsedUp() {
        val waiting = RingSessionPolicy.waitBehindStrict(null, medium, start).session!!

        assertEquals(0, waiting.ringsUsed)
        assertEquals(start + 5 * minute, waiting.followUpAtEpochMillis)
        assertEquals(1, RingSessionPolicy.followUp(waiting, start + 5 * minute).session?.ringsUsed)
    }

    @Test
    fun aRingAlreadySoundingIsNotStartedAgainByASecondBootBroadcast() {
        val first = RingSessionPolicy.ring(null, medium, start)

        assertEquals(SessionStep(first), RingSessionPolicy.restore(first, start + 2_000, first.key))
    }
}
