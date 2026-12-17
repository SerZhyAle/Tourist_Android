package com.sza.tourist.service

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

/**
 * TOURST-0133: the watch face choices exist twice, in `:phone` (what the Settings picker publishes) and in
 * `:wear` (what the watch reads), because the two modules share no Kotlin source set. The wire carries names,
 * not indices, so a name one side adds or renames reads as unknown on the other and the slot silently takes its
 * own default. This test reads both source files and holds the two tables equal at build time: the option ids,
 * the six defaults in wire order, and the clock typefaces and palettes - whose ordinals the watch face packs.
 */
class WearFaceWireParityTest {

    private val root = locateRepoRoot()

    private val phoneOption = File(root, "phone/src/main/java/com/sza/tourist/domain/model/WearFaceSlotOption.kt").readText()
    private val phoneStyle = File(root, "phone/src/main/java/com/sza/tourist/domain/model/WearClockStyleChoice.kt").readText()
    private val wearSlots = File(root, "wear/src/main/java/com/sza/tourist/wear/domain/model/WearFaceSlots.kt").readText()
    private val wearStyle = File(root, "wear/src/main/java/com/sza/tourist/wear/domain/model/WearClockStyle.kt").readText()
    private val wearDestinations = File(root, "wear/src/main/java/com/sza/tourist/wear/domain/model/WearDestinationId.kt").readText()
    private val wearHikingReadings = File(root, "wear/src/main/java/com/sza/tourist/wear/domain/model/WearHikingReading.kt").readText()

    /** The phone's option constants with their wire ids, in declaration order. */
    private fun phoneOptions(): Map<String, String> =
        Regex("""\n\s{4}([A-Z_]+)\("([a-z]+(?::[A-Z_]+)?)",""")
            .findAll(phoneOption.substringBefore("companion object"))
            .associate { it.groupValues[1] to it.groupValues[2] }

    @Test
    fun `every option id the phone sends names something the watch knows`() {
        val destinations = enumNames(wearDestinations, "enum class WearDestinationId")
        val systemItems = enumNames(wearSlots, "enum class WearFaceSystemItem")
        val hikingReadings = enumNames(wearHikingReadings, "enum class WearHikingReading")
        val options = phoneOptions()
        assertTrue("no option parsed from the phone table", options.isNotEmpty())

        options.values.forEach { wireId ->
            when {
                wireId == "none" -> Unit
                wireId.startsWith("dest:") ->
                    assertTrue("$wireId is not a WearDestinationId", wireId.removePrefix("dest:") in destinations)
                wireId.startsWith("sys:") ->
                    assertTrue("$wireId is not a WearFaceSystemItem", wireId.removePrefix("sys:") in systemItems)
                wireId.startsWith("hike:") ->
                    assertTrue("$wireId is not a WearHikingReading", wireId.removePrefix("hike:") in hikingReadings)
                else -> error("$wireId is outside the four families of the wire")
            }
        }
    }

    @Test
    fun `the six defaults are the same in wire order on both sides`() {
        val options = phoneOptions()
        val phoneDefaults = Regex("""\n\s{4}(OUTER_LEFT|INNER_LEFT|INNER_RIGHT|OUTER_RIGHT|TOP_LEFT|TOP_RIGHT)\(WearFaceSlotOption\.([A-Z_]+)\)""")
            .findAll(phoneOption.substringAfter("enum class WearFaceSlot("))
            .map { options.getValue(it.groupValues[2]) }
            .toList()

        val defaultsBlock = wearSlots.substringAfter("val DEFAULT_OPTIONS").substringBefore("val DEFAULT =")
        val wearDefaults = Regex("""WearFaceSlotOption\.(Destination|System|None)(?:\(\w+\.([A-Z_]+)\))?""")
            .findAll(defaultsBlock)
            .map { match ->
                when (match.groupValues[1]) {
                    "Destination" -> "dest:" + match.groupValues[2]
                    "System" -> "sys:" + match.groupValues[2]
                    else -> "none"
                }
            }
            .toList()

        assertEquals(6, phoneDefaults.size)
        assertEquals(phoneDefaults, wearDefaults)
    }

    @Test
    fun `the clock typefaces match name for name in the order the face packs`() {
        val phone = Regex("""\n\s{4}([A-Z]+)\("([a-z]+)"\)""")
            .findAll(phoneStyle.substringAfter("enum class WearClockTypeface").substringBefore("companion object"))
            .map { it.groupValues[2] }.toList()
        val wear = Regex("""\n\s{4}([A-Z]+)\("([a-z]+)"\)""")
            .findAll(wearStyle.substringAfter("enum class WearClockTypeface").substringBefore("companion object"))
            .map { it.groupValues[2] }.toList()

        assertEquals(20, wear.size)
        assertEquals(wear, phone)
    }

    @Test
    fun `the wave palettes match name for name in the order the face packs`() {
        val phone = enumNames(phoneStyle, "enum class WearClockPalette")
        val wear = enumNames(wearStyle, "enum class WearAnimationPalette")

        assertEquals(listOf("DYNAMIC", "GREEN", "PINK", "BLUE"), wear)
        assertEquals(wear, phone)
    }

    /** The constant names of the enum that starts at [header], in declaration order. */
    private fun enumNames(text: String, header: String): List<String> {
        val body = text.substringAfter(header).substringAfter("{").substringBefore("companion object").substringBefore("\n}")
        return Regex("""(?m)^\s{4}(?:/\*\*.*?\*/\s*)?([A-Z][A-Z_]*)\b""", RegexOption.DOT_MATCHES_ALL)
            .findAll(body)
            .map { it.groupValues[1] }
            .toList()
    }

    private fun locateRepoRoot(): File {
        var dir: File? = File(System.getProperty("user.dir") ?: ".")
        while (dir != null) {
            if (File(dir, "settings.gradle.kts").isFile) return dir
            dir = dir.parentFile
        }
        error("Could not locate repository root from ${System.getProperty("user.dir")}")
    }
}
