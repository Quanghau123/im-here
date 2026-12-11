package io.github.duong6003.imhere.core

import java.io.DataInputStream
import java.io.DataOutputStream
import java.io.EOFException
import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.io.InputStream
import java.io.OutputStream
import java.nio.file.Files
import java.nio.file.LinkOption.NOFOLLOW_LINKS
import java.security.DigestInputStream
import java.security.DigestOutputStream
import java.security.MessageDigest
import kotlinx.serialization.Serializable

class BackupException(val reason: Reason, cause: Throwable? = null) : IOException(reason.message, cause) {
    enum class Reason(val message: String) {
        NotIminBackup("Tệp này không phải bản sao lưu của imin. Hãy chọn tệp .iminbackup do imin tạo."),
        UnsupportedVersion("Phiên bản bản sao lưu chưa được hỗ trợ. Hãy cập nhật imin rồi thử lại."),
        Damaged("Bản sao lưu bị hỏng hoặc chưa đầy đủ. Hãy tải lại tệp hoặc chọn bản sao lưu khác."),
        CannotRead("Không đọc được bản sao lưu. Hãy tải tệp về thiết bị rồi chọn lại tệp."),
        CannotCreate("Không tạo được bản sao lưu. Hãy kiểm tra dung lượng trống rồi thử lại."),
        CannotRestore("Không khôi phục được bản sao lưu. Hãy kiểm tra dung lượng trống rồi thử lại."),
        DataChanged("Dữ liệu đã thay đổi trong khi xử lý. Hãy thử lại khi đã lưu xong các thay đổi."),
        BackupChanged("Bản sao lưu đã thay đổi sau khi đọc thử. Hãy chọn lại tệp để kiểm tra trước khi khôi phục."),
        RollbackFailed("Không thể đưa ảnh và video cũ về vị trí ban đầu. Tệp cũ vẫn được giữ trên thiết bị. Hãy liên hệ hỗ trợ trước khi thử lại."),
    }
}

@Serializable
data class BackupPreferences(val skyMode: String, val companion: String) {
    internal val valid get() = skyMode in setOf("auto", "dawn", "day", "dusk", "night") &&
        companion in setOf("off", "dom", "cloud", "sparrow", "cat", "panda")
}

@ConsistentCopyVisibility
data class BackupSummary internal constructor(
    val presentDayCount: Int,
    val firstDay: DayKey?,
    val lastDay: DayKey?,
    internal val fingerprint: String,
)

object AttendanceBackup {
    private val signature = "imin-backup\n".encodeToByteArray()
    private const val version = 1
    private const val chunkSize = 1_048_576
    private const val metadataLimit = 64L * chunkSize

    @Serializable
    private data class Media(val name: String, val size: ULong)

    @Serializable
    private data class Manifest(val attendanceSize: ULong, val preferences: BackupPreferences, val media: List<Media>)

    data class Restored(val data: AttendanceData, val preferences: BackupPreferences)

    fun write(output: OutputStream, data: AttendanceData, preferences: BackupPreferences, mediaDirectory: File) {
        val reason = BackupException.Reason.CannotCreate
        try {
            validate(data)
            check(preferences.valid)
            val media = if (mediaDirectory.exists()) Files.newDirectoryStream(mediaDirectory.toPath()).use { paths ->
                paths.filter { Files.isRegularFile(it, NOFOLLOW_LINKS) }.map { path ->
                    val name = path.fileName.toString()
                    check(isFilename(name))
                    Media(name, Files.size(path).toULong())
                }.sortedBy { it.name }
            } else emptyList()
            val attendance = AttendanceJson.encode(data).encodeToByteArray()
            val manifest = AttendanceJson.format.encodeToString(
                Manifest(attendance.size.toULong(), preferences, media),
            ).encodeToByteArray()
            check(attendance.size <= metadataLimit && manifest.size <= metadataLimit)

            val digest = DigestOutputStream(output, MessageDigest.getInstance("SHA-256"))
            val stream = DataOutputStream(digest)
            stream.write(signature)
            stream.writeByte(version)
            stream.writeLong(manifest.size.toLong())
            stream.write(manifest)
            stream.write(attendance)
            val buffer = ByteArray(chunkSize)
            for (item in media) {
                DataInputStream(File(mediaDirectory, item.name).inputStream()).use { input ->
                    transfer(input, stream, item.size.toLong(), buffer)
                    check(input.read() == -1)
                }
            }
            output.write(digest.messageDigest.digest())
        } catch (error: Exception) {
            throw BackupException(reason, error)
        }
    }

    fun inspect(input: InputStream): BackupSummary = read(input).second

    /** Extract only into a fresh directory that the caller can discard on any failure. */
    fun stage(input: InputStream, matching: BackupSummary, attendance: File, media: File): Restored {
        try {
            Files.createDirectory(media.toPath())
            val (restored, summary) = read(input, attendance, media)
            if (summary != matching) throw BackupException(BackupException.Reason.BackupChanged)
            return restored
        } catch (error: BackupException) {
            throw error
        } catch (error: IOException) {
            throw BackupException(BackupException.Reason.CannotRestore, error)
        }
    }

