package com.sza.tourist.wear.domain.model

/** S3558 / S4944: the system values and screens a face slot can show besides a kit program shortcut. */
enum class WearFaceSystemItem {
    BATTERY,
    DATE,
    NEXT_ALARM,
    ALARMS,
    TIMER,
    SCREEN_OFF
}

/**
 * S3558: what one watch-face slot shows, as chosen on the phone.
 *
 * The wire id is the whole contract with the phone's publisher: `dest:<WearDestinationId>`,
 * `sys:<WearFaceSystemItem>`, `hike:<WearHikingReading>` or `none`. Enum names rather than ordinals, so a value added on either side
 * reads as unknown on the other instead of as a different option.
 *
 * Trimmed to the kit (TOURST-0133): FastMediaSorter's `data:` choices (favourites count, last resource,
 * now playing) show the sorter's own content, which this product does not have, so that prefix is not
 * part of this wire - a stored or sent `data:` id reads as unknown and the slot takes its own default.
 */
sealed interface WearFaceSlotOption {
    val wireId: String

    data class Destination(val id: WearDestinationId) : WearFaceSlotOption {
        override val wireId: String get() = PREFIX_DESTINATION + id.name
    }

    data class System(val item: WearFaceSystemItem) : WearFaceSlotOption {
        override val wireId: String get() = PREFIX_SYSTEM + item.name
    }

    data class Hiking(val reading: WearHikingReading) : WearFaceSlotOption {
        override val wireId: String get() = PREFIX_HIKING + reading.name
    }

    data object None : WearFaceSlotOption {
        override val wireId: String get() = WIRE_NONE
    }

    companion object {
        const val PREFIX_DESTINATION = "dest:"
        const val PREFIX_SYSTEM = "sys:"
        const val PREFIX_HIKING = "hike:"
        const val WIRE_NONE = "none"

        /** Null for an id this build does not know, so the caller picks the slot's own default. */
        fun fromWireId(wireId: String?): WearFaceSlotOption? = when {
            wireId == null -> null
            wireId == WIRE_NONE -> None
            wireId.startsWith(PREFIX_DESTINATION) ->
                enumOrNull<WearDestinationId>(wireId.removePrefix(PREFIX_DESTINATION))?.let(::Destination)
            wireId.startsWith(PREFIX_SYSTEM) ->
                enumOrNull<WearFaceSystemItem>(wireId.removePrefix(PREFIX_SYSTEM))?.let(::System)
            wireId.startsWith(PREFIX_HIKING) ->
                enumOrNull<WearHikingReading>(wireId.removePrefix(PREFIX_HIKING))?.let(::Hiking)
            else -> null
        }

        private inline fun <reified E : Enum<E>> enumOrNull(name: String): E? =
            enumValues<E>().firstOrNull { it.name == name }
    }
}

/**
 * S3558: the six slot choices in wire order, slot 1 first. Always exactly [SLOT_COUNT] entries - the codec
 * fills a missing or unknown choice with that slot's default, so a reader never has to.
 *
 * The wire order is not the order on the face: slot 1..4 are the bottom arc from the left, 5 is the top
 * left and 6 the top right (the face's own slot ids 1, 2, 3, 4, 7, 8).
 */
data class WearFaceSlots(
    val options: List<WearFaceSlotOption>,
    val sentAt: Long
) {
    init {
        require(options.size == SLOT_COUNT) { "A face has exactly $SLOT_COUNT slots, got ${options.size}" }
    }

    /** [slot] is 1-based, as the wire keys are. */
    fun optionFor(slot: Int): WearFaceSlotOption = options.getOrNull(slot - 1) ?: WearFaceSlotOption.None

    companion object {
        const val SLOT_COUNT = 6

        /**
         * TOURST-0133 (assumed, owner may overrule): the watch's own battery, the date and the next alarm in
         * the first three bottom buttons - FastMediaSorter's store defaults (S4023) - the outer-right and
         * top-left buttons empty and the top-right one screen off (S4944). The kit programs are not offered
         * by default: the programs tile already opens them, and any zone can be assigned one from the phone.
         */
        val DEFAULT_OPTIONS: List<WearFaceSlotOption> = listOf(
            WearFaceSlotOption.System(WearFaceSystemItem.BATTERY),
            WearFaceSlotOption.System(WearFaceSystemItem.DATE),
            WearFaceSlotOption.System(WearFaceSystemItem.NEXT_ALARM),
            WearFaceSlotOption.None,
            WearFaceSlotOption.None,
            WearFaceSlotOption.System(WearFaceSystemItem.SCREEN_OFF)
        )

        val DEFAULT = WearFaceSlots(DEFAULT_OPTIONS, sentAt = 0L)
    }
}
