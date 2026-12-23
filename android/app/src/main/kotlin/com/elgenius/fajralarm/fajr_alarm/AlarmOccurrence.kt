package com.elgenius.fajralarm.fajr_alarm

object AlarmDefaults {
    const val PRAYER = "fajr"
    const val STRICTNESS = "strict"
}

object AlarmExtras {
    const val IS_DRY_RUN = "extra_is_dry_run"
    const val PRAYER = "extra_prayer"
    const val SCHEDULED_AT = "extra_scheduled_at"
    const val STRICTNESS = "extra_strictness"

    /** Set when Dart itself asks for ringing, so that alarm is not queued back to Dart. */
    const val FROM_APP = "extra_from_app"

    /** Set on a session's follow-up alarm. */
    const val FOLLOW_UP = "extra_follow_up"
}

data class OccurrenceKey(
    val prayer: String,
    val scheduledAtEpochMillis: Long,
    val isDryRun: Boolean,
)

data class Occurrence(
    val prayer: String,
    val scheduledAtEpochMillis: Long,
    val strictness: String,
    val isDryRun: Boolean = false,
) {
    val key: OccurrenceKey
        get() = OccurrenceKey(prayer, scheduledAtEpochMillis, isDryRun)
}

/** The map handed to Dart, both for a live `onAlarmTriggered` call and for `consumePendingAlarmTrigger`. */
data class TriggerPayload(
    val isDryRun: Boolean,
    val snoozeUsed: Boolean,
    val prayer: String,
    val scheduledAtEpochMillis: Long,
    val strictness: String,
) {
    val key: OccurrenceKey
        get() = OccurrenceKey(prayer, scheduledAtEpochMillis, isDryRun)

    fun toMap(): Map<String, Any> = mapOf(
        "isDryRun" to isDryRun,
        "snoozeUsed" to snoozeUsed,
        "prayer" to prayer,
        "scheduledAtEpochMillis" to scheduledAtEpochMillis,
        "strictness" to strictness,
    )
}

/**
 * Every occurrence (and every snooze of it) gets its own PendingIntent. AlarmManager tells
 * PendingIntents apart by `Intent.filterEquals`, which ignores extras but compares the data
 * URI, so the URI is the real identity. The request code is only a secondary discriminator.
 */
object OccurrenceIdentity {
    /** Reserved range 0x20000000..0x2FFFFFFF, far from the fixed codes 1001-1003, 4001-4002, 4102-4103. */
    const val REQUEST_CODE_BASE = 0x20000000
    private const val HASH_MASK = 0x0FFFFFFF

    fun triggerUri(key: OccurrenceKey): String =
        "fajralarm://alarm/${dryRunSegment(key)}${key.prayer}/${key.scheduledAtEpochMillis}"

    fun followUpUri(key: OccurrenceKey): String =
        "fajralarm://ring/${key.prayer}/${key.scheduledAtEpochMillis}"

    fun snoozeUri(key: OccurrenceKey): String =
        "fajralarm://snooze/${dryRunSegment(key)}${key.prayer}/${key.scheduledAtEpochMillis}"

    fun requestCode(uri: String): Int = REQUEST_CODE_BASE + (fnv1a(uri) and HASH_MASK)

    private fun dryRunSegment(key: OccurrenceKey) = if (key.isDryRun) "dryrun/" else ""

    private fun fnv1a(text: String): Int {
        var hash = 0x811C9DC5.toInt()
        for (char in text) {
            hash = hash xor char.code
            hash *= 0x01000193
        }
        return hash
    }
}
