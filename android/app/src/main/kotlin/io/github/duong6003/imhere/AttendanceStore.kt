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
import java.nio.charset.CharacterCodingException
import java.nio.file.Files
import java.nio.file.NoSuchFileException
import java.nio.file.StandardCopyOption.ATOMIC_MOVE
import java.time.Instant
import java.time.ZoneId
import java.util.UUID

internal class AttendanceStore(private val directory: File) {
    private companion object {
        // The application owns one store. Reopened handles also share the transaction lock.
        val lock = Any()
        val managedMedia = Regex("""\d{4}-\d{2}-\d{2}(-out)?\.(jpg|mp4)""")
    }
    private val json = File(directory, "attendance.json")
    private val photos = File(directory, "checkins")

    data class Opened(val data: AttendanceData, val recoveryFolder: String? = null)

    fun open(): Opened = synchronized(lock) {
        val data = try {
            read()
        } catch (error: Exception) {
            if (error !is IllegalArgumentException && error !is CharacterCodingException) throw error
            // Preserve the original media too, since the unreadable JSON cannot identify its owners.
            val recovery = File(directory, "attendance-recovery-${UUID.randomUUID()}")
            Files.createDirectory(recovery.toPath())
            File(recovery, "attendance.corrupt.json").writeAtomically { output ->
                json.inputStream().use { it.copyTo(output) }
            }
            if (photos.isDirectory) Files.move(photos.toPath(), File(recovery, photos.name).toPath(), ATOMIC_MOVE)
            Files.delete(json.toPath())
            cleanPending(directory)
            return Opened(AttendanceData(), recovery.name)
        }
        val referenced = buildSet {
            data.checkins.values.forEach { entry ->
                add(entry.photoFile)
                entry.videoFile?.let(::add)
                entry.checkOut?.photoFile?.let(::add)
                entry.checkOut?.videoFile?.let(::add)
            }
        }
        cleanPending(directory)
        cleanPending(photos)
        photos.listFiles()?.forEach { file ->
            if (managedMedia.matches(file.name) && file.name !in referenced && file.isFile) file.delete()
        }
        Opened(data)
    }

    private fun cleanPending(folder: File) {
        folder.listFiles()?.forEach { file ->
            if (file.name.startsWith(".pending-") && file.name.endsWith(".tmp") && file.isFile) file.delete()
        }
    }

    fun read(): AttendanceData = synchronized(lock) {
        val bytes = try {
            Files.readAllBytes(json.toPath())
        } catch (_: NoSuchFileException) {
            return AttendanceData()
        }
        AttendanceJson.decode(bytes.decodeToString(throwOnInvalidSequence = true))
    }

    // Construct paths without a disk read. Callers resolve/decode them on the I/O dispatcher.
    fun photoPath(name: String): File? = File(photos, name).takeIf {
        name.isNotEmpty() && name != "." && name != ".." && File(name).name == name
    }

    internal fun photo(name: String): File? = synchronized(lock) { photoPath(name)?.takeIf { it.isFile } }

    fun record(
        kind: PhotoKind,
        time: Instant,
        zone: ZoneId,
        beforeCommit: () -> Unit = {},
        writeJpeg: (FileOutputStream, compact: Boolean) -> Unit,
    ): AttendanceData = synchronized(lock) {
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
                val arrival = checkNotNull(checkIn.arrivalTime)
                val checkOutTime = if (time > arrival) time else arrival.plusSeconds(1)
                if (zone.dayKey(checkOutTime) != key) throw CaptureDayChanged()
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
            beforeCommit()
            write(updated)
        } catch (error: Exception) {
            photo.delete()
            throw error
        }
        return updated
    }

    fun saveCapture(target: CaptureTarget, draft: File, receipt: File, now: () -> Instant = Instant::now): AttendanceData =
        synchronized(lock) {
            target.checkDay(now())
            if (target.retake) {
                val data = read()
                val photo = retakePath(data, target.day, target.kind)
                Files.createDirectories(photos.toPath())
                // If a restored session has a receipt but no draft, the atomic retake finished.
                receipt.writeAtomically {}
                target.checkDay(now())
                Files.move(draft.toPath(), photo.toPath(), ATOMIC_MOVE)
                data
            } else {
                record(target.kind, target.time, target.zone, beforeCommit = { target.checkDay(now()) }) { output, _ ->
                    draft.inputStream().use { it.copyTo(output) }
                }.also { draft.delete() }
            }
        }

    private fun retakePath(data: AttendanceData, day: DayKey, kind: PhotoKind): File {
        val entry = data.checkins.getValue(day)
        val name = when (kind) {
            PhotoKind.checkIn -> entry.photoFile
            PhotoKind.checkOut -> checkNotNull(entry.checkOut?.photoFile)
        }
        return checkNotNull(photoPath(name))
    }

    fun updateSettings(update: (AttendanceData) -> AttendanceData): AttendanceData = synchronized(lock) {
        update(read()).also(::write)
    }

    fun expiredPhotoDays(retentionDays: Int, now: Instant, zone: ZoneId): Int = synchronized(lock) {
        expiredPhotos(read(), retentionDays, now, zone).size
    }

    fun pruneExpiredPhotos(now: Instant, zone: ZoneId): Boolean = synchronized(lock) {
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

    fun apply(action: TodayState.Action, now: Instant, zone: ZoneId): AttendanceData = synchronized(lock) {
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

internal fun File.writeAtomically(write: (FileOutputStream) -> Unit) {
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
