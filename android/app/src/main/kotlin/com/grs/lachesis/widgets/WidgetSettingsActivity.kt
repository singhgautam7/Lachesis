package com.grs.lachesis.widgets

import android.appwidget.AppWidgetManager
import android.content.Intent
import android.os.Bundle
import com.grs.lachesis.NativeChannel
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

/**
 * Configure activity for every widget: opened by the launcher when one is placed from the picker, and
 * from long press > reconfigure. Boots Flutter on `/widget-config?widgetId=<id>`; Dart reads and saves
 * through the shared channel and ends with `finishWidgetConfig(ok)`.
 */
class WidgetSettingsActivity : FlutterFragmentActivity() {
    private var widgetId = AppWidgetManager.INVALID_APPWIDGET_ID
    private var channel: NativeChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        widgetId = intent?.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
            ?: AppWidgetManager.INVALID_APPWIDGET_ID
        setResult(RESULT_CANCELED, resultIntent())
        super.onCreate(savedInstanceState)
        if (widgetId != AppWidgetManager.INVALID_APPWIDGET_ID && adoptPinConfig()) finish(true)
    }

    /** A widget placed through requestPinAppWidget already has its config: do not ask again. */
    private fun adoptPinConfig(): Boolean {
        val mgr = AppWidgetManager.getInstance(this)
        val kind = WidgetKind.forProvider(mgr.getAppWidgetInfo(widgetId)?.provider?.className) ?: return false
        if (WidgetConfigs.consumeFresh(this, widgetId)) return true
        if (WidgetConfigs.raw(this, widgetId) == null) {
            val pending = WidgetConfigs.takePending(this, kind) ?: return false
            return runCatching { WidgetConfigs.save(this, widgetId, pending, kind) }.isSuccess
        }
        return false
    }

    override fun getInitialRoute(): String = "/widget-config?widgetId=$widgetId"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = NativeChannel(this) { ok -> finish(ok) }.also { it.register(flutterEngine.dartExecutor.binaryMessenger) }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        channel?.onPermissionResult(requestCode, grantResults)
    }

    private fun resultIntent() = Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, widgetId)

    private fun finish(ok: Boolean) {
        if (ok && widgetId != AppWidgetManager.INVALID_APPWIDGET_ID) {
            WidgetUpdater.update(this, AppWidgetManager.getInstance(this), widgetId)
        }
        setResult(if (ok) RESULT_OK else RESULT_CANCELED, resultIntent())
        finish()
    }
}
