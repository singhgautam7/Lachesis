package com.grs.lachesis.reminders

import android.content.Context
import com.grs.lachesis.Day
import com.grs.lachesis.NativePrefs
import org.json.JSONArray
import org.json.JSONObject
import java.time.Instant
import java.time.ZoneId

/** Which reminders fired, so Dart can show "reminded, not logged yet" (firedToday). */
object FiredLog {
    private const val KEY = "fired"

    fun record(ctx: Context, reminderId: Int, trackerId: Int, timeMs: Long) = synchronized(NativePrefs.lock) {
        val keep = Day.today() - 100 // about a month back, cheap to compute
        val a = JSONArray(NativePrefs.string(ctx, KEY) ?: "[]")
        val out = JSONArray()
        for (i in 0 until a.length()) if (dayOf(a.getJSONObject(i).getLong("timeMs")) > keep) out.put(a.getJSONObject(i))
        out.put(JSONObject().put("reminderId", reminderId).put("trackerId", trackerId).put("timeMs", timeMs))
        NativePrefs.putString(ctx, KEY, out.toString())
    }

    fun today(ctx: Context): List<Map<String, Any>> = synchronized(NativePrefs.lock) {
        val a = JSONArray(NativePrefs.string(ctx, KEY) ?: "[]")
        val today = Day.today()
        (0 until a.length()).map { a.getJSONObject(it) }.filter { dayOf(it.getLong("timeMs")) == today }.map {
            mapOf("reminderId" to it.getInt("reminderId"), "trackerId" to it.getInt("trackerId"), "timeMs" to it.getLong("timeMs"))
        }
    }

    fun clear(ctx: Context) = synchronized(NativePrefs.lock) { NativePrefs.putString(ctx, KEY, "[]") }

    private fun dayOf(ms: Long): Int =
        Day.of(Instant.ofEpochMilli(ms).atZone(ZoneId.systemDefault()).toLocalDate())
}
