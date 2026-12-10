@file:UseContextualSerialization(Instant::class)

package io.github.duong6003.imhere.core

import java.time.Instant
import kotlinx.serialization.KSerializer
import kotlinx.serialization.Serializable
import kotlinx.serialization.SerializationException
import kotlinx.serialization.UseContextualSerialization
import kotlinx.serialization.encoding.Decoder
import kotlinx.serialization.encoding.Encoder

typealias DayKey = String

enum class PhotoKind {
    checkIn,
    checkOut;

    val other: PhotoKind
        get() = if (this == checkIn) checkOut else checkIn
}

@Serializable
data class CheckOut(
    val time: Instant,
    val photoFile: String? = null,
    val videoFile: String? = null,
)

enum class HalfDayStatus { missingOut, missingIn }

@Serializable(with = CheckInSerializer::class)
data class CheckIn(
    val time: Instant?,
    val photoFile: String,
    val videoFile: String? = null,
    val checkOut: CheckOut? = null,
) {
    val arrivalTime: Instant?
        get() = if (checkOut != null && photoFile.isEmpty() && videoFile == null) null else time

    val halfDayStatus: HalfDayStatus?
        get() = when {
            arrivalTime == null && checkOut != null -> HalfDayStatus.missingIn
            checkOut?.photoFile == null -> HalfDayStatus.missingOut
            else -> null
        }
}

internal object CheckInSerializer : KSerializer<CheckIn> {
    @Serializable
    private data class Fields(
        val time: Instant? = null,
        val photoFile: String? = null,
        val videoFile: String? = null,
        val checkOut: CheckOut? = null,
    )

    private val fields = Fields.serializer()
    override val descriptor = fields.descriptor

    override fun deserialize(decoder: Decoder): CheckIn {
        val entry = decoder.decodeSerializableValue(fields)
        if (entry.checkOut == null && (entry.time == null || entry.photoFile == null)) {
            throw SerializationException("Check-in without checkout requires time and photoFile")
        }
        return CheckIn(entry.time, entry.photoFile.orEmpty(), entry.videoFile, entry.checkOut)
    }

    override fun serialize(encoder: Encoder, value: CheckIn) {
        encoder.encodeSerializableValue(fields, Fields(value.time, value.photoFile, value.videoFile, value.checkOut))
    }
}

@Serializable
data class AttendanceData(
    val checkins: Map<DayKey, CheckIn> = emptyMap(),
    val workDays: Set<Int> = setOf(2, 3, 4, 5, 6),
    val offDays: Set<DayKey> = emptySet(),
    val overtimeDays: Set<DayKey> = emptySet(),
    val workStartHour: Int = 9,
    val workStartMinute: Int = 0,
    val remindersOn: Boolean = true,
    val workEndHour: Int = 18,
    val workEndMinute: Int = 0,
    val checkoutRemindersOn: Boolean = false,
    val photoRetentionDays: Int? = null,
    val compactPhotos: Boolean = false,
    val reminderRepeats: Int = 1,
    val reminderRepeatMinutes: Int = 10,
    val alarmRemindersOn: Boolean = false,
)
