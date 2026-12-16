package com.grs.lachesis.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.os.Build
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.style.ForegroundColorSpan
import android.text.style.RelativeSizeSpan
import android.util.SizeF
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import com.grs.lachesis.Day
import com.grs.lachesis.DeepLinks
import com.grs.lachesis.R
import com.grs.lachesis.Snapshot
import com.grs.lachesis.inbox.PlusOneReceiver
import org.json.JSONObject
import java.time.format.DateTimeFormatter
import java.util.Locale

/**
 * Draws every widget from the snapshot. Day counts are worked out here, at draw time, so a widget
 * is right after midnight without Flutter running.
 */
object WidgetUpdater {
    private const val WIDE_MIN_DP = 250

    fun updateAll(ctx: Context) {
        val app = ctx.applicationContext
        val mgr = AppWidgetManager.getInstance(app)
        var any = false
        for (kind in WidgetKind.values()) {
            for (id in mgr.getAppWidgetIds(kind.component(app))) {
                any = true
                update(app, mgr, id, kind)
            }
        }
        if (any) WidgetScheduler.armMidnight(app)
    }

    fun update(ctx: Context, mgr: AppWidgetManager, id: Int, kind: WidgetKind? = null) {
        val k = kind ?: WidgetKind.forProvider(mgr.getAppWidgetInfo(id)?.provider?.className) ?: return
        try {
            mgr.updateAppWidget(id, remoteViews(ctx, mgr, id, k))
        } catch (_: Throwable) {
            // One bad widget must not stop the others from drawing.
        }
    }

    /** What the launcher shows in its "Add widget" sheet, before the widget has an id. */
    fun preview(ctx: Context, kind: WidgetKind, configJson: String): RemoteViews =
        Draw(ctx, 0, kind, WidgetConfig.parse(configJson, kind), Snapshot.load(ctx), false, 160).build()

