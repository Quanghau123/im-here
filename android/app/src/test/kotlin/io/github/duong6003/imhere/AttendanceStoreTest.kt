package io.github.duong6003.imhere

import io.github.duong6003.imhere.core.CheckOut
import io.github.duong6003.imhere.core.PhotoKind
import io.github.duong6003.imhere.core.TodayState
import java.io.File
import java.io.IOException
import java.time.Instant
import java.time.ZoneId
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertNull
import org.junit.jupiter.api.Assertions.assertThrows
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test
import org.junit.jupiter.api.io.TempDir

class AttendanceStoreTest {
    @TempDir
    lateinit var directory: File

    private val zone = ZoneId.of("Asia/Ho_Chi_Minh")
    private val arrival = Instant.parse("2026-12-10T01:44:00Z")
    private val departure = Instant.parse("2026-12-10T11:05:00Z")

    @Test
    fun `check in and check out persist iOS timestamps and file names`() {
        val store = AttendanceStore(directory)
        store.record(PhotoKind.checkIn, arrival, zone) { output, compact ->
            assertFalse(compact)
            output.write(1)
        }
        val saved = store.record(PhotoKind.checkOut, departure, zone) { output, _ -> output.write(2) }

        assertEquals(saved, AttendanceStore(directory).read())
        val entry = saved.checkins.getValue("2026-12-10")
        val checkout = requireNotNull(entry.checkOut)
        assertEquals("2026-12-10.jpg", entry.photoFile)
        assertEquals("2026-12-10-out.jpg", checkout.photoFile)
        assertEquals(1, store.photo(entry.photoFile)?.readBytes()?.single()?.toInt())
        assertEquals(2, store.photo(requireNotNull(checkout.photoFile))?.readBytes()?.single()?.toInt())
        val json = File(directory, "attendance.json").readText()
        val timestamps = Regex("\"time\":([^,}]+)").findAll(json).map { it.groupValues[1].toDouble() }.toList()
        val expected = listOf(arrival, departure).map { (it.epochSecond - 978_307_200L).toDouble() }
        assertEquals(expected, timestamps)
        assertEquals(TodayState.Kind.checkedOut, TodayState.make(saved, departure, zone).kind)
    }

    @Test
    fun `rejects checkout without checkin and a duplicate checkin`() {
        val store = AttendanceStore(directory)
        assertThrows(IllegalStateException::class.java) {
            store.record(PhotoKind.checkOut, departure, zone) { _, _ -> error("Unexpected photo write") }
        }
        store.record(PhotoKind.checkIn, arrival, zone) { output, _ -> output.write(1) }
        assertThrows(IllegalStateException::class.java) {
            store.record(PhotoKind.checkIn, departure, zone) { _, _ -> error("Unexpected photo write") }
        }
        assertEquals(arrival, store.read().checkins.getValue("2026-12-10").time)
    }

    @Test
    fun `checkout at the recorded arrival is placed one second after it`() {
        val store = AttendanceStore(directory)
        store.record(PhotoKind.checkIn, arrival, zone) { output, _ -> output.write(1) }
        val saved = store.record(PhotoKind.checkOut, arrival, zone) { output, _ -> output.write(2) }
        assertEquals(arrival.plusSeconds(1), saved.checkins.getValue("2026-12-10").checkOut?.time)
    }

    @Test
    fun `failed photo write leaves prior attendance intact and allows a retry`() {
        val store = AttendanceStore(directory)
        val saved = store.record(PhotoKind.checkIn, arrival, zone) { output, _ -> output.write(1) }
        assertThrows(IOException::class.java) {
            store.record(PhotoKind.checkOut, departure, zone) { output, _ ->
                output.write(2)
                throw IOException("disk full")
            }
        }
        assertEquals(saved, store.read())
        assertEquals(listOf("2026-12-10.jpg"), File(directory, "checkins").list()?.toList())
        store.record(PhotoKind.checkOut, departure, zone) { output, _ -> output.write(2) }
        assertEquals(departure, store.read().checkins.getValue("2026-12-10").checkOut?.time)
    }

    @Test
    fun `failed JSON commit removes the photo it staged`() {
        val store = AttendanceStore(directory)
        assertThrows(IOException::class.java) {
            store.record(PhotoKind.checkIn, arrival, zone) { output, _ ->
                output.write(1)
                File(directory, "attendance.json").mkdir()
            }
        }
        assertEquals(emptyList<String>(), File(directory, "checkins").list()?.toList())
    }

