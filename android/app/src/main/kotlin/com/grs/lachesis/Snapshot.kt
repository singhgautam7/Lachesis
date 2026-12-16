package com.grs.lachesis

import android.content.Context
import com.grs.lachesis.inbox.InboxMath
import org.json.JSONArray
import org.json.JSONObject

/** The JSON Dart saves for widgets and notifications (contracts §3). Day counts are worked out at draw time. */
object Snapshot {
    private const val KEY = "snapshot"

    fun save(ctx: Context, json: String) {
        JSONObject(json) // reject garbage before it replaces good data
        NativePrefs.putString(ctx, KEY, json)
    }

    fun load(ctx: Context): JSONObject? = try {
        NativePrefs.string(ctx, KEY)?.let { JSONObject(it) }
    } catch (_: Exception) { null }

    fun tracker(snap: JSONObject?, id: Int): JSONObject? {
        val a = snap?.optJSONArray("trackers") ?: return null
        for (i in 0 until a.length()) a.optJSONObject(i)?.let { if (it.optInt("id", -1) == id) return it }
        return null
    }

    fun due(snap: JSONObject?): List<JSONObject> {
        val a = snap?.optJSONArray("due") ?: JSONArray()
        return (0 until a.length()).mapNotNull { a.optJSONObject(it) }.sortedBy { it.optInt("day") }
    }

    fun intOrNull(o: JSONObject, key: String): Int? = if (o.isNull(key) || !o.has(key)) null else o.optInt(key)
    fun strOrNull(o: JSONObject, key: String): String? = if (o.isNull(key) || !o.has(key)) null else o.optString(key).ifEmpty { null }

    /** The counter as shown today: zero when the stored count belongs to another day. */
    fun countToday(t: JSONObject, today: Int): Int =
        if (t.optInt("countDay", 0) == today) t.optInt("count", 0) else 0

    /** Raises the stored count by [amount] (resetting first on a new day). Returns the new count, or null if the tracker is unknown. */
    fun raiseCount(ctx: Context, trackerId: Int, amount: Int): Int? = synchronized(NativePrefs.lock) {
        val snap = load(ctx) ?: return null
        val t = tracker(snap, trackerId) ?: return null
        val today = Day.today()
        val n = InboxMath.raise(t.optInt("count", 0), t.optInt("countDay", 0), today, amount)
        t.put("count", n).put("countDay", today)
        NativePrefs.putString(ctx, KEY, snap.toString())
        n
    }

    /** Dark mode: the app's own setting when it is light or dark, the system when it follows the system. */
    fun isDark(ctx: Context, snap: JSONObject?): Boolean {
        val mode = (ctx.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            .all["flutter.lachesis_theme_mode"] as? Number)?.toInt()
        return when (mode) {
            1 -> false
            2 -> true
            0 -> (ctx.resources.configuration.uiMode and android.content.res.Configuration.UI_MODE_NIGHT_MASK) ==
                android.content.res.Configuration.UI_MODE_NIGHT_YES
            else -> snap?.optBoolean("dark", false) ?: false
        }
    }
}
