@file:UseContextualSerialization(Instant::class)

package io.github.duong6003.imhere.core

import java.nio.file.Path
import java.time.Instant
import java.time.LocalDateTime
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.time.format.ResolverStyle
import java.util.Locale
import kotlin.io.path.readText
import kotlinx.serialization.KSerializer
import kotlinx.serialization.Serializable
import kotlinx.serialization.UseContextualSerialization
import kotlinx.serialization.descriptors.PrimitiveKind
import kotlinx.serialization.descriptors.PrimitiveSerialDescriptor
import kotlinx.serialization.encoding.Decoder
import kotlinx.serialization.encoding.Encoder
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.decodeFromJsonElement
import kotlinx.serialization.json.int
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.modules.SerializersModule
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.params.ParameterizedTest
import org.junit.jupiter.params.provider.Arguments
import org.junit.jupiter.params.provider.MethodSource

class SharedCasesTest {
    @ParameterizedTest(name = "{0}")
    @MethodSource("sharedCases")
    fun matchesSharedCase(id: String, entry: JsonObject) {
        val calendar = ZoneId.of(entry.getValue("timeZone").jsonPrimitive.content)
        val dateSerializer = LocalFixtureDateSerializer(calendar)
        val json = Json(AttendanceJson.format) {
            serializersModule = SerializersModule { contextual(Instant::class, dateSerializer) }
        }
        val fixture = json.decodeFromJsonElement<Fixture>(entry)

        when (fixture.area) {
            Area.streak -> verifyStreak(id, fixture, calendar, json, dateSerializer)
            Area.today -> verifyToday(fixture, calendar, json)
            Area.reminders -> {
                val expected = json.decodeFromJsonElement<ReminderExpectation>(fixture.expect)
                val actual = if (fixture.days != null) {
                    ReminderPlanner.plan(fixture.data, fixture.now, calendar, fixture.days)
                } else {
                    ReminderPlanner.plan(fixture.data, fixture.now, calendar)
                }
                assertEquals(expected.reminders.map { PlannedReminder(it.id, it.fireDate, it.body, it.usesAlarm) }, actual)
            }
        }
    }

    private fun verifyStreak(
        id: String,
        fixture: Fixture,
        calendar: ZoneId,
        json: Json,
        dateSerializer: KSerializer<Instant>,
    ) {
        val data = fixture.data
        val now = fixture.now
        val reference = fixture.reference ?: now
        check(fixture.expect.isNotEmpty()) { "No streak checks for $id" }
        for ((field, value) in fixture.expect) {
            val actual = when (field) {
                "streak" -> StreakRules.streak(data, now, calendar)
                "bestStreak" -> StreakRules.bestStreak(data, now, calendar)
                "isDue" -> StreakRules.isDue(data, now, calendar)
                "minutesFromStart" -> StreakRules.minutesFromStart(now, data, calendar)
                "averageArrival" -> StreakRules.averageArrival(data, reference, calendar)
                "workedMinutes" -> StreakRules.workedMinutes(data.checkins.getValue(calendar.dayKey(now)))
                "averageWorkedMinutes" -> StreakRules.averageWorkedMinutes(data, reference, calendar)
                "weekWorkedMinutes" -> StreakRules.weekWorkedMinutes(data, reference, now, calendar)
                "monthAttendance" -> StreakRules.monthAttendance(data, reference, now, calendar)
                "dayKey" -> calendar.dayKey(now)
                "dayStart" -> calendar.date(fixture.dayKey ?: calendar.dayKey(now))
                "shortDuration" -> DayText.shortDuration(requireNotNull(fixture.minutes))
                else -> error("Unknown streak check $field in $id")
            }
            val expected = when (field) {
                "isDue" -> json.decodeFromJsonElement<Boolean>(value)
                "averageArrival" -> json.decodeFromJsonElement<Arrival?>(value)
                    ?.let { StreakRules.Arrival(it.hour, it.minute) }
                "monthAttendance" -> json.decodeFromJsonElement<MonthAttendance>(value)
                    .let { StreakRules.MonthAttendance(it.present, it.required) }
                "dayKey", "shortDuration" -> json.decodeFromJsonElement<String>(value)
                "dayStart" -> if (value == JsonNull) null else json.decodeFromJsonElement(dateSerializer, value)
                "workedMinutes", "averageWorkedMinutes" -> json.decodeFromJsonElement<Int?>(value)
                else -> json.decodeFromJsonElement<Int>(value)
            }
            assertEquals(expected, actual, field)
        }
        fixture.expectedFlameState?.let {
            assertEquals(it.state, StreakRules.flameState(data, now, calendar), "flameState")
        }
    }