    private fun remoteViews(ctx: Context, mgr: AppWidgetManager, id: Int, kind: WidgetKind): RemoteViews {
        val snap = Snapshot.load(ctx)
        val cfg = WidgetConfigs.load(ctx, id, kind)
        val minW = mgr.getAppWidgetOptions(id).getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 160)
        val smallW = if (minW < WIDE_MIN_DP) minW.coerceAtLeast(110) else 160
        val wideW = minW.coerceAtLeast(WIDE_MIN_DP)
        fun draw(wide: Boolean) = Draw(ctx, id, kind, cfg, snap, wide, if (wide) wideW else smallW).build()
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            RemoteViews(mapOf(SizeF(110f, 110f) to draw(false), SizeF(WIDE_MIN_DP.toFloat(), 110f) to draw(true)))
        } else draw(minW >= WIDE_MIN_DP)
    }

    private class Draw(
        val ctx: Context, val id: Int, val kind: WidgetKind, val cfg: WidgetConfig?,
        val snap: JSONObject?, val wide: Boolean, val widthDp: Int,
    ) {
        val today = Day.today()
        val pal = WidgetPalette(Snapshot.isDark(ctx, snap), snap?.optBoolean("pureBlack", false) ?: false, cfg?.style ?: "surface")
        val layout = if (kind == WidgetKind.DUE) R.layout.w_due else if (wide) R.layout.w_wide else R.layout.w_small
        val rv = RemoteViews(ctx.packageName, layout)

        fun build(): RemoteViews {
            if (pal.clear) rv.setViewVisibility(R.id.w_bg, View.GONE) else rv.setInt(R.id.w_bg, "setColorFilter", pal.bg)
            val tracker = cfg?.trackerId?.let { Snapshot.tracker(snap, it) }
            when {
                cfg == null || (kind != WidgetKind.DUE && tracker == null) -> setup()
                kind == WidgetKind.DUE -> due()
                tracker!!.optBoolean("locked", false) -> locked(tracker)
                else -> when (kind) {
                    WidgetKind.COUNTER -> counter(tracker)
                    WidgetKind.SINCE -> since(tracker)
                    WidgetKind.COUNTDOWN -> countdown(tracker)
                    else -> latest(tracker)
                }
            }
            return rv
        }

        // ---- helpers ----
        fun hide(vararg ids: Int) = ids.forEach { rv.setViewVisibility(it, View.GONE) }
        fun show(vararg ids: Int) = ids.forEach { rv.setViewVisibility(it, View.VISIBLE) }
        fun text(view: Int, s: CharSequence, color: Int, sp: Float? = null) {
            rv.setTextViewText(view, s); rv.setTextColor(view, color); show(view)
            if (sp != null) rv.setTextViewTextSize(view, TypedValue.COMPLEX_UNIT_SP, sp)
        }
        fun image(view: Int, b: Bitmap) { rv.setImageViewBitmap(view, b); show(view) }
        fun open(route: String) = rv.setOnClickPendingIntent(R.id.w_root, DeepLinks.pending(ctx, route, id * 8))
        fun header(t: JSONObject, name: String = t.optString("name"), tile: Boolean = true) {
            text(R.id.w_name, name, pal.textVar)
            if (tile) image(R.id.w_tile, WidgetBitmaps.tile(ctx, pal, t.optInt("icon", 0), t.optString("color"))) else hide(R.id.w_tile)
        }
        fun big(main: String, suffix: String?, sp: Float, suffixSp: Float = 14f) {
            val s = SpannableStringBuilder(main)
            if (suffix != null) {
                val at = s.length
                s.append(suffix)
                s.setSpan(RelativeSizeSpan(suffixSp / sp), at, s.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                s.setSpan(ForegroundColorSpan(pal.textVar), at, s.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
            }
            text(R.id.w_big, s, pal.text, sp)
        }
        fun plural(n: Long, one: String, many: String) = if (n == 1L) one else many

        // ---- states ----
        fun setup() {
            text(R.id.w_name, kind.label, pal.textVar)
            text(R.id.w_sub, "Tap to set up", pal.text, 14f)
            rv.setOnClickPendingIntent(R.id.w_root, PendingIntent.getActivity(
                ctx, id * 8 + 1,
                Intent(ctx, WidgetSettingsActivity::class.java).putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id)
                    .setData(android.net.Uri.parse("lachesis-widget://config/$id")),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT))
            if (kind != WidgetKind.DUE) hide(R.id.w_tile, R.id.w_big)
        }

        fun locked(t: JSONObject) {
            header(t)
            image(R.id.w_lock, WidgetBitmaps.lock(ctx, pal))
            image(R.id.w_thread, WidgetBitmaps.dots(ctx, pal))
            rv.setViewVisibility(R.id.w_big, View.GONE)
            open("tracker/${t.optInt("id")}")
        }

        fun plusButton(t: JSONObject) {
            val step = t.optInt("step", 1).coerceAtLeast(1)
            val label = if (step == 1) "+1" else "+$step"
            image(R.id.w_plus, WidgetBitmaps.plus(ctx, pal, if (wide) 72f else 40f, if (wide) label else null))
            rv.setOnClickPendingIntent(R.id.w_plus, PendingIntent.getBroadcast(
                ctx, id * 8 + 2, PlusOneReceiver.intent(ctx, t.optInt("id"), step),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT))
        }

        fun counter(t: JSONObject) {
            header(t)
            val count = Snapshot.countToday(t, today)
            val target = Snapshot.intOrNull(t, "target") ?: 0
            if (wide) {
                big("$count", if (target > 0) " of $target" else null, 40f, 16f)
                if (target > 0 && cfg!!.thread) {
                    image(R.id.w_thread, WidgetBitmaps.progress(ctx, pal, (widthDp - 32 - 88).coerceAtLeast(60).toFloat(), count / target.toFloat()))
                }
            } else {
                big("$count", null, 36f)
                if (target > 0) text(R.id.w_sub, "of $target", pal.textVar, 12f)
            }
            plusButton(t)
            open("tracker/${t.optInt("id")}")
        }

        fun since(t: JSONObject) {
            header(t)
            val base = Snapshot.intOrNull(t, "startDay") ?: Snapshot.intOrNull(t, "lastDay")
            if (base == null) {
                big("–", null, 40f); text(R.id.w_sub, "No entries yet", pal.textVar, 12f)
            } else {
                val n = Day.between(base, today).coerceAtLeast(0)
                big("$n", " ${plural(n, "day", "days")} since", 40f)
                val gap = t.optInt("gap", 0)
                val last = Snapshot.intOrNull(t, "lastDay")
                if (gap > 0 && last != null) {
                    val left = gap - Day.between(last, today)
                    val due = when {
                        left > 0 -> "Due in $left ${plural(left, "day", "days")}"
                        left == 0L -> "Due today"
                        else -> "${-left} ${plural(-left, "day", "days")} overdue"
                    }
                    if (wide) {
                        val short = if (left > 0) "due in $left" else due.lowercase(Locale.ROOT)
                        text(R.id.w_note, "Usually every $gap days · $short", pal.textVar, 12f)
                        if (cfg!!.thread) image(R.id.w_thread, WidgetBitmaps.progress(ctx, pal, (widthDp - 32).coerceAtLeast(60).toFloat(), (Day.between(last, today).toFloat() / gap)))
                    } else text(R.id.w_sub, due, if (left > 0) pal.now else pal.textVar, 12f)
                }
            }
            open("tracker/${t.optInt("id")}")
        }

        fun countdown(t: JSONObject) {
            header(t, tile = false)
            val target = Snapshot.intOrNull(t, "targetDay")
            if (target == null) {
                big("–", null, 48f)
            } else {
                val d = Day.between(today, target)
                val date = Day.date(target).format(DateTimeFormatter.ofPattern(if (wide) "EEE d MMM" else "d MMM", Locale.getDefault()))
                when {
                    d > 0 -> { big("$d", null, 48f); text(R.id.w_sub, plural(d, "day to go", "days to go") + if (wide) " · $date" else "", pal.textVar, 14f) }
                    d == 0L -> { big("Today", null, 36f); text(R.id.w_sub, date, pal.textVar, 14f) }
                    else -> { big("${-d}", null, 48f); text(R.id.w_sub, plural(-d, "day ago", "days ago") + if (wide) " · $date" else "", pal.textVar, 14f) }
                }
            }
            open("tracker/${t.optInt("id")}")
        }

        fun latest(t: JSONObject) {
            header(t)
            val value = Snapshot.strOrNull(t, "value")
            if (value == null) {
                big("–", null, 32f); text(R.id.w_sub, "No entries yet", pal.textVar, 12f)
            } else {
                big(value, null, 32f)
                val sub = listOfNotNull(Snapshot.strOrNull(t, "valueUnit"), Snapshot.strOrNull(t, "change")).joinToString(" · ")
                if (sub.isNotEmpty()) text(R.id.w_sub, sub, pal.textVar, 12f)
                val a = t.optJSONArray("spark")
                val pts = if (a == null) emptyList() else (0 until a.length()).map { a.optDouble(it) }.filter { !it.isNaN() }
                if (pts.size >= 2) {
                    image(R.id.w_spark, if (wide) WidgetBitmaps.spark(ctx, pal, 150f, 48f, pts) else WidgetBitmaps.spark(ctx, pal, (widthDp - 32).coerceAtLeast(60).toFloat(), 20f, pts))
                }
            }
            open("tracker/${t.optInt("id")}")
        }

        fun due() {
            text(R.id.w_name, "Due soon", pal.textVar)
            // Portrait height. Three rows with the title need about 170 dp.
            val tall = AppWidgetManager.getInstance(ctx).getAppWidgetOptions(id).getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0) >= 170
            val items = Snapshot.due(snap).take(if (wide || tall) 3 else 2)
            val rows = listOf(Triple(R.id.w_r1, R.id.w_t1, Pair(R.id.w_n1, R.id.w_v1)), Triple(R.id.w_r2, R.id.w_t2, Pair(R.id.w_n2, R.id.w_v2)), Triple(R.id.w_r3, R.id.w_t3, Pair(R.id.w_n3, R.id.w_v3)))
            if (items.isEmpty()) text(R.id.w_sub, "Nothing due", pal.text, 14f)
            items.forEachIndexed { i, it ->
                val (row, tile, nv) = rows[i]
                show(row)
                rv.setImageViewBitmap(tile, WidgetBitmaps.tile(ctx, pal, it.optInt("icon", 0), it.optString("color")))
                text(nv.first, it.optString("name"), pal.text)
                val d = Day.between(today, it.optInt("day"))
                text(nv.second, if (d == 0L) "Today" else if (d > 0) "$d d" else "${-d} d ago", pal.line)
                rv.setOnClickPendingIntent(row, DeepLinks.pending(ctx, "tracker/${it.optInt("trackerId")}", id * 8 + 3 + i))
            }
            open("coming-up")
        }
    }
}
