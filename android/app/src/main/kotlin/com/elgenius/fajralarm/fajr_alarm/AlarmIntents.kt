package com.elgenius.fajralarm.fajr_alarm

import android.content.Intent

fun Intent.putOccurrence(occurrence: Occurrence): Intent = apply {
    putExtra(AlarmExtras.PRAYER, occurrence.prayer)
    putExtra(AlarmExtras.SCHEDULED_AT, occurrence.scheduledAtEpochMillis)
    putExtra(AlarmExtras.STRICTNESS, occurrence.strictness)
    putExtra(AlarmExtras.IS_DRY_RUN, occurrence.isDryRun)
}

/** Missing extras (a v1.0 PendingIntent that survived an update) default to a Fajr/strict alarm firing now. */
fun Intent?.toOccurrence(nowEpochMillis: Long): Occurrence = Occurrence(
    prayer = this?.getStringExtra(AlarmExtras.PRAYER) ?: AlarmDefaults.PRAYER,
    scheduledAtEpochMillis = this?.getLongExtra(AlarmExtras.SCHEDULED_AT, 0L)?.takeIf { it > 0L }
        ?: nowEpochMillis,
    strictness = this?.getStringExtra(AlarmExtras.STRICTNESS) ?: AlarmDefaults.STRICTNESS,
    isDryRun = this?.getBooleanExtra(AlarmExtras.IS_DRY_RUN, false) ?: false,
)
