package com.sza.tourist.wear.data.wear

import com.sza.tourist.wear.domain.model.WearDestinationId
import com.sza.tourist.wear.domain.model.WearEventEnvelope
import com.sza.tourist.wear.domain.model.WearEventEnvelopeCodec
import com.sza.tourist.wear.domain.model.WearFaceSlotOption
import com.sza.tourist.wear.domain.model.WearFaceSlots
import com.sza.tourist.wear.domain.model.WearFaceSystemItem
import com.sza.tourist.wear.domain.model.WearHikingReading
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class WearFaceSlotsCodecTest {

    private val envelopeCodec = WearEventEnvelopeCodec()

    private fun packet(json: String, sentAt: Long = 42L): ByteArray = envelopeCodec.encode(
        WearEventEnvelope(
            eventType = WearDataLayerPaths.EVENT_FACE_SLOTS,
            sentAt = sentAt,
            data = json.toByteArray(Charsets.UTF_8)
        )
    )

    @Test
    fun `a full payload decodes slot by slot`() {
        val json = """
            {"slot1":"dest:STOPWATCH","slot2":"sys:BATTERY","slot3":"none",
             "slot4":"dest:SOS","slot5":"dest:TOURIST","slot6":"sys:SCREEN_OFF","sentAt":1234}
        """.trimIndent()

        val slots = WearFaceSlotsCodec.decodeEnvelope(packet(json))

        assertEquals(
            WearFaceSlots(
                listOf(
                    WearFaceSlotOption.Destination(WearDestinationId.STOPWATCH),
                    WearFaceSlotOption.System(WearFaceSystemItem.BATTERY),
                    WearFaceSlotOption.None,
                    WearFaceSlotOption.Destination(WearDestinationId.SOS),
                    WearFaceSlotOption.Destination(WearDestinationId.TOURIST),
                    WearFaceSlotOption.System(WearFaceSystemItem.SCREEN_OFF)
                ),
                sentAt = 1234L
            ),
            slots
        )
    }

    @Test
    fun `the stored form round-trips`() {
        val slots = WearFaceSlots(
            listOf(
                WearFaceSlotOption.System(WearFaceSystemItem.TIMER),
                WearFaceSlotOption.Destination(WearDestinationId.SOS),
                WearFaceSlotOption.Destination(WearDestinationId.HOME),
                WearFaceSlotOption.System(WearFaceSystemItem.NEXT_ALARM),
                WearFaceSlotOption.Destination(WearDestinationId.WATER_FLASHLIGHT),
                WearFaceSlotOption.System(WearFaceSystemItem.SCREEN_OFF)
            ),
            sentAt = 77L
        )

        assertEquals(slots, WearFaceSlotsCodec.decode(WearFaceSlotsCodec.encode(slots)))
    }

    @Test
    fun `an unknown id falls back to that slot's own default`() {
        val json = """
            {"slot1":"dest:NOT_A_SCREEN","slot2":"sys:WEATHER","slot3":"data:FAVOURITES_COUNT","slot4":"bogus","slot5":"bad","slot6":"?"}
        """.trimIndent()

        val slots = requireNotNull(WearFaceSlotsCodec.decodeEnvelope(packet(json)))

        assertEquals(WearFaceSlots.DEFAULT_OPTIONS, slots.options)
    }

    @Test
    fun `a missing slot takes its default and a missing sentAt takes the envelope's`() {
        val json = """{"slot2":"dest:STOPWATCH","slot4":42}"""

        val slots = requireNotNull(WearFaceSlotsCodec.decodeEnvelope(packet(json, sentAt = 99L)))

        assertEquals(WearFaceSlots.DEFAULT_OPTIONS[0], slots.optionFor(1))
        assertEquals(WearFaceSlotOption.Destination(WearDestinationId.STOPWATCH), slots.optionFor(2))
        assertEquals(WearFaceSlots.DEFAULT_OPTIONS[2], slots.optionFor(3))
        assertEquals(WearFaceSlotOption.None, slots.optionFor(4))
        assertEquals(WearFaceSlotOption.None, slots.optionFor(5))
        assertEquals(WearFaceSlotOption.System(WearFaceSystemItem.SCREEN_OFF), slots.optionFor(6))
        assertEquals(99L, slots.sentAt)
    }

    @Test
    fun `the defaults are the owner-assumed kit table`() {
        // TOURST-0133: battery, date and next alarm, two empty zones, screen off at the top right - and the
        // phone's WearFaceSlot defaults repeat it, which WearFaceSlotsWireParityTest holds equal.
        assertEquals(
            listOf(
                "sys:BATTERY",
                "sys:DATE",
                "sys:NEXT_ALARM",
                "none",
                "none",
                "sys:SCREEN_OFF"
            ),
            WearFaceSlots.DEFAULT_OPTIONS.map { it.wireId }
        )
    }

    @Test
    fun `hiking choices round-trip and unknown ones fall back to default`() {
        val slots = WearFaceSlots(
            listOf(
                WearFaceSlotOption.Hiking(WearHikingReading.SUN),
                WearFaceSlotOption.Hiking(WearHikingReading.PRESSURE),
                WearFaceSlotOption.Hiking(WearHikingReading.ALTITUDE),
                WearFaceSlotOption.Hiking(WearHikingReading.TRIP_DISTANCE),
                WearFaceSlotOption.None,
                WearFaceSlotOption.System(WearFaceSystemItem.SCREEN_OFF),
            ),
            sentAt = 88L,
        )
        assertEquals(slots, WearFaceSlotsCodec.decode(WearFaceSlotsCodec.encode(slots)))

        val unknown = """{"slot1":"hike:UNKNOWN","slot2":"hike:PRESSURE"}"""
        val decoded = requireNotNull(WearFaceSlotsCodec.decodeEnvelope(packet(unknown)))
        assertEquals(WearFaceSlots.DEFAULT_OPTIONS[0], decoded.optionFor(1))
        assertEquals(WearFaceSlotOption.Hiking(WearHikingReading.PRESSURE), decoded.optionFor(2))
    }

    @Test
    fun `a packet that is not a JSON object is refused`() {
        assertNull(WearFaceSlotsCodec.decodeEnvelope("not json".toByteArray(Charsets.UTF_8)))
        assertNull(WearFaceSlotsCodec.decode("[1,2,3]"))
    }
}
