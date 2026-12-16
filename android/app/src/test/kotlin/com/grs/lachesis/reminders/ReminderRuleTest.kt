package com.grs.lachesis.reminders

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import java.time.Instant
import java.time.LocalDateTime
import java.time.ZoneId
import java.time.ZonedDateTime

class ReminderRuleTest {
    private val utc = ZoneId.of("UTC")
    private val london = ZoneId.of("Europe/London")

    private fun rule(repeat: String, minute: Int = 450, mask: Int = 0, interval: Int = 1, dom: Int = 1, date: Int? = null, before: Int = 30) =
        ReminderRule(id = 1, trackerId = 1, minute = minute, repeat = repeat, mask = mask, interval = interval, dom = dom, date = date, before = before)

    private fun at(y: Int, m: Int, d: Int, h: Int, min: Int, zone: ZoneId = utc): Instant =
        ZonedDateTime.of(LocalDateTime.of(y, m, d, h, min), zone).toInstant()

    private fun next(r: ReminderRule, after: Instant, zone: ZoneId = utc): Instant? = r.next(after, zone)

    @Test fun dailyLaterToday() = assertEquals(at(2026, 12, 16, 7, 30), next(rule("daily"), at(2026, 12, 16, 6, 0)))

    @Test fun dailyAfterTimeGoesTomorrow() = assertEquals(at(2026, 12, 17, 7, 30), next(rule("daily"), at(2026, 12, 16, 8, 0)))

    @Test fun strictlyAfter() = assertEquals(at(2026, 12, 17, 7, 30), next(rule("daily"), at(2026, 12, 16, 7, 30)))

    @Test fun weekdaysSkipWeekend() {
        // Fri 18 Dec 2026 after 7:30 -> Mon 21 Dec
        assertEquals(at(2026, 12, 21, 7, 30), next(rule("weekdays"), at(2026, 12, 18, 8, 0)))
        assertEquals(at(2026, 12, 18, 7, 30), next(rule("weekdays"), at(2026, 12, 17, 8, 0)))
    }

    @Test fun weeklyMask() {
        // Monday = bit 0, Saturday = bit 5. 16 Dec 2026 is a Wednesday.
        val sat = rule("weekly", mask = 1 shl 5)
        assertEquals(at(2026, 12, 19, 7, 30), next(sat, at(2026, 12, 16, 0, 0)))
        val monThu = rule("weekly", mask = 1 or (1 shl 3))
        assertEquals(at(2026, 12, 17, 7, 30), next(monThu, at(2026, 12, 16, 9, 0)))
        assertEquals(at(2026, 12, 21, 7, 30), next(monThu, at(2026, 12, 17, 9, 0)))
        val sun = rule("weekly", mask = 1 shl 6)
        assertEquals(at(2026, 12, 20, 7, 30), next(sun, at(2026, 12, 16, 0, 0)))
    }

    @Test fun weeklyEmptyMaskNeverFires() = assertNull(next(rule("weekly", mask = 0), at(2026, 12, 16, 0, 0)))

    @Test fun everyNDaysCountsFromFirstDay() {
        val r = rule("everyNDays", interval = 3, date = 20261201)
        assertEquals(at(2026, 12, 19, 7, 30), next(r, at(2026, 12, 16, 8, 0))) // 1,4,7,10,13,16,19
        assertEquals(at(2026, 12, 16, 7, 30), next(r, at(2026, 12, 16, 7, 0)))
        assertEquals(at(2026, 12, 22, 7, 30), next(r, at(2026, 12, 19, 8, 0)))
    }

    @Test fun everyNDaysBeforeStartWaitsForStart() =
        assertEquals(at(2027, 1, 10, 7, 30), next(rule("everyNDays", interval = 5, date = 20270110), at(2026, 12, 16, 0, 0)))

    @Test fun everyNDaysIntervalOneIsDaily() =
        assertEquals(at(2026, 12, 17, 7, 30), next(rule("everyNDays", interval = 1, date = 20261201), at(2026, 12, 16, 8, 0)))

    @Test fun monthlyClampsToLastDay() {
        val r = rule("monthly", dom = 31)
        assertEquals(at(2027, 2, 28, 7, 30), next(r, at(2027, 2, 1, 0, 0)))      // Feb, not a leap year
        assertEquals(at(2028, 2, 29, 7, 30), next(r, at(2028, 2, 1, 0, 0)))      // leap year
        assertEquals(at(2026, 4, 30, 7, 30), next(r, at(2026, 4, 1, 0, 0)))      // 30-day month
        assertEquals(at(2026, 12, 31, 7, 30), next(r, at(2026, 12, 16, 0, 0)))
        assertEquals(at(2027, 1, 31, 7, 30), next(r, at(2026, 12, 31, 8, 0)))
    }

