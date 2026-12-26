package com.elgenius.fajralarm.fajr_alarm

import android.content.Context

/** The notification title of the ringing alarm, naming every prayer merged into it. */
object AlarmTitles {
    fun of(context: Context, leadPrayer: String, groupPrayers: List<String>): String {
        if (groupPrayers.size < 2) return context.getString(titleResFor(leadPrayer))
        val names = groupPrayers.mapNotNull { nameResFor(it) }.map(context::getString)
        val separator = context.getString(R.string.alarm_prayer_separator)
        return context.getString(R.string.alarm_title_merged, names.joinToString(separator))
    }

    private fun titleResFor(prayer: String): Int = when (prayer) {
        "fajr" -> R.string.alarm_title_fajr
        "dhuhr" -> R.string.alarm_title_dhuhr
        "asr" -> R.string.alarm_title_asr
        "maghrib" -> R.string.alarm_title_maghrib
        "isha" -> R.string.alarm_title_isha
        "jumuah" -> R.string.alarm_title_jumuah
        else -> R.string.app_name
    }

    private fun nameResFor(prayer: String): Int? = when (prayer) {
        "fajr" -> R.string.prayer_fajr
        "dhuhr" -> R.string.prayer_dhuhr
        "asr" -> R.string.prayer_asr
        "maghrib" -> R.string.prayer_maghrib
        "isha" -> R.string.prayer_isha
        "jumuah" -> R.string.prayer_jumuah
        else -> null
    }
}
