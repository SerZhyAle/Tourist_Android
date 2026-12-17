package com.sza.tourist.domain.model

/**
 * S3558: the families a watch face button can be pointed at, in the order the settings picker lists them.
 *
 * Trimmed to the kit (TOURST-0133): FastMediaSorter's watch sections and app-data families belong to a media
 * library this product does not have.
 */
enum class WearFaceSlotOptionGroup {
    WATCH_PROGRAMS,
    HIKING_READINGS,
    SYSTEM,
    NONE,
}

/**
 * S3558: everything one watch face button can open or show.
 *
 * [wireId] is the value the watch receives and persists, so it is a contract with the watch module and
 * never changes once shipped - renaming a constant here is free, renaming its [wireId] strands every
 * watch that already stored the old one. A `dest:` id names a watch destination by its
 * `WearDestinationId` constant, so the watch resolves it without a second table.
 */
enum class WearFaceSlotOption(val wireId: String, val group: WearFaceSlotOptionGroup) {
    DEST_TOURIST("dest:TOURIST", WearFaceSlotOptionGroup.WATCH_PROGRAMS),
    DEST_WATER_FLASHLIGHT("dest:WATER_FLASHLIGHT", WearFaceSlotOptionGroup.WATCH_PROGRAMS),
    DEST_SOS("dest:SOS", WearFaceSlotOptionGroup.WATCH_PROGRAMS),
    DEST_STOPWATCH("dest:STOPWATCH", WearFaceSlotOptionGroup.WATCH_PROGRAMS),
    DEST_HOME("dest:HOME", WearFaceSlotOptionGroup.WATCH_PROGRAMS),
    HIKE_SUN("hike:SUN", WearFaceSlotOptionGroup.HIKING_READINGS),
    HIKE_PRESSURE("hike:PRESSURE", WearFaceSlotOptionGroup.HIKING_READINGS),
    HIKE_ALTITUDE("hike:ALTITUDE", WearFaceSlotOptionGroup.HIKING_READINGS),
    HIKE_TRIP_DISTANCE("hike:TRIP_DISTANCE", WearFaceSlotOptionGroup.HIKING_READINGS),
    SYS_BATTERY("sys:BATTERY", WearFaceSlotOptionGroup.SYSTEM),
    SYS_DATE("sys:DATE", WearFaceSlotOptionGroup.SYSTEM),
    SYS_NEXT_ALARM("sys:NEXT_ALARM", WearFaceSlotOptionGroup.SYSTEM),
    SYS_ALARMS("sys:ALARMS", WearFaceSlotOptionGroup.SYSTEM),
    SYS_TIMER("sys:TIMER", WearFaceSlotOptionGroup.SYSTEM),
    SYS_SCREEN_OFF("sys:SCREEN_OFF", WearFaceSlotOptionGroup.SYSTEM),
    NONE("none", WearFaceSlotOptionGroup.NONE),
    ;

    companion object {
        private val byWireId = entries.associateBy { it.wireId }

        fun fromWireIdOrNull(wireId: String?): WearFaceSlotOption? = wireId?.let(byWireId::get)
    }
}

/**
 * S3558 / S4944: the six buttons of the watch face, named by where they sit. The order is the wire order -
 * [ordinal] 0 travels as `slot1` - so a new position may only be appended.
 *
 * The defaults repeat the watch's own (`WearFaceSlots.DEFAULT_OPTIONS`): the watch's battery, the date and the
 * next alarm in the first three bottom buttons, the outer-right and top-left buttons empty, and screen off at
 * the top right. The two modules share no source, so both lists are held equal by the wire parity test.
 */
enum class WearFaceSlot(val defaultOption: WearFaceSlotOption) {
    OUTER_LEFT(WearFaceSlotOption.SYS_BATTERY),
    INNER_LEFT(WearFaceSlotOption.SYS_DATE),
    INNER_RIGHT(WearFaceSlotOption.SYS_NEXT_ALARM),
    OUTER_RIGHT(WearFaceSlotOption.NONE),
    TOP_LEFT(WearFaceSlotOption.NONE),
    TOP_RIGHT(WearFaceSlotOption.SYS_SCREEN_OFF),
    ;

    companion object {
        /** S4944: spatial top-to-bottom dial order for the settings list and summary. */
        val DISPLAY_ORDER: List<WearFaceSlot> = listOf(
            TOP_LEFT,
            TOP_RIGHT,
            OUTER_LEFT,
            INNER_LEFT,
            INNER_RIGHT,
            OUTER_RIGHT,
        )
    }
}

/** S3558: what each of the six watch face buttons is set to, in [WearFaceSlot] order. */
data class WearFaceSlotAssignment(val options: Map<WearFaceSlot, WearFaceSlotOption>) {

    fun optionFor(slot: WearFaceSlot): WearFaceSlotOption = options[slot] ?: slot.defaultOption

    companion object {
        val DEFAULT = WearFaceSlotAssignment(WearFaceSlot.entries.associateWith { it.defaultOption })
    }
}
