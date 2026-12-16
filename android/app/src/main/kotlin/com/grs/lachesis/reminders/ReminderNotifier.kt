package com.grs.lachesis.reminders

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.core.app.NotificationCompat
import com.grs.lachesis.DeepLinks
import com.grs.lachesis.Day
import com.grs.lachesis.R
import com.grs.lachesis.Snapshot
import com.grs.lachesis.inbox.PlusOneReceiver

/** Builds the notification at fire time (screen 36). Locked trackers never show a name or a value. */
object ReminderNotifier {
    const val CHANNEL = "reminders"
    private const val TAG = "reminder"

    fun ensureChannel(ctx: Context) {
        val nm = ctx.getSystemService(NotificationManager::class.java)
        if (nm.getNotificationChannel(CHANNEL) == null) {
            nm.createNotificationChannel(NotificationChannel(CHANNEL, "Reminders", NotificationManager.IMPORTANCE_DEFAULT))
        }
    }

    fun cancel(ctx: Context, reminderId: Int) =
        ctx.getSystemService(NotificationManager::class.java).cancel(TAG, reminderId)

    /** Updates the text of a notification that is still showing (after a +1), without alerting again. */
    fun refresh(ctx: Context, reminderId: Int) {
        val nm = ctx.getSystemService(NotificationManager::class.java)
        if (nm.activeNotifications.none { it.id == reminderId && it.tag == TAG }) return
        ReminderScheduler.find(ctx, reminderId)?.let { post(ctx, it, alert = false) }
    }

    fun post(ctx: Context, rule: ReminderRule, alert: Boolean) {
        ensureChannel(ctx)
        val t = Snapshot.tracker(Snapshot.load(ctx), rule.trackerId)
        val locked = rule.locked || t?.optBoolean("locked", false) == true
        val b = NotificationCompat.Builder(ctx, CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_lachesis)
            .setColor(0xFF3A4196.toInt())
            .setAutoCancel(true)
            .setOnlyAlertOnce(!alert)
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
        val base = rule.id * 10
        val open = DeepLinks.pending(ctx, "tracker/${rule.trackerId}", base)
        b.setContentIntent(open)
        if (locked) {
            b.setContentTitle("Reminder").setContentText("A locked tracker has a reminder")
            b.addAction(0, "Open", open)
        } else {
            val name = rule.name.ifBlank { t?.optString("name").orEmpty() }
            val title = rule.message.ifBlank { name }
            val isCounter = rule.kind == "counter" || t?.optString("kind") == "counter"
            b.setContentTitle(title)
            if (isCounter) {
                val count = t?.let { Snapshot.countToday(it, Day.today()) } ?: 0
                val target = t?.let { Snapshot.intOrNull(it, "target") } ?: 0
                b.setContentText(if (target > 0) "$count of $target today" else "$count today")
                val step = (t?.optInt("step", 1) ?: 1).coerceAtLeast(1)
                b.addAction(0, if (step == 1) "+1" else "+$step", PendingIntent.getBroadcast(
                    ctx, base + 1, PlusOneReceiver.intent(ctx, rule.trackerId, step, rule.id),
                    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT))
                b.addAction(0, "Open", open)
            } else {
                val last = t?.let { Snapshot.strOrNull(it, "lastText") }
                val body = when {
                    title == name -> last.orEmpty()
                    last != null -> "$name · $last"
                    else -> name
                }
                if (body.isNotEmpty()) b.setContentText(body)
                b.addAction(0, "Log", DeepLinks.pending(ctx, "tracker/${rule.trackerId}/log", base + 2))
                b.addAction(0, "Snooze 1 h", PendingIntent.getBroadcast(
                    ctx, base + 3,
                    Intent(ctx, ReminderReceiver::class.java).setAction(ReminderScheduler.ACTION_SNOOZE)
                        .setData(Uri.parse("lachesis-reminder://snoozeaction/${rule.id}")).putExtra("id", rule.id),
                    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT))
            }
        }
        try {
            ctx.getSystemService(NotificationManager::class.java).notify(TAG, rule.id, b.build())
        } catch (_: SecurityException) { /* permission revoked: nothing to show */ }
    }
}