    private fun read(input: InputStream, attendance: File? = null, media: File? = null): Pair<Restored, BackupSummary> {
        val digest = DigestInputStream(input, MessageDigest.getInstance("SHA-256"))
        val stream = DataInputStream(digest)
        try {
            val actual = ByteArray(signature.size)
            for (index in actual.indices) {
                val next = stream.read()
                if (next == -1) {
                    throw if (index == 0) BackupException(BackupException.Reason.NotIminBackup) else damaged()
                }
                if (next != signature[index].toInt()) throw BackupException(BackupException.Reason.NotIminBackup)
            }
            if (stream.readUnsignedByte() != version) throw BackupException(BackupException.Reason.UnsupportedVersion)
            val manifest = AttendanceJson.format.decodeFromString<Manifest>(stream.metadata(stream.readLong().toULong()).strictText())
            if (!manifest.preferences.valid || manifest.media.any { !isFilename(it.name) || it.size > Long.MAX_VALUE.toULong() } ||
                manifest.media.map { it.name }.toSet().size != manifest.media.size
            ) throw damaged()

            val json = stream.metadata(manifest.attendanceSize)
            val data = AttendanceJson.decode(json.strictText())
            validate(data)
            val buffer = ByteArray(chunkSize)
            for (item in manifest.media) {
                if (media == null) transfer(stream, null, item.size.toLong(), buffer)
                else writeStaged(File(media, item.name)) { transfer(stream, it, item.size.toLong(), buffer) }
            }

            val fingerprint = digest.messageDigest.digest()
            digest.on(false)
            val expected = ByteArray(fingerprint.size).also(stream::readFully)
            if (!MessageDigest.isEqual(fingerprint, expected) || stream.read() != -1) throw damaged()

            attendance?.let { writeStaged(it) { output -> output.write(json) } }
            val keys = data.checkins.keys
            val summary = BackupSummary(keys.size, keys.minOrNull(), keys.maxOrNull(), fingerprint.toHexString())
            return Restored(data, manifest.preferences) to summary
        } catch (error: BackupException) {
            throw error
        } catch (error: EOFException) {
            throw damaged(error)
        } catch (error: IllegalArgumentException) {
            throw damaged(error)
        } catch (error: java.nio.charset.CharacterCodingException) {
            throw damaged(error)
        } catch (error: IOException) {
            throw BackupException(BackupException.Reason.CannotRead, error)
        }
    }

    private fun writeStaged(file: File, write: (FileOutputStream) -> Unit) {
        try {
            Files.createFile(file.toPath())
            FileOutputStream(file).use {
                write(it)
                it.fd.sync()
            }
        } catch (error: EOFException) {
            throw error
        } catch (error: IOException) {
            throw BackupException(BackupException.Reason.CannotRestore, error)
        }
    }

    private fun DataInputStream.metadata(size: ULong): ByteArray {
        if (size == 0uL || size > metadataLimit.toULong()) throw damaged()
        return ByteArray(size.toInt()).also(::readFully)
    }

    private fun ByteArray.strictText() = decodeToString(throwOnInvalidSequence = true)

    private fun transfer(input: DataInputStream, output: OutputStream?, size: Long, buffer: ByteArray) {
        var remaining = size
        while (remaining > 0) {
            val count = minOf(remaining, buffer.size.toLong()).toInt()
            input.readFully(buffer, 0, count)
            output?.write(buffer, 0, count)
            remaining -= count
        }
    }

    private val dayPattern = Regex("[0-9]{4}-[0-9]{2}-[0-9]{2}")

    private fun validate(data: AttendanceData) {
        val days = data.checkins.keys + data.offDays + data.overtimeDays
        if (days.any { !dayPattern.matches(it) || it.substring(5, 7).toInt() !in 1..13 ||
                it.substring(8).toInt() !in 1..31 } ||
            data.workStartHour !in 0..23 || data.workEndHour !in 0..23 ||
            data.workStartMinute !in 0..59 || data.workEndMinute !in 0..59 || (data.photoRetentionDays ?: 0) < 0
        ) throw damaged()
        // Photo retention intentionally leaves references to media that are no longer on disk.
        for (entry in data.checkins.values) {
            val names = listOfNotNull(entry.photoFile, entry.videoFile, entry.checkOut?.photoFile, entry.checkOut?.videoFile)
            if (names.any { it.isNotEmpty() && !isFilename(it) }) throw damaged()
        }
    }

    private fun isFilename(name: String) = name.isNotEmpty() && name != "." && name != ".." &&
        name.none { it == '/' || it == '\\' || it == '\u0000' }

    private fun damaged(cause: Throwable? = null) = BackupException(BackupException.Reason.Damaged, cause)
}
