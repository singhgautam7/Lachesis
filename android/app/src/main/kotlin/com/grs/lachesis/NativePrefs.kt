package com.grs.lachesis

import android.content.Context
import android.content.SharedPreferences

/** The one native preferences file: snapshot, reminders, fired log, snoozes, alarm bookkeeping. */
object NativePrefs {
    private const val FILE = "lachesis_native"
    val lock = Any()
    fun get(ctx: Context): SharedPreferences = ctx.applicationContext.getSharedPreferences(FILE, Context.MODE_PRIVATE)
    fun string(ctx: Context, key: String): String? = get(ctx).getString(key, null)
    fun putString(ctx: Context, key: String, value: String) { get(ctx).edit().putString(key, value).commit() }
}
