package com.grs.lachesis.reminders

import com.grs.lachesis.Day
import org.json.JSONArray
import org.json.JSONObject
import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId
import java.time.ZonedDateTime
import java.time.temporal.ChronoUnit

/**
 * One enabled reminder row from Dart (contracts §3) plus the pure maths for its next time.
 * Pure Kotlin and java.time, so it runs in plain JUnit.
 */
data class ReminderRule(
    val id: Int,
    val trackerId: Int,
    val entryId: Int? = null,
    val minute: Int = 540,
    val repeat: String = "daily",
    val mask: Int = 0,          // weekly: bit 0 is Monday
    val interval: Int = 1,      // everyNDays
    val dom: Int = 1,           // monthly: 31 clamps to the last day
    val date: Int? = null,      // once: the day. everyNDays: the first day. daysBefore: the target day
    val before: Int = 30,       // daysBefore: how many days ahead
    val message: String = "",
    val locked: Boolean = false,
    val name: String = "",
    val kind: String = "log",
) {
    /** The first time strictly after [after], or null if it never fires again. */
    fun next(after: Instant, zone: ZoneId): Instant? {
        val time = LocalTime.of((minute / 60).coerceIn(0, 23), (minute % 60).coerceIn(0, 59))
        // ZonedDateTime moves a time inside a DST gap forward, and takes the first of two in an overlap.
        fun at(d: LocalDate): Instant = ZonedDateTime.of(d, time, zone).toInstant()
        when (repeat) {
            "once" -> return date?.let { at(Day.date(it)) }?.takeIf { it.isAfter(after) }
            "daysBefore" -> return date?.let { at(Day.date(it).minusDays(before.toLong())) }?.takeIf { it.isAfter(after) }
        }
        val step = interval.coerceAtLeast(1)
        val start = date?.let { Day.date(it) } ?: LocalDate.of(2000, 1, 1)
        var d = after.atZone(zone).toLocalDate()
        if (repeat == "everyNDays" && start.isAfter(d)) d = start
        val limit = if (repeat == "everyNDays") step + 2 else 400
        repeat(limit) {
            if (matches(d, start, step)) at(d).let { if (it.isAfter(after)) return it }
            d = d.plusDays(1)
        }
        return null
    }

    private fun matches(d: LocalDate, start: LocalDate, step: Int): Boolean = when (repeat) {
        "daily" -> true
        "weekdays" -> d.dayOfWeek.value <= 5
        "weekly" -> mask and (1 shl (d.dayOfWeek.value - 1)) != 0
        "everyNDays" -> !d.isBefore(start) && ChronoUnit.DAYS.between(start, d) % step == 0L
        "monthly" -> d.dayOfMonth == minOf(dom.coerceIn(1, 31), d.lengthOfMonth())
        else -> false
    }

    companion object {
        private fun JSONObject.intOrNull(k: String): Int? = if (!has(k) || isNull(k)) null else optInt(k)

        fun parse(o: JSONObject) = ReminderRule(
            id = o.getInt("id"), trackerId = o.getInt("trackerId"), entryId = o.intOrNull("entryId"),
            minute = o.optInt("minute", 540), repeat = o.optString("repeat", "daily"), mask = o.optInt("mask", 0),
            interval = o.optInt("interval", 1), dom = o.optInt("dom", 1), date = o.intOrNull("date"),
            before = o.optInt("before", 30), message = o.optString("message", ""),
            locked = o.optBoolean("locked", false), name = o.optString("name", ""), kind = o.optString("kind", "log"),
        )

        fun parseAll(json: String?): List<ReminderRule> {
            if (json.isNullOrEmpty()) return emptyList()
            val a = JSONArray(json)
            return (0 until a.length()).mapNotNull { runCatching { parse(a.getJSONObject(it)) }.getOrNull() }
        }
    }
}
