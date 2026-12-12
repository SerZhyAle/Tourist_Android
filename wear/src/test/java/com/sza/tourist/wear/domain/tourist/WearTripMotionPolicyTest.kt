package com.sza.tourist.wear.domain.tourist

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/** The watch half of the shared speed rule; the phone's twin cases live in `SensorModelsTest`. */
class WearTripMotionPolicyTest {

    @Test
    fun `a speed inside its own error is standing still`() {
        // Measured on a watch lying on its charger: 0.67 m/s with an error of 1.27 m/s.
        assertEquals(0f, credible(2.4f, 4.6f, lastStepAtMillis = null)!!, 0f)
        assertEquals(0f, credible(2.4f, 4.6f, lastStepAtMillis = 0L)!!, 0f)
    }

    @Test
    fun `without a step the speed has to be twice its error`() {
        assertEquals(0f, credible(5f, 4.6f, lastStepAtMillis = 0L)!!, 0f)
        assertEquals(5f, credible(5f, 4.6f, lastStepAtMillis = null)!!, 0f)
        assertEquals(18f, credible(18f, 4.6f, lastStepAtMillis = 0L)!!, 0f)
    }

    @Test
    fun `a recent step keeps a slow walk under a poor sky`() {
        assertEquals(3f, credible(3f, 4.6f, lastStepAtMillis = NOW - 5_000L)!!, 0f)
        assertEquals(0f, credible(3f, 4.6f, lastStepAtMillis = NOW - 16_000L)!!, 0f)
    }

    @Test
    fun `a speed with no reported error passes as it is`() {
        assertEquals(3f, credible(3f, null, lastStepAtMillis = 0L)!!, 0f)
        assertNull(credible(null, 1f, lastStepAtMillis = 0L))
    }

    private fun credible(speedKmh: Float?, speedErrorKmh: Float?, lastStepAtMillis: Long?): Float? =
        WearTripMotionPolicy.credibleSpeedKmh(speedKmh, speedErrorKmh, lastStepAtMillis, NOW)

    private companion object {
        const val NOW = 1_000_000L
    }
}
