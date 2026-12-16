package com.grs.lachesis.widgets

import androidx.core.graphics.ColorUtils

/** Indigo and brass (HANDOFF.md), as ints. [style]: surface, accent or clear. */
class WidgetPalette(val dark: Boolean, pureBlack: Boolean, val style: String) {
    private fun c(l: Long, d: Long) = (if (dark) d else l).toInt() or 0xFF000000.toInt()

    private val primary = c(0x3A4196, 0xBFC2FF)
    private val onPrimary = c(0xFFFFFF, 0x1F2678)
    private val surfaceContainer = if (dark && pureBlack) 0xFF000000.toInt() else c(0xEFEDF3, 0x1F1F26)
    private val onSurface = c(0x1B1B21, 0xE4E1E8)
    private val onSurfaceVariant = c(0x46464F, 0xC7C5D0)
    private val brass = c(0x7A5A10, 0xE9C16C)
    private val brassOnPrimary = c(0xFFDEA6, 0x5C4200)
    private val highest = c(0xE4E1E8, 0x35343B)

    val accent get() = style == "accent"
    val clear get() = style == "clear"

    /** Widget background, 0 when clear. */
    val bg: Int get() = when (style) { "accent" -> primary; "clear" -> 0; else -> surfaceContainer }
    val text: Int get() = if (accent) onPrimary else onSurface
    val textVar: Int get() = if (accent) ColorUtils.setAlphaComponent(onPrimary, 0xE0) else onSurfaceVariant
    val line: Int get() = if (accent) onPrimary else primary
    val track: Int get() = if (accent) ColorUtils.setAlphaComponent(onPrimary, 0x55) else highest
    val now: Int get() = if (accent) brassOnPrimary else brass
    val tint: Int get() = if (accent) primary else onSurfaceVariant
    val buttonBg: Int get() = if (accent) onPrimary else primary
    val buttonFg: Int get() = if (accent) primary else onPrimary
    val ring: Int get() = bg
    val dots: Int get() = if (accent) ColorUtils.setAlphaComponent(onPrimary, 0xB0) else c(0x777680, 0x918F9A)

    /** Tracker tile: container and glyph colours (Kuber's categorical pairs). On accent the tile is a soft white. */
    fun tile(color: String?): Pair<Int, Int> {
        if (accent) return ColorUtils.setAlphaComponent(onPrimary, 0x33) to onPrimary
        val pair = (if (dark) DARK else LIGHT)[color] ?: (if (dark) DARK else LIGHT).getValue("blue")
        return (0xFF000000.toInt() or pair.first.toInt()) to (0xFF000000.toInt() or pair.second.toInt())
    }

    companion object {
        private val LIGHT = mapOf(
            "red" to (0xFFE2DFL to 0xB91A24L), "orange" to (0xFFE2D5L to 0x9D4300L), "green" to (0xD4F0D2L to 0x006E2FL),
            "blue" to (0xD8E2FFL to 0x0058BEL), "purple" to (0xEBDDFFL to 0x6B38D4L), "teal" to (0xCCF0ECL to 0x006A62L),
            "pink" to (0xFFD8ECL to 0x9C2A72L), "amber" to (0xFFDDB2L to 0x825500L),
        )
        private val DARK = mapOf(
            "red" to (0x73302BL to 0xFFB4ABL), "orange" to (0x6E3A10L to 0xFFB787L), "green" to (0x1F4D22L to 0x91D888L),
            "blue" to (0x00439BL to 0xADC6FFL), "purple" to (0x4F2C9EL to 0xD0BCFFL), "teal" to (0x00504AL to 0x6FD8CCL),
            "pink" to (0x702054L to 0xFFADD8L), "amber" to (0x624000L to 0xFFB94EL),
        )
    }
}
