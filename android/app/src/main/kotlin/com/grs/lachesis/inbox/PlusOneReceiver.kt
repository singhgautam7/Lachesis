package com.grs.lachesis.inbox

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import com.grs.lachesis.Snapshot
import com.grs.lachesis.reminders.ReminderNotifier
import com.grs.lachesis.widgets.WidgetUpdater
import java.util.concurrent.Executors

/** +1 from a widget or a notification, with no Flutter engine. Not exported: only our PendingIntents reach it. */
class PlusOneReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val trackerId = intent.getIntExtra(EXTRA_TRACKER, -1)
        if (trackerId < 0) return
        val pending = goAsync()
        io.execute {
            try {
                val app = context.applicationContext
                val amount = intent.getIntExtra(EXTRA_AMOUNT, 1).coerceAtLeast(1)
                Inbox.add(app, trackerId, amount)
                Snapshot.raiseCount(app, trackerId, amount)
                WidgetUpdater.updateAll(app)
                val reminderId = intent.getIntExtra(EXTRA_REMINDER, -1)
                if (reminderId >= 0) ReminderNotifier.refresh(app, reminderId)
            } finally {
                pending.finish()
            }
        }
    }

    companion object {
        const val EXTRA_TRACKER = "trackerId"
        const val EXTRA_AMOUNT = "amount"
        const val EXTRA_REMINDER = "reminderId"
        private val io = Executors.newSingleThreadExecutor()

        fun intent(ctx: Context, trackerId: Int, amount: Int, reminderId: Int = -1): Intent =
            Intent(ctx, PlusOneReceiver::class.java)
                .setData(android.net.Uri.parse("lachesis-plus://t/$trackerId/$reminderId/$amount")) // keeps PendingIntents apart
                .putExtra(EXTRA_TRACKER, trackerId).putExtra(EXTRA_AMOUNT, amount).putExtra(EXTRA_REMINDER, reminderId)
    }
}
