package com.grs.lachesis

import java.time.LocalDate
import java.time.temporal.ChronoUnit

/** Days are `yyyymmdd` ints, like `Entry.day` in Dart. All day maths here uses dates, never durations. */
object Day {
    fun of(d: LocalDate): Int = d.year * 10000 + d.monthValue * 100 + d.dayOfMonth
    fun today(): Int = of(LocalDate.now())
    fun date(day: Int): LocalDate = LocalDate.of(day / 10000, (day / 100) % 100, day % 100)
    /** Whole calendar days from [a] to [b]. */
    fun between(a: Int, b: Int): Long = ChronoUnit.DAYS.between(date(a), date(b))
}
