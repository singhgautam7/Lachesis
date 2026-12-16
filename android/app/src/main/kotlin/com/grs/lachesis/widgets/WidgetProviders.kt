package com.grs.lachesis.widgets

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Bundle
import java.time.LocalDate
import java.time.ZoneId

abstract class LachesisWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, mgr: AppWidgetManager, ids: IntArray) {
        ids.forEach { WidgetUpdater.update(context, mgr, it) }
        WidgetScheduler.armMidnight(context)
    }

    override fun onAppWidgetOptionsChanged(context: Context, mgr: AppWidgetManager, id: Int, newOptions: android.os.Bundle) =
        WidgetUpdater.update(context, mgr, id)

    override fun onDeleted(context: Context, ids: IntArray) = ids.forEach { WidgetConfigs.remove(context, it) }
}

class CounterWidget : LachesisWidget()
class SinceWidget : LachesisWidget()
class CountdownWidget : LachesisWidget()
class LatestWidget : LachesisWidget()
class DueWidget : LachesisWidget()

/** One alarm at the next local midnight, so day counts roll over without Flutter. */
object WidgetScheduler {
    fun armMidnight(ctx: Context) {
        val at = LocalDate.now().plusDays(1).atStartOfDay(ZoneId.systemDefault()).toInstant().toEpochMilli() + 5_000
        val pi = PendingIntent.getBroadcast(
            ctx, 0, Intent(ctx, MidnightReceiver::class.java).setAction("com.grs.lachesis.MIDNIGHT"),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        (ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager).setAndAllowWhileIdle(AlarmManager.RTC, at, pi)
    }
}

class MidnightReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = WidgetUpdater.updateAll(context) // re-arms itself
}

/** requestPinAppWidget success callback: the system adds the new widget id; store the config for it. */
class PinReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
        val kind = WidgetKind.byId(intent.getStringExtra("kind")) ?: return
        val json = intent.getStringExtra("config") ?: return
        if (id == AppWidgetManager.INVALID_APPWIDGET_ID) return
        runCatching { WidgetConfigs.save(context, id, json, kind) }.onSuccess {
            WidgetConfigs.markFresh(context, id)
            WidgetUpdater.update(context, AppWidgetManager.getInstance(context), id, kind)
        }
    }
}

object WidgetPins {
    fun supported(ctx: Context) = AppWidgetManager.getInstance(ctx).isRequestPinAppWidgetSupported

    fun hasWidgets(ctx: Context): Boolean {
        val m = AppWidgetManager.getInstance(ctx)
        return WidgetKind.values().any { m.getAppWidgetIds(it.component(ctx)).isNotEmpty() }
    }

    fun request(ctx: Context, kind: WidgetKind, configJson: String): Boolean {
        val m = AppWidgetManager.getInstance(ctx)
        if (!m.isRequestPinAppWidgetSupported) return false
        WidgetConfigs.setPending(ctx, kind, configJson)
        val cb = PendingIntent.getBroadcast(
            ctx, kind.ordinal + 1,
            Intent(ctx, PinReceiver::class.java).putExtra("kind", kind.id).putExtra("config", configJson),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE)
        val extras = runCatching {
            Bundle().apply { putParcelable(AppWidgetManager.EXTRA_APPWIDGET_PREVIEW, WidgetUpdater.preview(ctx, kind, configJson)) }
        }.getOrNull()
        return m.requestPinAppWidget(kind.component(ctx), extras, cb)
    }
}