    @Test fun monthlyOnThe30thInFebruary() =
        assertEquals(at(2027, 2, 28, 7, 30), next(rule("monthly", dom = 30), at(2027, 1, 31, 8, 0)))

    @Test fun monthlyNormalDay() {
        val r = rule("monthly", dom = 15)
        assertEquals(at(2026, 12, 15, 7, 30), next(r, at(2026, 12, 1, 0, 0)))
        assertEquals(at(2027, 1, 15, 7, 30), next(r, at(2026, 12, 15, 8, 0)))
    }

    @Test fun leapDayOnceOnly() {
        val r = rule("once", date = 20280229)
        assertEquals(at(2028, 2, 29, 7, 30), next(r, at(2027, 3, 1, 0, 0)))
        assertNull(next(r, at(2028, 2, 29, 8, 0)))
    }

    @Test fun oncePastIsNull() = assertNull(next(rule("once", date = 20260101), at(2026, 12, 16, 0, 0)))

    @Test fun daysBeforeTarget() {
        val r = rule("daysBefore", date = 20270314, before = 30) // 14 Mar 2027 minus 30 days = 12 Feb 2027
        assertEquals(at(2027, 2, 12, 7, 30), next(r, at(2026, 12, 16, 0, 0)))
        assertNull(next(r, at(2027, 2, 12, 8, 0)))
    }

    @Test fun daysBeforeNoDateIsNull() = assertNull(next(rule("daysBefore"), at(2026, 12, 16, 0, 0)))

    @Test fun unknownRepeatIsNull() = assertNull(next(rule("sometimes"), at(2026, 12, 16, 0, 0)))

    @Test fun dstSpringForwardKeepsLocalTime() {
        // London clocks go forward 29 Mar 2026 at 01:00. 07:30 is 07:30 local either side.
        val r = rule("daily")
        val before = next(r, at(2026, 3, 28, 6, 0, london), london)!!
        val after = next(r, before, london)!!
        assertEquals(at(2026, 3, 29, 7, 30, london), after)
        assertEquals(23 * 3600L, after.epochSecond - before.epochSecond) // a 23 hour day
    }

    @Test fun dstTimeInTheGapMovesForward() {
        // 01:30 does not exist on 29 Mar 2026 in London; it fires at 02:30 BST.
        val r = rule("daily", minute = 90)
        val got = next(r, at(2026, 3, 29, 0, 0, london), london)!!
        assertEquals(ZonedDateTime.of(LocalDateTime.of(2026, 3, 29, 2, 30), london).toInstant(), got)
    }

    @Test fun dstFallBackOverlapFiresOnce() {
        // 01:30 happens twice on 25 Oct 2026. The next after the first is the next day, not the repeat.
        val r = rule("daily", minute = 90)
        val first = next(r, at(2026, 10, 24, 12, 0, london), london)!!
        val second = next(r, first, london)!!
        assertEquals(LocalDateTime.of(2026, 10, 26, 1, 30), second.atZone(london).toLocalDateTime())
    }

    @Test fun dstFallBackDayIs25Hours() {
        val r = rule("daily")
        val a = next(r, at(2026, 10, 24, 6, 0, london), london)!!
        val b = next(r, a, london)!!
        assertEquals(at(2026, 10, 25, 7, 30, london), b)
        assertEquals(25 * 3600L, b.epochSecond - a.epochSecond)
    }

    @Test fun timezoneChangeChangesTheInstant() {
        val r = rule("daily")
        val l = next(r, at(2026, 7, 1, 0, 0), london)!!
        val u = next(r, at(2026, 7, 1, 0, 0), utc)!!
        assertEquals(3600L, u.epochSecond - l.epochSecond) // BST is an hour ahead
    }

    @Test fun parsesContractRow() {
        val json = """[{"id":1,"trackerId":2,"entryId":null,"minute":450,"repeat":"weekly","mask":32,"interval":1,"dom":1,"date":null,"before":30,"message":"Weigh-in","locked":false,"name":"Body measurements","kind":"log"}]"""
        val r = ReminderRule.parseAll(json).single()
        assertEquals(2, r.trackerId); assertNull(r.entryId); assertNull(r.date)
        assertEquals("Weigh-in", r.message); assertEquals(32, r.mask)
        assertEquals(at(2026, 12, 19, 7, 30), r.next(at(2026, 12, 16, 0, 0), utc)) // Saturday
    }
}
