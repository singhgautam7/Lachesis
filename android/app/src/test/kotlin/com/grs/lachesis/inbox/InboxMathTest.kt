package com.grs.lachesis.inbox

import com.grs.lachesis.Day
import org.json.JSONArray
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.LocalDate

class InboxMathTest {
    @Test fun countRaisesOnTheSameDay() = assertEquals(5, InboxMath.raise(4, 20261128, 20261128, 1))

    @Test fun countRestartsOnANewDay() = assertEquals(1, InboxMath.raise(4, 20261127, 20261128, 1))

    @Test fun stepIsAdded() = assertEquals(6, InboxMath.raise(4, 20261128, 20261128, 2))

    @Test fun addKeepsOrderAndFields() {
        var json: String? = null
        json = InboxMath.add(json, InboxMath.item("a", 1, 1, 1000L, 20261128))
        json = InboxMath.add(json, InboxMath.item("b", 2, 3, 2000L, 20261128))
        val a = JSONArray(json)
        assertEquals(2, a.length())
        assertEquals("a", a.getJSONObject(0).getString("id"))
        assertEquals(3, a.getJSONObject(1).getInt("amount"))
        assertEquals(2000L, a.getJSONObject(1).getLong("timeMs"))
        assertEquals(20261128, a.getJSONObject(1).getInt("day"))
    }

    @Test fun ackRemovesOnlyTheGivenIds() {
        var json: String? = null
        for (id in listOf("a", "b", "c")) json = InboxMath.add(json, InboxMath.item(id, 1, 1, 1L, 1))
        val left = JSONArray(InboxMath.ack(json, setOf("a", "c", "zzz")))
        assertEquals(1, left.length())
        assertEquals("b", left.getJSONObject(0).getString("id"))
    }

    @Test fun ackOnEmptyIsEmpty() = assertEquals("[]", InboxMath.ack(null, setOf("a")))

    @Test fun tapsAddedAfterAReadSurviveTheAck() {
        // Dart reads [a], a new tap b lands, then Dart acks [a]: b must stay.
        var json = InboxMath.add(null, InboxMath.item("a", 1, 1, 1L, 1))
        json = InboxMath.add(json, InboxMath.item("b", 1, 1, 2L, 1))
        assertEquals("b", JSONArray(InboxMath.ack(json, setOf("a"))).getJSONObject(0).getString("id"))
    }

    @Test fun dayIntsRoundTrip() {
        assertEquals(20280229, Day.of(LocalDate.of(2028, 2, 29)))
        assertEquals(LocalDate.of(2026, 12, 16), Day.date(20261216))
        assertEquals(31L, Day.between(20261201, 20270101))
        assertEquals(-1L, Day.between(20261216, 20261215))
        assertTrue(Day.today() > 20250000)
    }
}
