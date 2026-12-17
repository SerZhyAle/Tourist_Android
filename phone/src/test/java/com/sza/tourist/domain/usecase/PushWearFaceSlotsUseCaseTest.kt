package com.sza.tourist.domain.usecase

import com.google.gson.Gson
import com.google.gson.JsonParser
import com.sza.tourist.domain.model.WearEventEnvelope
import com.sza.tourist.domain.model.WearFaceSlot
import com.sza.tourist.domain.model.WearFaceSlotAssignment
import com.sza.tourist.domain.model.WearFaceSlotOption
import com.sza.tourist.domain.repository.WearFaceSlotsRepository
import com.sza.tourist.domain.repository.WearableDataLayerRepository
import com.sza.tourist.service.WearDataLayerPaths
import io.mockk.Runs
import io.mockk.coEvery
import io.mockk.just
import io.mockk.mockk
import io.mockk.every
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Before
import org.junit.Test

/**
 * S3558 / TOURST-0133: the face-slots payload keys, the path, the event name and the option ids are a wire
 * contract with the watch module, which shares no code with the phone - these tests pin them.
 */
@OptIn(ExperimentalCoroutinesApi::class)
class PushWearFaceSlotsUseCaseTest {

    private val wearRepository = mockk<WearableDataLayerRepository>()
    private val slotsRepository = mockk<WearFaceSlotsRepository>()
    private val gson = Gson()

    private val paths = mutableListOf<String>()
    private val envelopes = mutableListOf<WearEventEnvelope>()

    private val assignment = WearFaceSlotAssignment(
        mapOf(
            WearFaceSlot.OUTER_LEFT to WearFaceSlotOption.DEST_STOPWATCH,
            WearFaceSlot.INNER_LEFT to WearFaceSlotOption.SYS_BATTERY,
            WearFaceSlot.INNER_RIGHT to WearFaceSlotOption.DEST_HOME,
            WearFaceSlot.OUTER_RIGHT to WearFaceSlotOption.NONE,
            WearFaceSlot.TOP_LEFT to WearFaceSlotOption.DEST_TOURIST,
            WearFaceSlot.TOP_RIGHT to WearFaceSlotOption.SYS_SCREEN_OFF,
        )
    )

    @Before
    fun setUp() {
        coEvery { wearRepository.putEnvelopeDataItem(capture(paths), capture(envelopes)) } just Runs
    }

    private fun useCase() = PushWearFaceSlotsUseCase(wearRepository, gson, slotsRepository)

    @Test
    fun `an assignment puts one data item at the face slots path carrying the six ids`() = runTest {
        every { slotsRepository.observe() } returns flowOf(assignment)

        val job = useCase().observeAndPush(this)
        advanceUntilIdle()
        job.cancel()

        assertEquals(listOf("/tourist/wear/face_slots"), paths)
        assertEquals(WearDataLayerPaths.FACE_SLOTS, paths.single())
        assertEquals("FACE_SLOTS", envelopes.single().eventType)
        val json = JsonParser.parseString(String(envelopes.single().data, Charsets.UTF_8)).asJsonObject
        assertEquals(WIRE_KEYS, json.keySet())
        assertEquals("dest:STOPWATCH", json["slot1"].asString)
        assertEquals("sys:BATTERY", json["slot2"].asString)
        assertEquals("dest:HOME", json["slot3"].asString)
        assertEquals("none", json["slot4"].asString)
        assertEquals("dest:TOURIST", json["slot5"].asString)
        assertEquals("sys:SCREEN_OFF", json["slot6"].asString)
    }

    @Test
    fun `an unchanged choice publishes once`() = runTest {
        every { slotsRepository.observe() } returns flow {
            emit(assignment)
            delay(SETTLE_MS)
            emit(assignment.copy())
        }

        val job = useCase().observeAndPush(this)
        advanceUntilIdle()
        job.cancel()

        assertEquals(1, envelopes.size)
    }

    @Test
    fun `a choice made while no watch is reachable is still put`() = runTest {
        // The use case never asks for a connected node: the Data Layer holds the item until the watch is back.
        every { slotsRepository.observe() } returns flowOf(assignment)

        val job = useCase().observeAndPush(this)
        advanceUntilIdle()
        job.cancel()

        assertEquals(1, envelopes.size)
    }

    @Test
    fun `the defaults and the option ids match the watch contract`() {
        assertEquals(
            listOf(
                "sys:BATTERY",
                "sys:DATE",
                "sys:NEXT_ALARM",
                "none",
                "none",
                "sys:SCREEN_OFF",
            ),
            WearFaceSlot.entries.map { WearFaceSlotAssignment.DEFAULT.optionFor(it).wireId },
        )
        assertEquals(CONTRACT_IDS, WearFaceSlotOption.entries.map { it.wireId }.toSet())
    }

    private companion object {
        // Mirrored by the watch module; renaming one here without the watch breaks the face silently.
        val WIRE_KEYS = setOf("slot1", "slot2", "slot3", "slot4", "slot5", "slot6", "sentAt")

        val CONTRACT_IDS = setOf(
            "dest:TOURIST", "dest:WATER_FLASHLIGHT", "dest:SOS", "dest:STOPWATCH", "dest:HOME",
            "hike:SUN", "hike:PRESSURE", "hike:ALTITUDE", "hike:TRIP_DISTANCE",
            "sys:BATTERY", "sys:DATE", "sys:NEXT_ALARM", "sys:ALARMS", "sys:TIMER", "sys:SCREEN_OFF", "none",
        )

        // Past the publisher's debounce, so the second emission is judged by dedup and not swallowed.
        const val SETTLE_MS = 5_000L
    }
}