    private fun verifyToday(fixture: Fixture, calendar: ZoneId, json: Json) {
        val expected = json.decodeFromJsonElement<TodayExpectation>(fixture.expect)
        val state = TodayState.make(fixture.data, fixture.now, calendar)
        assertEquals(expected.kind, state.kind.name, "kind")
        assertEquals(expected.status, state.status, "status")
        assertEquals(expected.bigDisplay, state.bigDisplay, "bigDisplay")
        assertEquals(expected.displayMode, state.displayMode.name, "displayMode")
        assertEquals(expected.action, state.action?.name, "action")
        assertEquals(expected.actionTitle, state.action?.title, "actionTitle")
        assertEquals(expected.canHoldToCheckIn, state.canHoldToCheckIn, "canHoldToCheckIn")
        assertEquals(expected.canHoldToCheckOut, state.canHoldToCheckOut, "canHoldToCheckOut")
        assertEquals(expected.canHoldToCheckIn || expected.canHoldToCheckOut, state.canHold, "canHold")
        assertEquals(expected.canHoldToCheckIn, state.canCheckIn, "canCheckIn")
        assertEquals(expected.isNearWorkEnd, state.isNearWorkEnd, "isNearWorkEnd")
        if (expected.arrival != null) {
            val checkIn = fixture.data.checkins.getValue(calendar.dayKey(fixture.now))
            val minutes = StreakRules.minutesFromStart(requireNotNull(checkIn.arrivalTime), fixture.data, calendar)
            assertEquals(expected.arrival, TodayState.arrival(minutes), "arrival")
        }
    }

    companion object {
        @JvmStatic
        fun sharedCases(): List<Arguments> {
            val path = Path.of(requireNotNull(System.getProperty("sharedCasesFile")))
            val document = Json.parseToJsonElement(path.readText()).jsonObject
            check(document.getValue("version").jsonPrimitive.int == 1)
            val cases = document.getValue("cases").jsonArray.map { it.jsonObject }
            check(cases.isNotEmpty())
            val ids = cases.map { it.getValue("id").jsonPrimitive.content }
            check(ids.toSet().size == cases.size) { "Duplicate shared case IDs" }
            return ids.zip(cases) { id, entry -> Arguments.of(id, entry) }
        }
    }
}

private enum class Area { streak, today, reminders }

private enum class FlameExpectation(val state: StreakFlameState) {
    empty(StreakFlameState.Empty),
    missingOutToday(StreakFlameState.Half(HalfDayStatus.missingOut, isToday = true)),
    missingOutPast(StreakFlameState.Half(HalfDayStatus.missingOut, isToday = false)),
    missingInPast(StreakFlameState.Half(HalfDayStatus.missingIn, isToday = false)),
    full(StreakFlameState.Full),
}

@Serializable
private data class Fixture(
    val area: Area,
    val now: Instant,
    val data: AttendanceData,
    val expect: JsonObject,
    val days: Int? = null,
    val reference: Instant? = null,
    val dayKey: DayKey? = null,
    val minutes: Int? = null,
    val expectedFlameState: FlameExpectation? = null,
)

@Serializable
private data class Arrival(val hour: Int, val minute: Int)

@Serializable
private data class MonthAttendance(val present: Int, val required: Int)

@Serializable
private data class TodayExpectation(
    val kind: String,
    val status: String,
    val bigDisplay: String,
    val displayMode: String,
    val action: String? = null,
    val actionTitle: String? = null,
    val canHoldToCheckIn: Boolean,
    val canHoldToCheckOut: Boolean,
    val isNearWorkEnd: Boolean,
    val arrival: String? = null,
)

@Serializable
private data class ReminderExpectation(val reminders: List<Reminder>) {
    @Serializable
    data class Reminder(val id: String, val fireDate: Instant, val body: String, val usesAlarm: Boolean = false)
}

private class LocalFixtureDateSerializer(private val zone: ZoneId) : KSerializer<Instant> {
    override val descriptor = PrimitiveSerialDescriptor("LocalFixtureDate", PrimitiveKind.STRING)

    override fun deserialize(decoder: Decoder): Instant {
        val text = decoder.decodeString()
        val local = LocalDateTime.parse(text, formatter)
        return local.atZone(zone).withLaterOffsetAtOverlap().toInstant()
    }

    override fun serialize(encoder: Encoder, value: Instant) {
        encoder.encodeString(formatter.format(value.atZone(zone)))
    }

    companion object {
        private val formatter = DateTimeFormatter.ofPattern("uuuu-MM-dd'T'HH:mm", Locale.ROOT)
            .withResolverStyle(ResolverStyle.STRICT)
    }
}
