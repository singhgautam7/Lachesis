package com.grs.lachesis

import android.app.Activity
import android.app.ActivityManager
import android.app.NotificationManager
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.view.WindowManager
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import com.grs.lachesis.inbox.Inbox
import com.grs.lachesis.reminders.FiredLog
import com.grs.lachesis.reminders.ReminderNotifier
import com.grs.lachesis.reminders.ReminderScheduler
import com.grs.lachesis.widgets.WidgetConfigs
import com.grs.lachesis.widgets.WidgetKind
import com.grs.lachesis.widgets.WidgetPins
import com.grs.lachesis.widgets.WidgetUpdater
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import java.util.concurrent.Executors

/**
 * Channel `com.grs.lachesis/native` (contracts §3). Registered by MainActivity and by the widget
 * configure activity's own engine. File and prefs work runs on [io]; results go back on the main looper.
 */
class NativeChannel(private val activity: Activity, private val onFinishConfig: ((Boolean) -> Unit)? = null) {
    private val main = Handler(Looper.getMainLooper())
    private var pendingPermission: MethodChannel.Result? = null
    private val ctx: Context get() = activity.applicationContext

    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, NAME).setMethodCallHandler(::handle)
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "wallpaperColor" -> result.success(if (Build.VERSION.SDK_INT >= 31) ctx.getColor(android.R.color.system_accent1_600) else null)
            "isLowRam" -> result.success((ctx.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager).isLowRamDevice)
            "notificationsAllowed" -> result.success(NotificationManagerCompat.from(ctx).areNotificationsEnabled())
            "requestNotifications" -> requestNotifications(result)
            "openReminderSound" -> { ReminderNotifier.ensureChannel(ctx); open(Intent(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, ctx.packageName).putExtra(Settings.EXTRA_CHANNEL_ID, ReminderNotifier.CHANNEL)); result.success(null) }
            "openBatterySettings" -> { open(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)); result.success(null) }
            "setRecentsHidden" -> { setRecentsHidden(call.arguments as? Boolean ?: false); result.success(null) }
            "hasWidgets" -> result.success(WidgetPins.hasWidgets(ctx))
            "isPinSupported" -> result.success(WidgetPins.supported(ctx))
            "pinWidget" -> {
                val kind = WidgetKind.byId(call.argument<String>("kind"))
                val cfg = call.argument<String>("config")
                result.success(kind != null && cfg != null && runCatching { WidgetPins.request(ctx, kind, cfg) }.getOrDefault(false))
            }
            "finishWidgetConfig" -> { onFinishConfig?.invoke(call.arguments as? Boolean ?: false); result.success(null) }
            else -> background(call, result)
        }
    }

    /** Everything that touches storage or decodes images. */
    private fun background(call: MethodCall, result: MethodChannel.Result) {
        io.execute {
            try {
                val value: Any? = when (call.method) {
                    "inboxRead" -> Inbox.read(ctx)
                    "inboxAck" -> { Inbox.ack(ctx, (call.arguments as List<*>).map { it.toString() }); null }
                    "saveSnapshot" -> {
                        Snapshot.save(ctx, call.arguments as String)
                        WidgetUpdater.updateAll(ctx)
                        null
                    }
                    "saveReminders" -> { ReminderScheduler.save(ctx, remindersJson(call.arguments)); null }
                    "firedToday" -> FiredLog.today(ctx)
                    "clearFired" -> { FiredLog.clear(ctx); null }
                    "processPhoto" -> PhotoCodec.process(
                        ctx, call.argument<String>("src")!!, call.argument<String>("dest")!!,
                        call.argument<String>("thumb")!!, call.argument<Boolean>("keepOriginal") ?: false,
                    ).toMap()
                    "widgetConfig" -> {
                        val id = call.arguments as Int
                        WidgetConfigs.forScreen(ctx, id, kindOf(id))
                    }
                    "saveWidgetConfig" -> {
                        val id = call.argument<Int>("id")!!
                        WidgetConfigs.save(ctx, id, call.argument<String>("json")!!, kindOf(id))
                        WidgetUpdater.update(ctx, AppWidgetManager.getInstance(ctx), id)
                        null
                    }
                    else -> { main.post { result.notImplemented() }; return@execute }
                }
                main.post { result.success(value) }
            } catch (e: Throwable) {
                main.post { result.error(call.method, e.message, null) }
            }
        }
    }

    private fun kindOf(id: Int): WidgetKind =
        WidgetKind.forProvider(AppWidgetManager.getInstance(ctx).getAppWidgetInfo(id)?.provider?.className)
            ?: throw IllegalArgumentException("unknown widget $id")

    private fun remindersJson(a: Any?): String = if (a is String) a else JSONArray(a as List<*>).toString()

    private fun open(i: Intent) {
        try { activity.startActivity(i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) } catch (_: Exception) {
            try { activity.startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:${ctx.packageName}")).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) } catch (_: Exception) {}
        }
    }

    private fun setRecentsHidden(hidden: Boolean) {
        if (Build.VERSION.SDK_INT >= 33) activity.setRecentsScreenshotEnabled(!hidden)
        else if (hidden) activity.window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        else activity.window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
    }

    private fun requestNotifications(result: MethodChannel.Result) {
        val allowed = NotificationManagerCompat.from(ctx).areNotificationsEnabled()
        if (allowed || Build.VERSION.SDK_INT < 33) { result.success(allowed); return }
        if (ContextCompat.checkSelfPermission(ctx, android.Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED) {
            result.success(false) // granted but notifications blocked in settings
            return
        }
        pendingPermission?.success(false)
        pendingPermission = result
        ReminderNotifier.ensureChannel(ctx) // the permission prompt needs a channel to exist
        ActivityCompat.requestPermissions(activity, arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), REQUEST_NOTIFICATIONS)
    }

    fun onPermissionResult(requestCode: Int, grantResults: IntArray) {
        if (requestCode != REQUEST_NOTIFICATIONS) return
        pendingPermission?.success(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
        pendingPermission = null
    }

    companion object {
        const val NAME = "com.grs.lachesis/native"
        const val REQUEST_NOTIFICATIONS = 7421
        private val io = Executors.newSingleThreadExecutor()
    }
}
