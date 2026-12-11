package io.github.duong6003.imhere

import io.github.duong6003.imhere.core.AttendanceData
import io.github.duong6003.imhere.core.DayKey
import io.github.duong6003.imhere.core.PhotoKind
import io.github.duong6003.imhere.core.dayKey
import java.io.File
import java.time.Instant
import java.time.ZoneId
import java.util.UUID

internal data class CaptureTarget(
    val kind: PhotoKind,
    val day: DayKey,
    val time: Instant,
    val zone: ZoneId,
    val retake: Boolean,
    val id: String = UUID.randomUUID().toString(),
) {
    fun checkDay(now: Instant) {
        if (zone.dayKey(time) != day || zone.dayKey(now) != day) throw CaptureDayChanged()
    }

    fun isCommitted(data: AttendanceData, draft: File, receipt: File): Boolean {
        val entry = data.checkins[day]
        val recordedPhoto = if (kind == PhotoKind.checkIn) entry?.photoFile else entry?.checkOut?.photoFile
        return when {
            retake -> recordedPhoto == "$retakeStem.jpg" || (receipt.isFile && !draft.exists())
            kind == PhotoKind.checkIn -> entry != null
            else -> entry?.checkOut?.photoFile != null
        }
    }

    val retakeStem: String get() = "$day${if (kind == PhotoKind.checkOut) "-out" else ""}-$id"

    fun save() = arrayListOf(kind.name, day, time.toString(), zone.id, retake.toString(), id)

    companion object {
        fun restore(values: ArrayList<String>?) = values?.let {
            CaptureTarget(PhotoKind.valueOf(it[0]), it[1], Instant.parse(it[2]), ZoneId.of(it[3]), it[4].toBoolean(), it[5])
        }
    }
}

internal class CaptureDayChanged : IllegalStateException()
