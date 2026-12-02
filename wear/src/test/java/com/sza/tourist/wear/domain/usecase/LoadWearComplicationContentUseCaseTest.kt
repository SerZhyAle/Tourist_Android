package com.sza.tourist.wear.domain.usecase

import com.sza.tourist.wear.domain.capability.WearRestrictedCapabilities
import com.sza.tourist.wear.domain.model.WearComplicationContent
import com.sza.tourist.wear.domain.model.WearComplicationKind
import com.sza.tourist.wear.domain.model.WearLaunchTarget
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Test

class LoadWearComplicationContentUseCaseTest {

    @Test
    fun `every kit program resolves to its launch target when available`() = runTest {
        val useCase = LoadWearComplicationContentUseCase(AllOfferedCapabilities())

        WearComplicationKind.entries.forEach { kind ->
            assertEquals(
                WearComplicationContent.ProgramLaunch(
                    kind = kind,
                    launchTarget = WearLaunchTarget.Destination(kind.destinationId)
                ),
                useCase(kind)
            )
        }
    }

    @Test
    fun `withheld programs resolve to Empty`() = runTest {
        val useCase = LoadWearComplicationContentUseCase(OnlyStopwatchCapabilities())

        assertEquals(WearComplicationContent.Empty, useCase(WearComplicationKind.TOURIST))
        assertEquals(WearComplicationContent.Empty, useCase(WearComplicationKind.WATER_FLASHLIGHT))
        assertEquals(WearComplicationContent.Empty, useCase(WearComplicationKind.SOS))
        assertEquals(
            WearComplicationContent.ProgramLaunch(
                kind = WearComplicationKind.STOPWATCH,
                launchTarget = WearLaunchTarget.Destination(WearComplicationKind.STOPWATCH.destinationId)
            ),
            useCase(WearComplicationKind.STOPWATCH)
        )
    }

    private class AllOfferedCapabilities : WearRestrictedCapabilities {
        override val locksSystemShade: Boolean = false
        override val offersHealthFeatures: Boolean = true
        override val offersBodySensorReadings: Boolean = false
        override val offersScreenTakeoverPrograms: Boolean = true
    }

    private class OnlyStopwatchCapabilities : WearRestrictedCapabilities {
        override val locksSystemShade: Boolean = false
        override val offersHealthFeatures: Boolean = false
        override val offersBodySensorReadings: Boolean = false
        override val offersScreenTakeoverPrograms: Boolean = false
    }
}
