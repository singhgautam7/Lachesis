package com.grs.lachesis.reminders

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import com.grs.lachesis.widgets.WidgetUpdater

/** Boot, app update, clock, timezone and date changes: set the alarms again and redraw widgets. */
class SystemEventsReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val app = context.applicationContext
        ReminderScheduler.rearmAll(app)
        WidgetUpdater.updateAll(app)
    }
}