    @Test
    fun `persists the available day off and overtime actions`() {
        val friday = arrival.plusSeconds(86_400L)
        val saturday = arrival.plusSeconds(2 * 86_400L)
        val store = AttendanceStore(directory)
        store.record(PhotoKind.checkIn, arrival, zone) { output, _ -> output.write(1) }
        assertEquals(setOf("2026-12-12"), store.apply(TodayState.Action.markOvertime, saturday, zone).overtimeDays)
        assertTrue(store.apply(TodayState.Action.cancelOvertime, saturday, zone).overtimeDays.isEmpty())
        assertEquals(setOf("2026-12-11"), store.apply(TodayState.Action.markOff, friday, zone).offDays)
        assertTrue(store.apply(TodayState.Action.cancelOff, friday, zone).offDays.isEmpty())
    }

    @Test
    fun `retaking current photos preserves both timestamps and rejects past days`() {
        val day = "2026-12-10"
        val store = AttendanceStore(directory)
        store.record(PhotoKind.checkIn, arrival, zone) { output, _ -> output.write(1) }
        val saved = store.record(PhotoKind.checkOut, departure, zone) { output, _ -> output.write(2) }
        store.retake(PhotoKind.checkIn, day, departure, zone) { output, _ -> output.write(3) }
        store.retake(PhotoKind.checkOut, day, departure, zone) { output, _ -> output.write(4) }
        assertEquals(saved, store.read())
        assertEquals(3, store.photo("$day.jpg")?.readBytes()?.single()?.toInt())
        assertEquals(4, store.photo("$day-out.jpg")?.readBytes()?.single()?.toInt())

        assertThrows(IOException::class.java) {
            store.retake(PhotoKind.checkOut, day, departure, zone) { output, _ ->
                output.write(5)
                throw IOException("disk full")
            }
        }
        assertEquals(4, store.photo("$day-out.jpg")?.readBytes()?.single()?.toInt())
        assertThrows(IllegalStateException::class.java) {
            store.retake(PhotoKind.checkIn, day, departure.plusSeconds(86_400), zone) { _, _ -> error("Unexpected write") }
        }
    }

    @Test
    fun `a legacy checkout without a photo can be completed on Today`() {
        val day = "2026-12-10"
        val store = AttendanceStore(directory)
        val saved = store.record(PhotoKind.checkIn, arrival, zone) { output, _ -> output.write(1) }
        val entry = saved.checkins.getValue(day).copy(checkOut = CheckOut(departure))
        val legacy = store.updateSettings { it.copy(checkins = mapOf(day to entry)) }
        assertTrue(TodayState.make(legacy, departure, zone, requiresCheckOutPhoto = true).canHoldToCheckOut)
        val completed = store.record(PhotoKind.checkOut, departure, zone) { output, _ -> output.write(2) }
        assertEquals(CheckOut(departure, "$day-out.jpg"), completed.checkins.getValue(day).checkOut)
    }

    @Test
    fun `settings persist and retention deletes only expired files`() {
        val store = AttendanceStore(directory)
        store.record(PhotoKind.checkIn, arrival, zone) { output, _ -> output.write(1) }
        store.record(PhotoKind.checkOut, departure, zone) { output, _ -> output.write(2) }
        store.record(PhotoKind.checkIn, arrival.plusSeconds(86_400), zone) { output, _ -> output.write(3) }
        val saved = store.updateSettings {
            it.copy(
                workDays = setOf(2, 4), workStartHour = 8, workStartMinute = 30,
                workEndHour = 17, workEndMinute = 45, remindersOn = false, checkoutRemindersOn = true,
                reminderRepeats = 3, reminderRepeatMinutes = 15, photoRetentionDays = 30, compactPhotos = true,
            )
        }
        val boundary = arrival.plusSeconds(30 * 86_400L)
        val later = boundary.plusSeconds(86_400)

        assertEquals(0, store.expiredPhotoDays(30, boundary, zone))
        assertFalse(store.pruneExpiredPhotos(boundary, zone))
        assertEquals(1, store.expiredPhotoDays(30, later, zone))
        assertTrue(store.pruneExpiredPhotos(later, zone))
        assertFalse(store.pruneExpiredPhotos(later, zone))
        assertNull(store.photo("2026-12-10.jpg"))
        assertNull(store.photo("2026-12-10-out.jpg"))
        assertTrue(store.photo("2026-12-11.jpg")?.exists() == true)
        assertEquals(saved, AttendanceStore(directory).read())
    }
}
