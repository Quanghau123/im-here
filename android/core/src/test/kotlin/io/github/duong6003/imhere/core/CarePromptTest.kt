package io.github.duong6003.imhere.core

import java.time.Instant
import java.time.ZoneId
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertNull
import org.junit.jupiter.api.Test

class CarePromptTest {
    private val zone = ZoneId.of("Asia/Ho_Chi_Minh")
    private val friday = Instant.parse("2026-12-11T01:00:00Z")
    private val monday = Instant.parse("2026-12-14T01:00:00Z")
    private val thursday = "2026-12-10"
    private val entry = CheckIn(Instant.parse("2026-12-10T02:00:00Z"), "in.jpg")
    private val data = AttendanceData(checkins = mapOf(thursday to entry))

    @Test
    fun `asks about a missed workday after the weekend`() {
        val prompt = requireNotNull(CarePrompt.make(data, emptySet(), monday, zone))
        assertEquals(CarePrompt("2026-12-11", 6, 3, 0, CarePrompt.Kind.Missed), prompt)
        assertEquals("Thứ Sáu nghỉ ngơi có khoẻ không? Chào mừng quay lại nhé.", prompt.message)
        assertEquals("Thứ Sáu có ổn không?", prompt.widgetMessage)
        assertNull(CarePrompt.make(data.copy(offDays = setOf("2026-12-11")), emptySet(), monday, zone))
    }

    @Test
    fun `legacy checkout without a photo counts as forgotten and uses the Foundation variant`() {
        val legacy = entry.copy(checkOut = CheckOut(requireNotNull(entry.time).plusSeconds(3600)))
        val prompt = requireNotNull(CarePrompt.make(data.copy(checkins = mapOf(thursday to legacy)), emptySet(), friday, zone))
        assertEquals(CarePrompt(thursday, 5, 1, 3, CarePrompt.Kind.ForgotCheckOut), prompt)
        assertEquals("Hôm qua chưa kịp chụp lúc về — chuỗi vẫn còn, hôm nay làm trọn vẹn nha.", prompt.message)
        assertEquals("Qua quên chụp ra nhỉ?", prompt.widgetMessage)
        assertEquals(0, CarePrompt.make(data, emptySet(), friday, ZoneId.of("UTC"))?.variant)
    }

    @Test
    fun `the closest due day stops the scan even when completed or dismissed`() {
        val older = data.copy(checkins = data.checkins + ("2026-12-09" to entry))
        val completed = entry.copy(checkOut = CheckOut(friday, "out.jpg"))
        assertNull(CarePrompt.make(older, setOf(thursday), friday, zone))
        assertNull(CarePrompt.make(older.copy(checkins = older.checkins + (thursday to completed)), emptySet(), friday, zone))
        assertNull(CarePrompt.make(older.copy(checkins = older.checkins + ("2026-12-11" to completed)), emptySet(), friday, zone))
        assertNull(CarePrompt.make(older.copy(offDays = setOf("2026-12-11")), emptySet(), friday, zone))
    }

    @Test
    fun `does not ask before first attendance and honors an overtime workday`() {
        assertNull(CarePrompt.make(AttendanceData(), emptySet(), friday, zone))
        assertNull(CarePrompt.make(data.copy(checkins = mapOf("2026-12-11" to entry)), emptySet(), friday, zone))
        val sunday = "2026-12-13"
        val overtime = data.copy(overtimeDays = setOf(sunday))
        assertEquals(sunday, CarePrompt.make(overtime, emptySet(), monday, zone)?.dayKey)
    }

    @Test
    fun `dismissal keeps seven calendar days and stores unique sorted keys`() {
        val value = "2026-12-09,,2026-12-03,2026-12-04,2026-12-09,"
        assertEquals(listOf("2026-12-09", "2026-12-04", "2026-12-09"), CarePrompt.recentDismissedKeys(value, friday, zone))
        assertEquals("2026-12-04,2026-12-09,2026-12-10", CarePrompt.dismiss(thursday, value, friday, zone))
    }
}
