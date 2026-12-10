package io.github.duong6003.imhere

import io.github.duong6003.imhere.core.AttendanceData
import io.github.duong6003.imhere.core.AttendanceJson
import io.github.duong6003.imhere.core.CheckIn
import io.github.duong6003.imhere.core.CheckOut
import io.github.duong6003.imhere.core.DayKey
import io.github.duong6003.imhere.core.PhotoKind
import io.github.duong6003.imhere.core.TodayState
import io.github.duong6003.imhere.core.date
import io.github.duong6003.imhere.core.dayKey
import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.nio.file.Files
import java.nio.file.NoSuchFileException
import java.nio.file.StandardCopyOption.ATOMIC_MOVE
import java.time.Instant
import java.time.ZoneId

internal class AttendanceStore(directory: File) {
    private val json = File(directory, "attendance.json")
    private val photos = File(directory, "checkins")

    fun read(): AttendanceData = try {
        AttendanceJson.decode(Files.readAllBytes(json.toPath()).decodeToString())
    } catch (_: NoSuchFileException) {
        AttendanceData()
    }

    fun photo(name: String): File? = File(photos, name).takeIf {
        File(name).name == name && it.isFile
    }

    @Synchronized
    fun record(
        kind: PhotoKind,
        time: Instant,
        zone: ZoneId,
        writeJpeg: (FileOutputStream, compact: Boolean) -> Unit,
    ): AttendanceData {
        val data = read()
        val state = TodayState.make(data, time, zone, requiresCheckOutPhoto = true)
        val key = zone.dayKey(time)
        val name: String
        val entry = when (kind) {
            PhotoKind.checkIn -> {
                check(state.canHoldToCheckIn)
                name = "$key.jpg"
                CheckIn(time, name)
            }
            PhotoKind.checkOut -> {
                check(state.canHoldToCheckOut)
                val checkIn = data.checkins.getValue(key)
                val checkOutTime = if (time > checkIn.time) time else checkIn.time.plusSeconds(1)
                check(zone.dayKey(checkOutTime) == key)
                name = "$key-out.jpg"
                checkIn.copy(checkOut = CheckOut(checkOutTime, name))
            }
        }

        val updated = data.copy(checkins = data.checkins + (key to entry))
        val photo = File(photos, name)
        // Publish the JPEG first so a committed record never points at an incomplete photo.
        Files.createDirectories(photos.toPath())
        photo.writeAtomically { writeJpeg(it, data.compactPhotos) }
        try {
            write(updated)
        } catch (error: Exception) {
            photo.delete()
            throw error
        }
        return updated
    }

    @Synchronized
    fun retake(
        kind: PhotoKind,
        day: DayKey,
        now: Instant,
        zone: ZoneId,
        writeJpeg: (FileOutputStream, compact: Boolean) -> Unit,
    ): AttendanceData {
        check(day == zone.dayKey(now))
        val data = read()
        val entry = data.checkins.getValue(day)
        val name = when (kind) {
            PhotoKind.checkIn -> entry.photoFile
            PhotoKind.checkOut -> checkNotNull(entry.checkOut?.photoFile)
        }
        check(name.isNotEmpty() && File(name).name == name)
        Files.createDirectories(photos.toPath())
        File(photos, name).writeAtomically { writeJpeg(it, data.compactPhotos) }
        return data
    }

    @Synchronized
    fun updateSettings(update: (AttendanceData) -> AttendanceData): AttendanceData =
        update(read()).also(::write)

    @Synchronized
    fun expiredPhotoDays(retentionDays: Int, now: Instant, zone: ZoneId): Int =
        expiredPhotos(read(), retentionDays, now, zone).size

    @Synchronized
    fun pruneExpiredPhotos(now: Instant, zone: ZoneId): Boolean {
        val data = read()
        val retention = data.photoRetentionDays ?: return false
        val expired = expiredPhotos(data, retention, now, zone).flatten().distinct()
        val failures = expired.count { !it.delete() && it.exists() }
        if (failures > 0) throw IOException("Could not delete $failures expired photos")
        return expired.isNotEmpty()
    }

    private fun expiredPhotos(data: AttendanceData, retention: Int, now: Instant, zone: ZoneId): List<List<File>> {
        if (retention <= 0) return emptyList()
        val cutoff = now.atZone(zone).toLocalDate().minusDays(retention.toLong())
        return data.checkins.mapNotNull { (key, entry) ->
            val date = zone.date(key)?.atZone(zone)?.toLocalDate() ?: return@mapNotNull null
            if (date >= cutoff) return@mapNotNull null
            listOfNotNull(photo(entry.photoFile), entry.checkOut?.photoFile?.let(::photo))
                .takeIf { it.isNotEmpty() }
        }
    }

    @Synchronized
    fun apply(action: TodayState.Action, now: Instant, zone: ZoneId): AttendanceData {
        val data = read()
        if (TodayState.make(data, now, zone).action != action) return data
        val key = zone.dayKey(now)
        val updated = when (action) {
            TodayState.Action.markOff -> data.copy(offDays = data.offDays + key, overtimeDays = data.overtimeDays - key)
            TodayState.Action.cancelOff -> data.copy(offDays = data.offDays - key)
            TodayState.Action.markOvertime -> data.copy(overtimeDays = data.overtimeDays + key, offDays = data.offDays - key)
            TodayState.Action.cancelOvertime -> data.copy(overtimeDays = data.overtimeDays - key)
        }
        write(updated)
        return updated
    }

    private fun write(data: AttendanceData) = json.writeAtomically {
        it.write(AttendanceJson.encode(data).encodeToByteArray())
    }
}

private fun File.writeAtomically(write: (FileOutputStream) -> Unit) {
    val staged = Files.createTempFile(toPath().parent, ".pending-", ".tmp").toFile()
    try {
        FileOutputStream(staged).use {
            write(it)
            it.fd.sync()
        }
        Files.move(staged.toPath(), toPath(), ATOMIC_MOVE)
    } finally {
        staged.delete()
    }
}
