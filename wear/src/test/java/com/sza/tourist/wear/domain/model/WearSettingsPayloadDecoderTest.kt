package com.sza.tourist.wear.domain.model

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * S2462: proves the three version-skew outcomes on the watch side.
 *
 * Mirrors FastMediaSorter's test of the same name, trimmed to this product's two-key contract
 * (`unitSystem`, `powerSavingTrigger`); the phone module carries the matching proof for its wire
 * class, because the two modules share no source and the contract exists twice.
 *
 * Every fixture is hand-written JSON rather than a serialized [WearSettingsPayload]. That is the point:
 * this build's own payload class cannot express an omitted key or a key of the wrong type, so a fixture
 * built by serializing it could not reproduce the situation the decoder exists to survive.
 */
class WearSettingsPayloadDecoderTest {

    private val decoder = WearSettingsPayloadDecoder()

    @Test
    fun `full payload reports every key present and no divergence`() {
        val result = decoder.decode("""{"unitSystem":"IMPERIAL","powerSavingTrigger":"BELOW_15"}""")

        assertNotNull(result.payload)
        assertEquals("IMPERIAL", result.payload?.unitSystem)
        assertEquals("BELOW_15", result.payload?.powerSavingTrigger)
        assertEquals(WearSettingsPayloadDecoder.CONTRACT_FIELDS, result.presentFields)
        assertTrue(result.divergences.toString(), result.divergences.isEmpty())
    }

    @Test
    fun `the contract names unitSystem and powerSavingTrigger`() {
        assertEquals(setOf("unitSystem", "powerSavingTrigger"), WearSettingsPayloadDecoder.CONTRACT_FIELDS)
    }

    @Test
    fun `omitted key is reported missing and excluded from present fields`() {
        val result = decoder.decode("""{"unitSystem":"METRIC"}""")

        assertTrue(result.presentFields.contains("unitSystem"))
        assertFalse(result.presentFields.contains("powerSavingTrigger"))
        assertNull(result.payload?.powerSavingTrigger)
        assertEquals(
            listOf(WearSettingsDivergence("powerSavingTrigger", WearSettingsFieldIssue.MISSING)),
            result.divergences
        )
    }

    @Test
    fun `explicit json null counts as not sent rather than as a value`() {
        val result = decoder.decode("""{"unitSystem":null,"powerSavingTrigger":null}""")

        assertFalse(result.presentFields.contains("unitSystem"))
        assertFalse(result.presentFields.contains("powerSavingTrigger"))
        assertEquals(
            listOf(
                WearSettingsDivergence("unitSystem", WearSettingsFieldIssue.MISSING),
                WearSettingsDivergence("powerSavingTrigger", WearSettingsFieldIssue.MISSING)
            ),
            result.divergences
        )
    }

    @Test
    fun `wrong typed key costs only itself and the rest of the payload still decodes`() {
        val result = decoder.decode("""{"unitSystem":1,"powerSavingTrigger":"BELOW_10"}""")

        assertNotNull(result.payload)
        assertNull(result.payload?.unitSystem)
        assertEquals("BELOW_10", result.payload?.powerSavingTrigger)
        assertFalse(result.presentFields.contains("unitSystem"))
        assertTrue(result.presentFields.contains("powerSavingTrigger"))
        assertEquals(
            listOf(WearSettingsDivergence("unitSystem", WearSettingsFieldIssue.WRONG_TYPE)),
            result.divergences
        )
    }

    @Test
    fun `key from a newer peer is reported unknown and the rest still decodes`() {
        val result = decoder.decode(
            """{"unitSystem":"METRIC","powerSavingTrigger":"BELOW_20","hapticsEnabled":true}"""
        )

        assertNotNull(result.payload)
        assertEquals(WearSettingsPayloadDecoder.CONTRACT_FIELDS, result.presentFields)
        assertEquals(
            listOf(WearSettingsDivergence("hapticsEnabled", WearSettingsFieldIssue.UNKNOWN_KEY)),
            result.divergences
        )
    }

    @Test
    fun `a setting of the wider FastMediaSorter contract is unknown here and never applied`() {
        val result = decoder.decode(
            """{"unitSystem":"METRIC","powerSavingTrigger":"BELOW_20","audioEnabled":true,"viewMode":"LIST"}"""
        )

        assertEquals(WearSettingsPayloadDecoder.CONTRACT_FIELDS, result.presentFields)
        assertEquals(
            listOf(
                WearSettingsDivergence("audioEnabled", WearSettingsFieldIssue.UNKNOWN_KEY),
                WearSettingsDivergence("viewMode", WearSettingsFieldIssue.UNKNOWN_KEY)
            ),
            result.divergences
        )
    }

    @Test
    fun `text that is not a json object yields nothing to apply`() {
        val result = decoder.decode("not json at all")

        assertNull(result.payload)
        assertTrue(result.presentFields.isEmpty())
        assertEquals(WearSettingsPayloadDecoder.ROOT, result.divergences.single().field)
    }
}
