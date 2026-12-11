package io.github.duong6003.imhere.core

import java.time.Instant
import kotlinx.serialization.SerializationException
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.double
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertNull
import org.junit.jupiter.api.Assertions.assertThrows
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

class AttendanceJsonTest {
    @Test
    fun roundTripsSwiftAttendanceJson() {
        val swiftJson = """
            {
              "checkins" : {
                "2000-12-31" : {
                  "photoFile" : "old.jpg",
                  "time" : -0.25
                },
                "2026-12-12" : {
                  "checkOut" : {
                    "time" : 818766000.5
                  },
                  "photoFile" : "2026-12-12.jpg",
                  "time" : 818733600.125,
                  "videoFile" : "2026-12-12.mp4"
                }
              },
              "alarmRemindersOn" : true,
              "checkoutRemindersOn" : false,
              "compactPhotos" : false,
              "offDays" : [],
              "overtimeDays" : [],
              "photoRetentionDays" : 30,
              "reminderRepeats" : 2,
              "reminderRepeatMinutes" : 15,
              "remindersOn" : true,
              "workDays" : [3, 2, 4, 5, 6],
              "workEndHour" : 18,
              "workEndMinute" : 0,
              "workStartHour" : 9,
              "workStartMinute" : 0
            }
        """.trimIndent()
        val expected = AttendanceData(
            checkins = mapOf(
                "2000-12-31" to CheckIn(Instant.parse("2000-12-31T23:59:59.750Z"), "old.jpg"),
                "2026-12-12" to CheckIn(
                    time = Instant.parse("2026-12-12T02:00:00.125Z"),
                    photoFile = "2026-12-12.jpg",
                    videoFile = "2026-12-12.mp4",
                    checkOut = CheckOut(Instant.parse("2026-12-12T11:00:00.500Z")),
                ),
            ),
            photoRetentionDays = 30,
            reminderRepeats = 2,
            reminderRepeatMinutes = 15,
            alarmRemindersOn = true,
        )

        val decoded = AttendanceJson.decode(swiftJson)
        assertEquals(expected, decoded)
        val encoded = AttendanceJson.encode(decoded)
        assertEquals(expected, AttendanceJson.decode(encoded))

        val original = Json.parseToJsonElement(swiftJson).jsonObject
        val result = Json.parseToJsonElement(encoded).jsonObject
        assertEquals(original.keys, result.keys)
        assertEquals(original.getValue("workDays").jsonArray.toSet(), result.getValue("workDays").jsonArray.toSet())
        assertEquals(original - setOf("checkins", "workDays"), result - setOf("checkins", "workDays"))

        val checkins = result.getValue("checkins").jsonObject
        val old = checkins.getValue("2000-12-31").jsonObject
        val current = checkins.getValue("2026-12-12").jsonObject
        val checkout = current.getValue("checkOut").jsonObject
        assertEquals(setOf("time", "photoFile"), old.keys)
        assertEquals(setOf("time", "photoFile", "videoFile", "checkOut"), current.keys)
        assertEquals(setOf("time"), checkout.keys)
        for ((entry, seconds) in listOf(old to -0.25, current to 818733600.125, checkout to 818766000.5)) {
            val timestamp = entry.getValue("time").jsonPrimitive
            assertFalse(timestamp.isString)
            assertEquals(seconds, timestamp.double)
        }
    }

    @Test
    fun missingAndNullFieldsUseSwiftDefaults() {
        val defaults = AttendanceData(reminderRepeats = 1, reminderRepeatMinutes = 10, alarmRemindersOn = false)
        assertEquals(defaults, AttendanceJson.decode("{}"))
        val nullFields = """
            {
              "checkins": null, "workDays": null, "offDays": null, "overtimeDays": null,
              "workStartHour": null, "workStartMinute": null, "remindersOn": null,
              "workEndHour": null, "workEndMinute": null, "checkoutRemindersOn": null,
              "reminderRepeats": null, "reminderRepeatMinutes": null, "alarmRemindersOn": null,
              "photoRetentionDays": null, "compactPhotos": null, "unknown": true
            }
        """.trimIndent()
        assertEquals(defaults, AttendanceJson.decode(nullFields))
        val optionalMedia = """
            {"checkins":{"2001-01-01":{
              "time":0, "photoFile":"in.jpg", "videoFile":null,
              "checkOut":{"time":0, "photoFile":null, "videoFile":null}
            }}}
        """.trimIndent()
        val time = Instant.parse("2001-01-01T00:00:00Z")
        val decoded = AttendanceJson.decode(optionalMedia)
        assertEquals(CheckIn(time, "in.jpg", checkOut = CheckOut(time)), decoded.checkins["2001-01-01"])
        val encoded = Json.parseToJsonElement(AttendanceJson.encode(decoded)).jsonObject
        assertFalse("photoRetentionDays" in encoded)
    }

    @Test
    fun checkoutOnlyRecordWithoutArrivalFieldsRoundTrips() {
        val decoded = AttendanceJson.decode("""{"checkins":{"2001-01-01":{"checkOut":{"time":0,"photoFile":"out.jpg"}}}}""")
        val entry = decoded.checkins.getValue("2001-01-01")
        assertNull(entry.arrivalTime)
        assertEquals(HalfDayStatus.missingIn, entry.halfDayStatus)
        assertNull(StreakRules.workedMinutes(entry))
        assertEquals(decoded, AttendanceJson.decode(AttendanceJson.encode(decoded)))
    }

    @Test
    fun requiredCheckInFieldsMustBePresentWithNumericDates() {
        for (checkIn in listOf("""{"time":0}""", """{"photoFile":"in.jpg"}""", """{"time":"0","photoFile":"in.jpg"}""")) {
            assertThrows(SerializationException::class.java) {
                AttendanceJson.decode("""{"checkins":{"2001-01-01":$checkIn}}""")
            }
        }
    }
    @Test
    fun `rear badge requires at least one camera milestone and all media to be rear`() {
        val time = Instant.parse("2026-12-09T02:00:00Z")
        val rear = CheckIn(time, "in.jpg", cameraMode = CameraCaptureMode.back, primaryCamera = CameraFacing.back)
        assertTrue(rear.copy(checkOut = CheckOut(time)).isBackCameraOnly)
        assertFalse(rear.copy(checkOut = CheckOut(time, "legacy.jpg")).isBackCameraOnly)
        assertFalse(rear.copy(checkOut = CheckOut(time, "out.jpg", cameraMode = CameraCaptureMode.dual,
            primaryCamera = CameraFacing.back, secondaryPhotoFile = "out-pip.jpg")).isBackCameraOnly)
        assertFalse(CheckIn(time, "", checkOut = CheckOut(time)).isBackCameraOnly)
    }
}
