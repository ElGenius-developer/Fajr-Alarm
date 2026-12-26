package com.elgenius.fajralarm.fajr_alarm

import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject

/** The single-key format v1.0 wrote; any field may be absent. */
data class LegacyAlarmState(
    val scheduledAtEpochMillis: Long?,
    val isDryRun: Boolean,
    val snoozedAtEpochMillis: Long?,
    val snoozeDueAtEpochMillis: Long?,
    val snoozeIsDryRun: Boolean,
)

data class MigratedState(
    val scheduled: Occurrence?,
    val snooze: SnoozeRecord?,
)

object LegacyMigration {
    /**
     * When to register the migrated v1.0 alarm, or null to leave it alone. A fired v1.0
     * PendingIntent still "exists", so only a recently due one may ring again.
     */
    fun triggerAt(scheduledAtEpochMillis: Long, nowEpochMillis: Long, legacyPending: Boolean): Long? = when {
        scheduledAtEpochMillis > nowEpochMillis -> scheduledAtEpochMillis
        legacyPending && nowEpochMillis - scheduledAtEpochMillis < BootRestorePolicy.STALE_GRACE_MS ->
            nowEpochMillis + BootRestorePolicy.OVERDUE_RING_DELAY_MS
        else -> null
    }

    /** A v1.0 alarm is always a Fajr/strict occurrence. */
    fun migrate(legacy: LegacyAlarmState): MigratedState {
        val scheduled = legacy.scheduledAtEpochMillis?.takeIf { it > 0L }?.let {
            Occurrence(AlarmDefaults.PRAYER, it, AlarmDefaults.STRICTNESS, legacy.isDryRun)
        }
        val snoozedAt = legacy.snoozedAtEpochMillis?.takeIf { it > 0L }
        val dueAt = legacy.snoozeDueAtEpochMillis?.takeIf { it > 0L }
        val snooze = if (snoozedAt != null && dueAt != null) {
            SnoozeRecord(
                prayer = AlarmDefaults.PRAYER,
                occurrenceAtEpochMillis = scheduled?.scheduledAtEpochMillis ?: snoozedAt,
                strictness = AlarmDefaults.STRICTNESS,
                isDryRun = legacy.snoozeIsDryRun,
                dueAtEpochMillis = dueAt,
                firstSnoozedAtEpochMillis = snoozedAt,
            )
        } else {
            null
        }
        return MigratedState(scheduled, snooze)
    }
}

/** Unreadable entries are skipped one by one; a corrupt array yields an empty list, never a crash. */
object AlarmStateCodec {
    fun encodeSessions(sessions: List<RingSession>): String = JSONArray().also { array ->
        sessions.forEach {
            array.put(
                JSONObject()
                    .put("prayer", it.prayer)
                    .put("scheduledAt", it.scheduledAtEpochMillis)
                    .put("strictness", it.strictness)
                    .put("ringsUsed", it.ringsUsed)
                    .put("ringStartedAt", it.ringStartedAtEpochMillis)
                    .put("followUpAt", it.followUpAtEpochMillis)
                    .put("followUpRings", it.followUpRings)
                    .put("inChallenge", it.inChallenge),
            )
        }
    }.toString()

    fun decodeSessions(json: String?): List<RingSession> = decode(json) {
        RingSession(
            prayer = it.getString("prayer"),
            scheduledAtEpochMillis = it.getLong("scheduledAt"),
            strictness = it.getString("strictness"),
            ringsUsed = it.getInt("ringsUsed"),
            ringStartedAtEpochMillis = it.getLong("ringStartedAt"),
            followUpAtEpochMillis = it.getLong("followUpAt"),
            followUpRings = it.getBoolean("followUpRings"),
            inChallenge = it.optBoolean("inChallenge"),
        )
    }

    fun encodeMerges(entries: List<MergeEntry>): String = JSONArray(
        entries.map {
            occurrenceToJson(it.member)
                .put("leadPrayer", it.lead.prayer)
                .put("leadScheduledAt", it.lead.scheduledAtEpochMillis)
        },
    ).toString()

    fun decodeMerges(raw: String?): List<MergeEntry> = decode(raw) {
        MergeEntry(
            lead = OccurrenceKey(it.getString("leadPrayer"), it.getLong("leadScheduledAt"), false),
            member = occurrenceFromJson(it),
        )
    }

    fun encodeFinished(records: List<FinishedRecord>): String = JSONArray().also { array ->
        records.forEach {
            array.put(
                JSONObject()
                    .put("prayer", it.prayer)
                    .put("scheduledAt", it.scheduledAtEpochMillis)
                    .put("outcome", it.outcome)
                    .put("at", it.atEpochMillis),
            )
        }
    }.toString()

    fun decodeFinished(json: String?): List<FinishedRecord> = decode(json) {
        FinishedRecord(it.getString("prayer"), it.getLong("scheduledAt"), it.getString("outcome"), it.getLong("at"))
    }

    fun encodeOccurrences(items: List<Occurrence>): String =
        JSONArray(items.map(::occurrenceToJson)).toString()

    fun decodeOccurrences(raw: String?): List<Occurrence> = decode(raw, ::occurrenceFromJson)

    fun encodeSnoozes(items: List<SnoozeRecord>): String =
        JSONArray(items.map(::snoozeToJson)).toString()

    fun decodeSnoozes(raw: String?): List<SnoozeRecord> =
        decode(raw) { json ->
            SnoozeRecord(
                prayer = json.getString("prayer"),
                occurrenceAtEpochMillis = json.getLong("occurrenceAt"),
                strictness = json.optString("strictness", AlarmDefaults.STRICTNESS),
                isDryRun = json.optBoolean("isDryRun", false),
                dueAtEpochMillis = json.getLong("dueAt"),
                firstSnoozedAtEpochMillis = json.getLong("firstSnoozedAt"),
            )
        }

    private fun <T> decode(raw: String?, parse: (JSONObject) -> T): List<T> {
        if (raw.isNullOrBlank()) return emptyList()
        val array = try {
            JSONArray(raw)
        } catch (_: JSONException) {
            return emptyList()
        }
        return (0 until array.length()).mapNotNull { index ->
            try {
                parse(array.getJSONObject(index))
            } catch (_: JSONException) {
                null
            }
        }
    }

    private fun occurrenceToJson(item: Occurrence) = JSONObject()
        .put("prayer", item.prayer)
        .put("scheduledAt", item.scheduledAtEpochMillis)
        .put("strictness", item.strictness)
        .put("isDryRun", item.isDryRun)

    private fun occurrenceFromJson(json: JSONObject) = Occurrence(
        prayer = json.getString("prayer"),
        scheduledAtEpochMillis = json.getLong("scheduledAt"),
        strictness = json.optString("strictness", AlarmDefaults.STRICTNESS),
        isDryRun = json.optBoolean("isDryRun", false),
    )

    private fun snoozeToJson(item: SnoozeRecord) = JSONObject()
        .put("prayer", item.prayer)
        .put("occurrenceAt", item.occurrenceAtEpochMillis)
        .put("strictness", item.strictness)
        .put("isDryRun", item.isDryRun)
        .put("dueAt", item.dueAtEpochMillis)
        .put("firstSnoozedAt", item.firstSnoozedAtEpochMillis)
}
