package com.grs.lachesis

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import android.net.Uri
import java.io.File
import java.io.FileOutputStream
import java.io.InputStream

/**
 * Photos: upright, long edge 1600, JPEG 80, plus a 400 px thumbnail. Nothing from the EXIF block is copied
 * (no location). Run it off the main thread. Files are written to a temp name and renamed.
 */
object PhotoCodec {
    const val MAX_EDGE = 1600
    const val THUMB_EDGE = 400
    const val QUALITY = 80

    data class Result(val width: Int, val height: Int, val bytes: Long, val originalBytes: Long, val compressed: Boolean) {
        fun toMap(): Map<String, Any> = mapOf(
            "width" to width, "height" to height, "bytes" to bytes, "originalBytes" to originalBytes, "compressed" to compressed,
        )
    }

    /** Largest power of two that keeps the long edge at or above [target]. */
    fun sampleSize(w: Int, h: Int, target: Int): Int {
        var s = 1
        val long = maxOf(w, h)
        while (long / (s * 2) >= target) s *= 2
        return s
    }

    /** [w]x[h] scaled so the long edge is at most [edge]. Never enlarges. */
    fun fit(w: Int, h: Int, edge: Int): Pair<Int, Int> {
        val long = maxOf(w, h)
        if (long <= edge) return w to h
        val k = edge.toDouble() / long
        return maxOf(1, Math.round(w * k).toInt()) to maxOf(1, Math.round(h * k).toInt())
    }

    fun matrixFor(orientation: Int): Matrix? {
        val m = Matrix()
        when (orientation) {
            ExifInterface.ORIENTATION_ROTATE_90 -> m.postRotate(90f)
            ExifInterface.ORIENTATION_ROTATE_180 -> m.postRotate(180f)
            ExifInterface.ORIENTATION_ROTATE_270 -> m.postRotate(270f)
            ExifInterface.ORIENTATION_FLIP_HORIZONTAL -> m.postScale(-1f, 1f)
            ExifInterface.ORIENTATION_FLIP_VERTICAL -> m.postScale(1f, -1f)
            ExifInterface.ORIENTATION_TRANSPOSE -> { m.postRotate(90f); m.postScale(-1f, 1f) }
            ExifInterface.ORIENTATION_TRANSVERSE -> { m.postRotate(270f); m.postScale(-1f, 1f) }
            else -> return null
        }
        return m
    }

    private fun swaps(orientation: Int) = orientation in setOf(
        ExifInterface.ORIENTATION_ROTATE_90, ExifInterface.ORIENTATION_ROTATE_270,
        ExifInterface.ORIENTATION_TRANSPOSE, ExifInterface.ORIENTATION_TRANSVERSE,
    )

    private fun isUri(src: String) = src.startsWith("content:") || src.startsWith("file:")

    private fun open(ctx: Context, src: String): InputStream =
        if (isUri(src)) ctx.contentResolver.openInputStream(Uri.parse(src))!! else File(src).inputStream()

    private fun size(ctx: Context, src: String): Long =
        if (isUri(src)) open(ctx, src).use { s ->
            var n = 0L
            val b = ByteArray(65536)
            while (true) { val r = s.read(b); if (r < 0) break; n += r }
            n
        } else File(src).length()

    fun process(ctx: Context, src: String, dest: String, thumb: String, keepOriginal: Boolean): Result {
        val orientation = open(ctx, src).use {
            ExifInterface(it).getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL)
        }
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        open(ctx, src).use { BitmapFactory.decodeStream(it, null, bounds) }
        require(bounds.outWidth > 0 && bounds.outHeight > 0) { "not an image" }
        val upW = if (swaps(orientation)) bounds.outHeight else bounds.outWidth
        val upH = if (swaps(orientation)) bounds.outWidth else bounds.outHeight
        val originalBytes = size(ctx, src)

        // Decode near the biggest size we need: the full 1600 edge, or the thumbnail only.
        val needEdge = if (keepOriginal) THUMB_EDGE else MAX_EDGE
        val opts = BitmapFactory.Options().apply { inSampleSize = sampleSize(bounds.outWidth, bounds.outHeight, needEdge) }
        val decoded = open(ctx, src).use { BitmapFactory.decodeStream(it, null, opts) } ?: error("decode failed")
        var upright = decoded
        matrixFor(orientation)?.let {
            upright = Bitmap.createBitmap(decoded, 0, 0, decoded.width, decoded.height, it, true)
            if (upright !== decoded) decoded.recycle()
        }

        var outW = upW
        var outH = upH
        var bytes = originalBytes
        if (keepOriginal) {
            copyAtomic(open(ctx, src), File(dest))
        } else {
            val (w, h) = fit(upright.width, upright.height, MAX_EDGE)
            val scaled = if (w == upright.width) upright else Bitmap.createScaledBitmap(upright, w, h, true)
            writeJpeg(scaled, File(dest))
            outW = scaled.width; outH = scaled.height
            bytes = File(dest).length()
            if (scaled !== upright) scaled.recycle()
        }
        val (tw, th) = fit(upright.width, upright.height, THUMB_EDGE)
        val t = if (tw == upright.width) upright else Bitmap.createScaledBitmap(upright, tw, th, true)
        writeJpeg(t, File(thumb))
        if (t !== upright) t.recycle()
        upright.recycle()
        return Result(outW, outH, bytes, originalBytes, !keepOriginal)
    }

    private fun writeJpeg(b: Bitmap, dest: File) {
        val tmp = File(dest.path + ".tmp")
        dest.parentFile?.mkdirs()
        FileOutputStream(tmp).use { b.compress(Bitmap.CompressFormat.JPEG, QUALITY, it) }
        rename(tmp, dest)
    }

    private fun copyAtomic(input: InputStream, dest: File) {
        val tmp = File(dest.path + ".tmp")
        dest.parentFile?.mkdirs()
        input.use { i -> FileOutputStream(tmp).use { o -> i.copyTo(o) } }
        rename(tmp, dest)
    }

    private fun rename(tmp: File, dest: File) {
        if (!tmp.renameTo(dest)) { tmp.copyTo(dest, overwrite = true); tmp.delete() }
    }
}
