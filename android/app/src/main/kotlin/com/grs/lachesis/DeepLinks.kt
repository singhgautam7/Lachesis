package com.grs.lachesis

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri

/** Every widget and notification tap is a package-scoped ACTION_VIEW of `lachesis://app/<route>`. */
object DeepLinks {
    fun intent(ctx: Context, route: String): Intent =
        Intent(Intent.ACTION_VIEW, Uri.parse("lachesis://app/" + route.trimStart('/')))
            .setPackage(ctx.packageName)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)

    fun pending(ctx: Context, route: String, requestCode: Int): PendingIntent =
        PendingIntent.getActivity(
            ctx, requestCode, intent(ctx, route),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )

    /**
     * go_router wants `/tracker/3`, not `lachesis://app/tracker/3`. Flutter hands the intent data to the
     * framework as a string, so replace the data with its bare path and query. Idempotent.
     */
    fun toPath(intent: Intent?) {
        val data = intent?.data ?: return
        if (data.scheme != "lachesis") return
        val path = data.encodedPath.orEmpty().ifEmpty { "/" }
        val q = data.encodedQuery
        intent.data = Uri.parse(if (q.isNullOrEmpty()) path else "$path?$q")
    }
}
