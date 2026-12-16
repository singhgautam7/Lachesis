package com.grs.lachesis.reminders

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Alarm fires: build the notification now from the snapshot, log it, set the next alarm. */
class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val app = context.applicationContext
        val id = intent.getIntExtra("id", -1)
        if (id < 0) return
        when (intent.action) {
            ReminderScheduler.ACTION_SNOOZE -> {
                ReminderNotifier.cancel(app, id)
                ReminderScheduler.snooze(app, id)
            }
            ReminderScheduler.ACTION_FIRE -> {
                val rule = ReminderScheduler.find(app, id) ?: return
                val snoozed = intent.data?.host == "snooze"
                if (snoozed) ReminderScheduler.clearSnooze(app, id)
                ReminderNotifier.post(app, rule, alert = true)
                FiredLog.record(app, rule.id, rule.trackerId, System.currentTimeMillis())
                if (!snoozed) ReminderScheduler.armNext(app, rule)
            }
        }
    }
}
