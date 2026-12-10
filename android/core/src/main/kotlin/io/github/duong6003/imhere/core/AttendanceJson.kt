package io.github.duong6003.imhere.core

import java.time.DateTimeException
import java.time.Instant
import kotlin.math.roundToLong
import kotlinx.serialization.KSerializer
import kotlinx.serialization.SerializationException
import kotlinx.serialization.descriptors.PrimitiveKind
import kotlinx.serialization.descriptors.PrimitiveSerialDescriptor
import kotlinx.serialization.encoding.Decoder
import kotlinx.serialization.encoding.Encoder
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonDecoder
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.doubleOrNull
import kotlinx.serialization.modules.SerializersModule

/** The JSON format used by the iOS attendance.json file. */
object AttendanceJson {
    internal val format = Json {
        ignoreUnknownKeys = true
        coerceInputValues = true
        encodeDefaults = true
        explicitNulls = false
        serializersModule = SerializersModule {
            contextual(Instant::class, SwiftDateSerializer)
        }
    }

    fun decode(json: String): AttendanceData = format.decodeFromString(json)

    fun encode(data: AttendanceData): String = format.encodeToString(data)
}

private object SwiftDateSerializer : KSerializer<Instant> {
    private const val referenceEpochSecond = 978_307_200L
    private const val nanosPerSecond = 1_000_000_000

    override val descriptor = PrimitiveSerialDescriptor("SwiftDate", PrimitiveKind.DOUBLE)

    override fun deserialize(decoder: Decoder): Instant {
        val element = (decoder as JsonDecoder).decodeJsonElement()
        val seconds = (element as? JsonPrimitive)?.takeUnless { it.isString }?.doubleOrNull
        if (seconds == null || !seconds.isFinite()) {
            throw SerializationException("Expected numeric seconds since 2001-01-01T00:00:00Z")
        }

        val wholeSeconds = seconds.toLong()
        val nanos = ((seconds - wholeSeconds) * nanosPerSecond).roundToLong()
        try {
            return Instant.ofEpochSecond(Math.addExact(referenceEpochSecond, wholeSeconds), nanos)
        } catch (error: DateTimeException) {
            throw SerializationException("Date is outside the range of Instant", error)
        } catch (error: ArithmeticException) {
            throw SerializationException("Date is outside the range of Instant", error)
        }
    }

    override fun serialize(encoder: Encoder, value: Instant) {
        val seconds = value.epochSecond - referenceEpochSecond
        val fraction = value.nano.toDouble() / nanosPerSecond
        val timestamp = if (seconds < 0 && value.nano != 0) {
            (seconds + 1) - (nanosPerSecond - value.nano).toDouble() / nanosPerSecond
        } else {
            seconds + fraction
        }
        encoder.encodeDouble(timestamp)
    }
}
