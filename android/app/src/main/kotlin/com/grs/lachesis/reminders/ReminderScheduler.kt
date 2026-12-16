package com.grs.lachesis.reminders

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import com.grs.lachesis.NativePrefs
import com.grs.lachesis.Snapshot
import org.json.JSONArray
import org.json.JSONObject
import java.time.Instant
import java.time.ZoneId

/**
 * One inexact alarm per reminder (`setAndAllowWhileIdle`, no exact-alarm permission), re-armed after it fires.
 * Snooze is a separate one-off alarm and never touches the rule.
 */
object ReminderScheduler {
    const val ACTION_FIRE = "com.grs.lachesis.REMINDER_FIRE"
    const val ACTION_SNOOZE = "com.grs.lachesis.REMINDER_SNOOZE"
    private const val RULES = "reminders"
    private const val ARMED = "armed"
    private const val SNOOZES = "snoozes"
    private const val SNOOZE_MS = 60 * 60 * 1000L

    fun save(ctx: Context, json: String) {
        JSONArray(json) // validate
        NativePrefs.putString(ctx, RULES, json)
        rearmAll(ctx)
    }

    fun load(ctx: Context): List<ReminderRule> {
        val snap = Snapshot.load(ctx)
        return runCatching { ReminderRule.parseAll(NativePrefs.string(ctx, RULES)) }.getOrDefault(emptyList()).map { r ->
            // daysBefore with no target date of its own: use the tracker's next due day from the snapshot.
            if (r.repeat == "daysBefore" && r.date == null) {
                val d = Snapshot.due(snap).firstOrNull { it.optInt("trackerId") == r.trackerId }?.optInt("day")
                r.copy(date = d)
            } else r
        }
    }

    fun find(ctx: Context, id: Int): ReminderRule? = load(ctx).firstOrNull { it.id == id }

    private fun alarms(ctx: Context) = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    private fun pending(ctx: Context, id: Int, source: String): PendingIntent =
        PendingIntent.getBroadcast(
            ctx, id,
            Intent(ctx, ReminderReceiver::class.java).setAction(ACTION_FIRE)
                .setData(Uri.parse("lachesis-reminder://$source/$id")).putExtra("id", id),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )

    private fun set(ctx: Context, id: Int, source: String, atMs: Long) {
        alarms(ctx).setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, atMs, pending(ctx, id, source))
    }

    private fun cancel(ctx: Context, id: Int) {
        alarms(ctx).cancel(pending(ctx, id, "fire"))
        alarms(ctx).cancel(pending(ctx, id, "snooze"))
    }

    /** Clears every alarm we know of and sets one per current reminder. Called on save, boot, update and time changes. */
    @Synchronized
    fun rearmAll(ctx: Context) {
        val old = JSONArray(NativePrefs.string(ctx, ARMED) ?: "[]")
        for (i in 0 until old.length()) cancel(ctx, old.getInt(i))
        val rules = load(ctx)
        val now = System.currentTimeMillis()
        val snoozes = JSONObject(NativePrefs.string(ctx, SNOOZES) ?: "{}")
        val keptSnoozes = JSONObject()
        val armed = JSONArray()
        for (r in rules) {
            armed.put(r.id)
            r.next(Instant.ofEpochMilli(now), ZoneId.systemDefault())?.let { set(ctx, r.id, "fire", it.toEpochMilli()) }
            val s = snoozes.optLong(r.id.toString(), 0L)
            if (s > now) { set(ctx, r.id, "snooze", s); keptSnoozes.put(r.id.toString(), s) }
        }
        NativePrefs.putString(ctx, ARMED, armed.toString())
        NativePrefs.putString(ctx, SNOOZES, keptSnoozes.toString())
    }

    /** After a regular alarm fired: set the next one. */
    fun armNext(ctx: Context, rule: ReminderRule) {
        rule.next(Instant.now(), ZoneId.systemDefault())?.let { set(ctx, rule.id, "fire", it.toEpochMilli()) }
    }

    fun snooze(ctx: Context, id: Int) {
        val at = System.currentTimeMillis() + SNOOZE_MS
        synchronized(NativePrefs.lock) {
            val o = JSONObject(NativePrefs.string(ctx, SNOOZES) ?: "{}").put(id.toString(), at)
            NativePrefs.putString(ctx, SNOOZES, o.toString())
        }
        set(ctx, id, "snooze", at)
    }

    fun clearSnooze(ctx: Context, id: Int) = synchronized(NativePrefs.lock) {
        val o = JSONObject(NativePrefs.string(ctx, SNOOZES) ?: "{}")
        o.remove(id.toString())
        NativePrefs.putString(ctx, SNOOZES, o.toString())
    }
}
