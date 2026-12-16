package com.grs.lachesis.inbox

import android.content.Context
import com.grs.lachesis.Day
import com.grs.lachesis.NativePrefs
import org.json.JSONArray
import org.json.JSONObject
import java.util.UUID

/** Pure parts, testable without Android. */
object InboxMath {
    /** A widget count belongs to one day. A new day starts again from zero. */
    fun raise(count: Int, countDay: Int, today: Int, amount: Int): Int =
        (if (countDay == today) count else 0) + amount

    fun item(id: String, trackerId: Int, amount: Int, timeMs: Long, day: Int): JSONObject =
        JSONObject().put("id", id).put("trackerId", trackerId).put("amount", amount)
            .put("timeMs", timeMs).put("day", day)

    fun add(json: String?, item: JSONObject): String =
        (if (json.isNullOrEmpty()) JSONArray() else JSONArray(json)).put(item).toString()

    /** Removes only the given ids. */
    fun ack(json: String?, ids: Set<String>): String {
        val src = if (json.isNullOrEmpty()) JSONArray() else JSONArray(json)
        val out = JSONArray()
        for (i in 0 until src.length()) {
            val o = src.getJSONObject(i)
            if (o.getString("id") !in ids) out.put(o)
        }
        return out.toString()
    }
}

/** +1 taps taken without Flutter. Dart reads them on the next start, writes entries, then acks the ids. */
object Inbox {
    private const val KEY = "inbox"

    fun add(ctx: Context, trackerId: Int, amount: Int): JSONObject = synchronized(NativePrefs.lock) {
        val now = System.currentTimeMillis()
        val it = InboxMath.item(UUID.randomUUID().toString(), trackerId, amount, now, Day.today())
        NativePrefs.putString(ctx, KEY, InboxMath.add(NativePrefs.string(ctx, KEY), it))
        it
    }

    fun read(ctx: Context): List<Map<String, Any>> = synchronized(NativePrefs.lock) {
        val a = JSONArray(NativePrefs.string(ctx, KEY) ?: "[]")
        (0 until a.length()).map { i ->
            val o = a.getJSONObject(i)
            mapOf(
                "id" to o.getString("id"), "trackerId" to o.getInt("trackerId"),
                "amount" to o.getInt("amount"), "timeMs" to o.getLong("timeMs"), "day" to o.getInt("day"),
            )
        }
    }

    fun ack(ctx: Context, ids: Collection<String>) = synchronized(NativePrefs.lock) {
        NativePrefs.putString(ctx, KEY, InboxMath.ack(NativePrefs.string(ctx, KEY), ids.toSet()))
    }
}
