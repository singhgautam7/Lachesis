package com.grs.lachesis.widgets

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Typeface
import androidx.core.graphics.ColorUtils

/** Small bitmaps for RemoteViews: tracker tile, progress wave, dots, sparkline, +1 button. */
object WidgetBitmaps {
    private const val FONT = "flutter_assets/fonts/MaterialIcons-Regular.otf"
    const val LOCK = 0xE897

    @Volatile private var typeface: Typeface? = null
    @Volatile private var typefaceTried = false

    /** The Material Icons font Flutter bundles. Cached; null (no glyphs) if it is missing. */
    private fun font(ctx: Context): Typeface? {
        if (!typefaceTried) synchronized(this) {
            if (!typefaceTried) {
                typeface = runCatching { Typeface.createFromAsset(ctx.applicationContext.assets, FONT) }.getOrNull()
                typefaceTried = true
            }
        }
        return typeface
    }

    private fun px(ctx: Context, dp: Float) = dp * ctx.resources.displayMetrics.density
    private fun paint(color: Int, style: Paint.Style = Paint.Style.FILL, width: Float = 0f) = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        this.color = color; this.style = style; strokeWidth = width; strokeCap = Paint.Cap.ROUND; strokeJoin = Paint.Join.ROUND
    }

    private fun bitmap(ctx: Context, wDp: Float, hDp: Float): Bitmap =
        Bitmap.createBitmap(px(ctx, wDp).toInt().coerceAtLeast(1), px(ctx, hDp).toInt().coerceAtLeast(1), Bitmap.Config.ARGB_8888)

    private fun drawGlyph(ctx: Context, c: Canvas, cp: Int, color: Int, sizePx: Float, cx: Float, cy: Float) {
        val tf = font(ctx) ?: return
        val p = Paint(Paint.ANTI_ALIAS_FLAG).apply { typeface = tf; this.color = color; textSize = sizePx; textAlign = Paint.Align.CENTER }
        val fm = p.fontMetrics
        c.drawText(String(Character.toChars(cp)), cx, cy - (fm.ascent + fm.descent) / 2f, p)
    }

    /** Rounded tile (12 dp radius at 40 dp, scaled) with the tracker's icon. */
    fun tile(ctx: Context, pal: WidgetPalette, icon: Int, color: String?, dp: Float = 28f): Bitmap {
        val b = bitmap(ctx, dp, dp)
        val c = Canvas(b)
        val (bg, fg) = pal.tile(color)
        val r = b.width * 0.3f
        c.drawRoundRect(RectF(0f, 0f, b.width.toFloat(), b.height.toFloat()), r, r, paint(bg))
        if (icon > 0) drawGlyph(ctx, c, icon, fg, b.width * 0.62f, b.width / 2f, b.height / 2f)
        return b
    }

    fun lock(ctx: Context, pal: WidgetPalette, dp: Float = 18f): Bitmap {
        val b = bitmap(ctx, dp, dp)
        drawGlyph(ctx, Canvas(b), LOCK, pal.textVar, b.width.toFloat(), b.width / 2f, b.height / 2f)
        return b
    }

    /** The round button: a plus (drawn, no font needed) or a label such as "+1". */
    fun plus(ctx: Context, pal: WidgetPalette, dp: Float, label: String?): Bitmap {
        val b = bitmap(ctx, dp, dp)
        val c = Canvas(b)
        val w = b.width.toFloat()
        c.drawCircle(w / 2, w / 2, w / 2, paint(pal.buttonBg))
        if (label != null) {
            val p = paint(pal.buttonFg).apply { textSize = w * 0.33f; textAlign = Paint.Align.CENTER; typeface = Typeface.create("sans-serif-medium", Typeface.BOLD) }
            c.drawText(label, w / 2, w / 2 - (p.fontMetrics.ascent + p.fontMetrics.descent) / 2f, p)
        } else {
            val p = paint(pal.buttonFg, Paint.Style.STROKE, w * 0.075f)
            val a = w * 0.22f
            c.drawLine(w / 2 - a, w / 2, w / 2 + a, w / 2, p)
            c.drawLine(w / 2, w / 2 - a, w / 2, w / 2 + a, p)
        }
        return b
    }

    /** The app's progress bar: a 4 dp wave for what is done, a gap, a flat track and a stop dot. */
    fun progress(ctx: Context, pal: WidgetPalette, wDp: Float, value: Float): Bitmap {
        val b = bitmap(ctx, wDp, 16f)
        val c = Canvas(b)
        val d = px(ctx, 1f)
        val w = b.width.toFloat()
        val y = b.height / 2f
        val half = 2 * d
        val v = value.coerceIn(0f, 1f)
        val end = if (v >= 1f) w else v * w - 2 * d
        val some = v > 0f && end > half
        if (v < 1f) {
            val from = if (some) end + 8 * d else half
            if (from < w - half) c.drawLine(from, y, w - half, y, paint(pal.track, Paint.Style.STROKE, 4 * d))
            c.drawCircle(w - half, y, half, paint(pal.line))
        }
        if (some) {
            val wave = Path().apply { moveTo(half, y) }
            var x = half
            while (x <= end - half) {
                wave.lineTo(x, y - 3 * d * kotlin.math.sin((x - half) / (24 * d) * 2 * Math.PI).toFloat())
                x += d / 2
            }
            c.drawPath(wave, paint(pal.line, Paint.Style.STROKE, 4 * d))
        }
        return b
    }

    fun dots(ctx: Context, pal: WidgetPalette): Bitmap {
        val b = bitmap(ctx, 56f, 16f)
        val c = Canvas(b)
        val d = px(ctx, 1f)
        for (i in 0 until 4) c.drawCircle((5 + i * 16) * d, b.height / 2f, 5 * d, paint(pal.dots))
        return b
    }

    /** 2 dp line, soft fill under it, a brass dot on the latest point. */
    fun spark(ctx: Context, pal: WidgetPalette, wDp: Float, hDp: Float, pts: List<Double>): Bitmap {
        val b = bitmap(ctx, wDp, hDp)
        val c = Canvas(b)
        val d = px(ctx, 1f)
        val w = b.width.toFloat(); val h = b.height.toFloat()
        val pad = 4 * d
        val mn = pts.min(); val mx = pts.max()
        val xs = pts.indices.map { pad + it * (w - 2 * pad) / (pts.size - 1) }
        val ys = pts.map { h - pad - ((it - mn) / (if (mx - mn == 0.0) 1.0 else mx - mn)).toFloat() * (h - 2 * pad) }
        val line = Path().apply { moveTo(xs[0], ys[0]); for (i in 1 until xs.size) lineTo(xs[i], ys[i]) }
        val area = Path(line).apply { lineTo(xs.last(), h); lineTo(xs[0], h); close() }
        c.drawPath(area, paint(ColorUtils.setAlphaComponent(pal.line, if (pal.dark) 51 else 36)))
        c.drawPath(line, paint(pal.line, Paint.Style.STROKE, 2 * d))
        c.drawCircle(xs.last(), ys.last(), 3 * d, paint(pal.now))
        return b
    }
}
