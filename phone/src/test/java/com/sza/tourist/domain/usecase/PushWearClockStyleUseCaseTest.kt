package com.sza.tourist.domain.usecase

import com.google.gson.Gson
import com.google.gson.JsonParser
import com.sza.tourist.domain.model.WearClockPalette
import com.sza.tourist.domain.model.WearClockStyleChoice
import com.sza.tourist.domain.model.WearClockTypeface
import com.sza.tourist.domain.model.WearEventEnvelope
import com.sza.tourist.domain.repository.WearClockStyleRepository
import com.sza.tourist.domain.repository.WearableDataLayerRepository
import com.sza.tourist.service.WearDataLayerPaths
import io.mockk.Runs
import io.mockk.coEvery
import io.mockk.every
import io.mockk.just
import io.mockk.mockk
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Before
import org.junit.Test

/**
 * S3557 / TOURST-0133: the clock-style payload keys are a wire contract with the watch module, which shares
 * no code with the phone - these tests pin the keys, the path and the dedup.
 */
@OptIn(ExperimentalCoroutinesApi::class)
class PushWearClockStyleUseCaseTest {

    private val wearRepository = mockk<WearableDataLayerRepository>()
    private val styleRepository = mockk<WearClockStyleRepository>()
    private val gson = Gson()

    private val paths = mutableListOf<String>()
    private val envelopes = mutableListOf<WearEventEnvelope>()

    private val choice = WearClockStyleChoice(
        typeface = WearClockTypeface.RUBIKMONO,
        secondsVisible = true,
        palette = WearClockPalette.PINK,
    )

    @Before
    fun setUp() {
        coEvery { wearRepository.putEnvelopeDataItem(capture(paths), capture(envelopes)) } just Runs
    }

    private fun useCase() = PushWearClockStyleUseCase(wearRepository, gson, styleRepository)

    @Test
    fun `a choice puts one data item at the clock style path carrying the three picked keys`() = runTest {
        every { styleRepository.observe() } returns flowOf(choice)

        val job = useCase().observeAndPush(this)
        advanceUntilIdle()
        job.cancel()

        assertEquals(listOf("/tourist/wear/clock_style"), paths)
        assertEquals(WearDataLayerPaths.CLOCK_STYLE, paths.single())
        assertEquals("CLOCK_STYLE", envelopes.single().eventType)
        val json = JsonParser.parseString(String(envelopes.single().data, Charsets.UTF_8)).asJsonObject
        assertEquals(WIRE_KEYS, json.keySet())
        assertEquals(true, json["secondsVisible"].asBoolean)
        assertEquals("rubikmono", json["dialTypeface"].asString)
        assertEquals("PINK", json["animationPalette"].asString)
    }

    @Test
    fun `the keys of the phone launcher this product does not have stay absent`() = runTest {
        every { styleRepository.observe() } returns flowOf(choice)

        val job = useCase().observeAndPush(this)
        advanceUntilIdle()
        job.cancel()

        val json = JsonParser.parseString(String(envelopes.single().data, Charsets.UTF_8)).asJsonObject
        listOf("dialColor", "wallpaperIntensity", "wallpaperAnimationSpeed", "wallpaperParticleDensity", "launcherBackdrop")
            .forEach { key -> assertFalse("$key must not be sent", json.has(key)) }
    }

    @Test
    fun `an unchanged choice publishes once`() = runTest {
        every { styleRepository.observe() } returns flow {
            emit(choice)
            delay(SETTLE_MS)
            emit(choice.copy())
        }

        val job = useCase().observeAndPush(this)
        advanceUntilIdle()
        job.cancel()

        assertEquals(1, envelopes.size)
    }

    @Test
    fun `a quick run of picks costs one data item holding the last one`() = runTest {
        every { styleRepository.observe() } returns flow {
            emit(WearClockStyleChoice.DEFAULT)
            delay(SHORTER_THAN_DEBOUNCE_MS)
            emit(WearClockStyleChoice.DEFAULT.copy(typeface = WearClockTypeface.BEBAS))
            delay(SHORTER_THAN_DEBOUNCE_MS)
            emit(choice)
        }

        val job = useCase().observeAndPush(this)
        advanceUntilIdle()
        job.cancel()

        assertEquals(1, envelopes.size)
        val json = JsonParser.parseString(String(envelopes.single().data, Charsets.UTF_8)).asJsonObject
        assertEquals("rubikmono", json["dialTypeface"].asString)
    }

    private companion object {
        // Mirrored by the watch module's WearClockStyleCodec; renaming one here without the watch breaks the face.
        val WIRE_KEYS = setOf("secondsVisible", "dialTypeface", "animationPalette", "sentAt")

        // Past the publisher's debounce, so the second emission is judged by dedup and not swallowed.
        const val SETTLE_MS = 5_000L

        // Inside the publisher's 300 ms debounce window.
        const val SHORTER_THAN_DEBOUNCE_MS = 100L
    }
}
