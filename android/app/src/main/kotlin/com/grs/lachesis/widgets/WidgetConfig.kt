package com.grs.lachesis.widgets

import android.content.ComponentName
import android.content.Context
import com.grs.lachesis.NativePrefs
import org.json.JSONObject

/** The five widget kinds. [id] is the name used in contracts §3 and in the stored config. */
enum class WidgetKind(val id: String, val label: String, val provider: Class<*>) {
    COUNTER("counter", "Counter", CounterWidget::class.java),
    SINCE("since", "Days since", SinceWidget::class.java),
    COUNTDOWN("countdown", "Countdown", CountdownWidget::class.java),
    LATEST("latest", "Latest value", LatestWidget::class.java),
    DUE("due", "Due soon", DueWidget::class.java);

    fun component(ctx: Context) = ComponentName(ctx, provider)

    companion object {
        fun byId(id: String?): WidgetKind? = values().firstOrNull { it.id == id }
        fun forProvider(className: String?): WidgetKind? = values().firstOrNull { it.provider.name == className }
    }
}

/** `{"kind":"since","trackerId":3,"style":"surface|accent|clear","thread":true}` */
data class WidgetConfig(val kind: WidgetKind, val trackerId: Int?, val style: String, val thread: Boolean) {
    fun toJson(): String = JSONObject().put("kind", kind.id).put("trackerId", trackerId ?: JSONObject.NULL)
        .put("style", style).put("thread", thread).toString()

    companion object {
        fun parse(json: String, fallback: WidgetKind): WidgetConfig {
            val o = JSONObject(json)
            return WidgetConfig(
                kind = WidgetKind.byId(o.optString("kind")) ?: fallback,
                trackerId = if (o.isNull("trackerId") || !o.has("trackerId")) null else o.optInt("trackerId"),
                style = o.optString("style", "surface").takeIf { it in setOf("surface", "accent", "clear") } ?: "surface",
                thread = o.optBoolean("thread", true),
            )
        }
        fun default(kind: WidgetKind) = WidgetConfig(kind, null, "surface", true)
    }
}

/** Per-widget-id config, plus the config of a pin request that has not got its id yet. */
object WidgetConfigs {
    private const val PIN_WINDOW_MS = 2 * 60 * 1000L

    fun raw(ctx: Context, id: Int): String? = NativePrefs.string(ctx, "wcfg_$id")

    fun load(ctx: Context, id: Int, kind: WidgetKind): WidgetConfig? =
        raw(ctx, id)?.let { runCatching { WidgetConfig.parse(it, kind) }.getOrNull() }

    /** Stored config, or a default for [kind] so the configure screen knows which kind it edits. */
    fun forScreen(ctx: Context, id: Int, kind: WidgetKind): String =
        raw(ctx, id) ?: WidgetConfig.default(kind).toJson()

    fun save(ctx: Context, id: Int, json: String, kind: WidgetKind) {
        val cfg = WidgetConfig.parse(json, kind).copy(kind = kind) // the provider decides the kind
        NativePrefs.putString(ctx, "wcfg_$id", cfg.toJson())
    }

    fun remove(ctx: Context, id: Int) {
        NativePrefs.get(ctx).edit().remove("wcfg_$id").remove("fresh_$id").commit()
    }

    fun setPending(ctx: Context, kind: WidgetKind, json: String) =
        NativePrefs.get(ctx).edit().putString("pin_${kind.id}", json).putLong("pin_${kind.id}_t", System.currentTimeMillis()).commit()

    fun takePending(ctx: Context, kind: WidgetKind): String? {
        val p = NativePrefs.get(ctx)
        val json = p.getString("pin_${kind.id}", null) ?: return null
        val fresh = System.currentTimeMillis() - p.getLong("pin_${kind.id}_t", 0L) < PIN_WINDOW_MS
        p.edit().remove("pin_${kind.id}").remove("pin_${kind.id}_t").commit()
        return if (fresh) json else null
    }

    fun markFresh(ctx: Context, id: Int) = NativePrefs.get(ctx).edit().putLong("fresh_$id", System.currentTimeMillis()).commit()

    /** True once, shortly after a pin placed this widget: the configure screen is then redundant. */
    fun consumeFresh(ctx: Context, id: Int): Boolean {
        val p = NativePrefs.get(ctx)
        val t = p.getLong("fresh_$id", 0L)
        p.edit().remove("fresh_$id").commit()
        return t > 0 && System.currentTimeMillis() - t < PIN_WINDOW_MS
    }
}
